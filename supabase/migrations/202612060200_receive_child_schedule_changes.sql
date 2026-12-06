-- Receive child schedule changes made by DawaClinician admins (switch a dose
-- on or off, change its due age). The mother's card, catch-up list and
-- reminders read child_vaccine_schedule, so they follow automatically.
--
-- Called only by the receive-dawa-clinician-child-health Edge Function with
-- the service role. Idempotent per event id; older changes never overwrite
-- newer ones.

begin;

alter table public.child_vaccine_schedule
  add column if not exists clinician_updated_at timestamptz;

comment on column public.child_vaccine_schedule.clinician_updated_at is
  'When DawaClinician last changed this dose. Older schedule events are ignored.';

create or replace function public.apply_dawa_clinician_schedule_event(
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
  schedule_row public.child_vaccine_schedule%rowtype;
  code text := upper(trim(coalesce(p_payload ->> 'vaccine_code', '')));
  dose integer;
  active_value boolean;
  age_value integer;
  max_age_value integer;
  incoming_updated_at timestamptz;
  action text;
  result_payload jsonb;
begin
  if p_event_id is null or p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception using errcode = '22023', message = 'Invalid schedule event';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_event_id::text, 0));

  select e.result into previous_result
  from public.processed_integration_events e
  where e.source = 'dawa_clinician' and e.event_id = p_event_id;
  if previous_result is not null then
    return previous_result;
  end if;

  begin
    dose := (p_payload ->> 'dose_number')::integer;
    active_value := (p_payload ->> 'active')::boolean;
    age_value := nullif(p_payload ->> 'age_in_days', '')::integer;
    max_age_value := nullif(p_payload ->> 'max_age_in_days', '')::integer;
    incoming_updated_at := (p_payload ->> 'source_updated_at')::timestamptz;
  exception when others then
    raise exception using errcode = '22023', message = 'Invalid schedule event';
  end;
  if dose is null or active_value is null or incoming_updated_at is null then
    raise exception using errcode = '22023', message = 'Invalid schedule event';
  end if;

  select * into schedule_row from public.child_vaccine_schedule
  where vaccine_code = code and dose_number = dose
  for update;
  if schedule_row.id is null then
    -- Both projects ship the same schedule rows; an unknown dose is a
    -- configuration error that retrying will not fix.
    raise exception using errcode = '22023', message = 'Unknown schedule dose';
  end if;

  if schedule_row.clinician_updated_at is not null
     and schedule_row.clinician_updated_at >= incoming_updated_at then
    action := 'stale_ignored';
  else
    -- Table constraints enforce the age rules again.
    update public.child_vaccine_schedule
    set active = active_value,
        age_in_days = age_value,
        max_age_in_days = max_age_value,
        clinician_updated_at = incoming_updated_at
    where id = schedule_row.id;
    action := 'updated';
  end if;

  result_payload := jsonb_build_object(
    'status', 'applied',
    'action', action,
    'vaccine_code', code,
    'dose_number', dose
  );

  insert into public.processed_integration_events (
    source, event_id, event_type, aggregate_id, destination_id, result
  ) values (
    'dawa_clinician', p_event_id, 'child_schedule.upsert', null,
    code || ':' || dose, result_payload
  )
  on conflict (source, event_id) do nothing;

  return result_payload;
end;
$$;

revoke all on function public.apply_dawa_clinician_schedule_event(uuid, jsonb)
  from public, anon, authenticated;
grant execute on function public.apply_dawa_clinician_schedule_event(uuid, jsonb)
  to service_role;

notify pgrst, 'reload schema';

commit;
