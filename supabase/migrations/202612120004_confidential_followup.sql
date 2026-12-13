-- Confidential follow-up (HIV, for mother and HIV-exposed baby). SWITCHED OFF.
-- NOT DEPLOYED. Built 12 Dec 2026 with Samuel's approval (Dr Kalisto and the
-- privacy review cleared it). See docs/confidential-followup.md.
--
-- * mother_private_health: the mother's own, opt-in self-report. Only she can
--   read or change it (RLS on auth.uid()). Removing it deletes the row.
-- * confidential_followup: what Dawa Clinician sends back, kept minimal and
--   neutral (is follow-up active, the next step key and date). Read-only to
--   the mother; written only by the service role.
-- * Nothing moves to or from Dawa Clinician while the server flag is off.
-- * Table and event names avoid the condition on purpose (shared phones,
--   logs, screenshots).
begin;

create table if not exists public.app_feature_flags (
  key text primary key,
  enabled boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.app_feature_flags enable row level security;
revoke all on table public.app_feature_flags from public, anon, authenticated;
grant all on table public.app_feature_flags to service_role;
insert into public.app_feature_flags (key, enabled)
values ('confidential_followup', false)
on conflict (key) do nothing;

create or replace function public.feature_enabled(p_key text)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select f.enabled from public.app_feature_flags f where f.key = p_key), false);
$$;
revoke all on function public.feature_enabled(text) from public, anon, authenticated;
grant execute on function public.feature_enabled(text) to service_role;

-- The app asks this instead of reading the flag table.
create or replace function public.confidential_followup_enabled()
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and public.feature_enabled('confidential_followup');
$$;
revoke all on function public.confidential_followup_enabled() from public, anon;
grant execute on function public.confidential_followup_enabled() to authenticated;

create table if not exists public.mother_private_health (
  profile_id uuid primary key references public.profiles(id) on delete cascade,
  self_status text not null check (self_status in ('positive', 'negative')),
  updated_at timestamptz not null default now()
);
alter table public.mother_private_health enable row level security;
revoke all on table public.mother_private_health from public, anon, authenticated;
grant select, insert, update, delete on table public.mother_private_health to authenticated;
grant all on table public.mother_private_health to service_role;
drop policy if exists mother_private_health_own on public.mother_private_health;
create policy mother_private_health_own on public.mother_private_health
  for all to authenticated
  using (profile_id = (select auth.uid()))
  with check (profile_id = (select auth.uid()));

create table if not exists public.confidential_followup (
  id uuid primary key default extensions.gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  -- null = the mother's own follow-up; otherwise one of her children.
  child_id uuid references public.children(id) on delete cascade,
  followup_active boolean not null,
  next_step_key text check (next_step_key ~ '^[a-z0-9_]{1,40}$'),
  next_visit_on date,
  source_updated_at timestamptz not null default now(),
  unique nulls not distinct (profile_id, child_id)
);
alter table public.confidential_followup enable row level security;
revoke all on table public.confidential_followup from public, anon, authenticated;
grant select on table public.confidential_followup to authenticated;
grant all on table public.confidential_followup to service_role;
drop policy if exists confidential_followup_own on public.confidential_followup;
create policy confidential_followup_own on public.confidential_followup
  for select to authenticated using (profile_id = (select auth.uid()));

-- Outbox: one more event type. Its payload carries only the mother id; the
-- sender reads her current answer at delivery time, so a removal is never
-- overtaken by an older "positive".
alter table public.integration_outbox drop constraint if exists integration_outbox_event_type_check;
alter table public.integration_outbox add constraint integration_outbox_event_type_check check (event_type in (
  'patient.upsert', 'patient.archived', 'appointment.created', 'appointment.cancelled',
  'risk_alert.upsert', 'risk_alert.archived', 'care_item.upsert', 'care_item.archived',
  'child.upsert', 'child.archived', 'confidential_followup.self_report'));

create or replace function public.enqueue_confidential_followup_self_report()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  mother_id uuid;
begin
  if not public.feature_enabled('confidential_followup') then
    return coalesce(new, old);
  end if;
  select m.id into mother_id from public.mothers m
  where m.profile_id = coalesce(new.profile_id, old.profile_id);
  if mother_id is null then return coalesce(new, old); end if;
  insert into public.integration_outbox (event_type, aggregate_type, aggregate_id, payload)
  values ('confidential_followup.self_report', 'mother', mother_id,
          jsonb_build_object('source_mother_id', mother_id));
  return coalesce(new, old);
end;
$$;
revoke all on function public.enqueue_confidential_followup_self_report() from public, anon, authenticated;

drop trigger if exists mother_private_health_sync on public.mother_private_health;
create trigger mother_private_health_sync
  after insert or update or delete on public.mother_private_health
  for each row execute function public.enqueue_confidential_followup_self_report();

-- Receiver for Dawa Clinician's minimal follow-up state. Replaces the
-- mother's rows as a whole; idempotent by event id; ignored while off.
create table if not exists public.confidential_followup_events (
  event_id uuid primary key,
  received_at timestamptz not null default now()
);
alter table public.confidential_followup_events enable row level security;
revoke all on table public.confidential_followup_events from public, anon, authenticated;
grant all on table public.confidential_followup_events to service_role;

create or replace function public.apply_confidential_followup(p_event_id uuid, p_payload jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  mid uuid;
  pid uuid;
  at timestamptz := coalesce(nullif(p_payload ->> 'source_updated_at', '')::timestamptz, now());
  c jsonb;
begin
  if p_event_id is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception using errcode = '22023', message = 'Invalid follow-up payload';
  end if;
  if not public.feature_enabled('confidential_followup') then
    return jsonb_build_object('ok', true, 'applied', false, 'reason', 'disabled');
  end if;
  mid := nullif(p_payload ->> 'source_mother_id', '')::uuid;
  select m.profile_id into pid from public.mothers m where m.id = mid;
  if pid is null then
    raise exception using errcode = 'P0002', message = 'Mother not found';
  end if;
  perform pg_advisory_xact_lock(hashtext('confidential_followup:' || pid::text));
  insert into public.confidential_followup_events (event_id) values (p_event_id)
  on conflict (event_id) do nothing;
  if not found then
    return jsonb_build_object('ok', true, 'applied', false, 'reason', 'duplicate');
  end if;
  -- Older than what we hold: skip.
  if exists (select 1 from public.confidential_followup f
             where f.profile_id = pid and f.source_updated_at > at) then
    return jsonb_build_object('ok', true, 'applied', false, 'reason', 'stale');
  end if;

  delete from public.confidential_followup where profile_id = pid;
  if coalesce((p_payload ->> 'mother_followup')::boolean, false) then
    insert into public.confidential_followup (profile_id, child_id, followup_active, source_updated_at)
    values (pid, null, true, at);
  end if;
  for c in select * from jsonb_array_elements(coalesce(p_payload -> 'children', '[]'::jsonb)) loop
    insert into public.confidential_followup (profile_id, child_id, followup_active, next_step_key, next_visit_on, source_updated_at)
    select pid, ch.id, coalesce((c ->> 'followup_active')::boolean, false),
           nullif(c ->> 'next_step_key', ''), nullif(c ->> 'next_visit_on', '')::date, at
    from public.children ch
    where ch.id = nullif(c ->> 'source_child_id', '')::uuid and ch.mother_id = mid;
  end loop;
  return jsonb_build_object('ok', true, 'applied', true);
end;
$$;
revoke all on function public.apply_confidential_followup(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.apply_confidential_followup(uuid, jsonb) to service_role;

commit;
