-- Visits a clinician books for the mother, received from DawaClinician.
--
-- NOT DEPLOYED: needs Samuel's OK. Deploy this and the updated
-- receive-dawa-clinician-appointment-status function BEFORE the clinician
-- migration 202612120004_sync_clinic_visits_to_dawa_mom.sql.
--
-- Read-only for the mother (RLS: her own rows only). Written only by the
-- service-role receiver through apply_dawa_clinician_clinic_visit, which is
-- idempotent per event and ignores out-of-order updates.

begin;

create table if not exists public.clinic_visits (
  id uuid primary key default gen_random_uuid(),
  external_visit_id text not null unique,
  mother_id uuid not null references public.mothers(id) on delete cascade,
  profile_id uuid not null,
  visit_kind text not null default 'clinic_visit',
  visit_date date not null,
  start_time time,
  clinic_name text,
  status text not null default 'scheduled',
  source_updated_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint clinic_visits_kind_check check (visit_kind in ('clinic_visit', 'child_immunization')),
  constraint clinic_visits_status_check check (status in ('scheduled', 'cancelled', 'completed')),
  constraint clinic_visits_clinic_name_check check (clinic_name is null or length(clinic_name) <= 120)
);
create index if not exists clinic_visits_profile_upcoming_idx
  on public.clinic_visits (profile_id, visit_date)
  where status = 'scheduled';

alter table public.clinic_visits enable row level security;
revoke all on table public.clinic_visits from public, anon, authenticated;
grant select on table public.clinic_visits to authenticated;
grant all on table public.clinic_visits to service_role;
drop policy if exists clinic_visits_owner_read on public.clinic_visits;
create policy clinic_visits_owner_read on public.clinic_visits
  for select to authenticated
  using (profile_id = auth.uid());

create or replace function public.apply_dawa_clinician_clinic_visit(
  p_event_id uuid,
  p_payload jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  previous_result jsonb;
  mother_row public.mothers%rowtype;
  visit_ref text := nullif(trim(p_payload ->> 'visit_id'), '');
  kind text := coalesce(nullif(trim(p_payload ->> 'visit_kind'), ''), 'clinic_visit');
  visit_status text := lower(coalesce(nullif(trim(p_payload ->> 'status'), ''), 'scheduled'));
  incoming_at timestamptz;
  visit_day date;
  visit_time time;
  saved_id uuid;
  result_payload jsonb;
begin
  if p_event_id is null or p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception using errcode = '22023', message = 'Event payload is required';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_event_id::text, 0));

  select e.result into previous_result
  from public.processed_integration_events e
  where e.source = 'dawa_clinician' and e.event_id = p_event_id;
  if previous_result is not null then
    return previous_result;
  end if;

  if visit_ref is null or length(visit_ref) > 120
     or kind not in ('clinic_visit', 'child_immunization')
     or visit_status not in ('scheduled', 'cancelled', 'completed') then
    raise exception using errcode = '22023', message = 'Invalid clinic visit';
  end if;
  begin
    visit_day := (p_payload ->> 'visit_date')::date;
    visit_time := nullif(p_payload ->> 'start_time', '')::time;
    incoming_at := coalesce(nullif(p_payload ->> 'source_updated_at', '')::timestamptz, now());
    select * into mother_row from public.mothers m
    where m.id = nullif(trim(p_payload ->> 'source_mother_id'), '')::uuid;
  exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
    raise exception using errcode = '22023', message = 'Invalid clinic visit';
  end;
  if visit_day is null then
    raise exception using errcode = '22023', message = 'Invalid clinic visit';
  end if;
  if mother_row.id is null or mother_row.profile_id is null then
    raise exception using errcode = 'P0002', message = 'Mother was not found';
  end if;

  perform pg_advisory_xact_lock(hashtextextended('dawa-visit:' || visit_ref, 0));

  insert into public.clinic_visits as v (
    external_visit_id, mother_id, profile_id, visit_kind, visit_date,
    start_time, clinic_name, status, source_updated_at
  ) values (
    visit_ref, mother_row.id, mother_row.profile_id, kind, visit_day, visit_time,
    left(nullif(trim(p_payload ->> 'clinic_name'), ''), 120), visit_status, incoming_at
  )
  on conflict (external_visit_id) do update
    set visit_kind = excluded.visit_kind,
        visit_date = excluded.visit_date,
        start_time = excluded.start_time,
        clinic_name = excluded.clinic_name,
        status = excluded.status,
        source_updated_at = excluded.source_updated_at,
        updated_at = now()
    where v.source_updated_at <= excluded.source_updated_at
  returning v.id into saved_id;

  result_payload := jsonb_build_object(
    'ok', true,
    'visit_id', visit_ref,
    'applied', saved_id is not null
  );

  insert into public.processed_integration_events (
    source, event_id, event_type, aggregate_id, destination_id, result
  ) values (
    'dawa_clinician', p_event_id, 'clinic_visit.upsert', saved_id, visit_ref, result_payload
  )
  on conflict (source, event_id) do nothing;

  return result_payload;
end;
$$;
revoke all on function public.apply_dawa_clinician_clinic_visit(uuid, jsonb)
  from public, anon, authenticated;
grant execute on function public.apply_dawa_clinician_clinic_visit(uuid, jsonb) to service_role;

commit;
