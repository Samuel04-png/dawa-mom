-- Transactional verification for postnatal child health (202611300001).
-- Run as the database owner after all migrations, for example:
--   psql "$LOCAL_DB_URL" -v ON_ERROR_STOP=1 -f supabase/CHILD_HEALTH_RLS_VERIFY.sql
-- Everything is rolled back; only synthetic example.invalid identities are used.

begin;

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
) values
  ('00000000-0000-0000-0000-000000000000', 'c1000000-0000-0000-0000-000000000001',
   'authenticated', 'authenticated', 'child-owner@example.invalid',
   extensions.crypt('not-a-real-password', extensions.gen_salt('bf')), now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000000', 'c1000000-0000-0000-0000-000000000002',
   'authenticated', 'authenticated', 'child-other@example.invalid',
   extensions.crypt('not-a-real-password', extensions.gen_salt('bf')), now(),
   '{}'::jsonb, '{}'::jsonb, now(), now());

insert into public.profiles (id, email)
values
  ('c1000000-0000-0000-0000-000000000001', 'child-owner@example.invalid'),
  ('c1000000-0000-0000-0000-000000000002', 'child-other@example.invalid')
on conflict (id) do nothing;

insert into public.mothers (id, profile_id, name, pregnancy_status)
values
  ('c2000000-0000-0000-0000-000000000001', 'c1000000-0000-0000-0000-000000000001',
   'Synthetic Mother One', 'pregnant'),
  ('c2000000-0000-0000-0000-000000000002', 'c1000000-0000-0000-0000-000000000002',
   'Synthetic Mother Two', 'not_pregnant');

-- ---------------------------------------------------------------------------
-- Mother one records a birth through the RPC.
-- ---------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claim.sub', 'c1000000-0000-0000-0000-000000000001', true);

create temporary table verify_ids(name text primary key, id uuid) on commit drop;
grant all on verify_ids to authenticated, service_role;

insert into verify_ids
select 'child', public.record_child_birth(
  'Synthetic Baby', 'female', current_date - 20, 3.1, 49.5, 'Synthetic Clinic'
);

do $$
declare
  first_id uuid := (select id from verify_ids where name = 'child');
begin
  if (select pregnancy_status from public.mothers
      where id = 'c2000000-0000-0000-0000-000000000001') <> 'postpartum' then
    raise exception 'Recording a birth did not switch the mother to postpartum';
  end if;
  if public.record_child_birth(
       'Synthetic Baby', 'female', current_date - 20, 3.1, 49.5, null
     ) <> first_id then
    raise exception 'A retried birth record created a duplicate child';
  end if;
  if (select count(*) from public.children) <> 1 then
    raise exception 'Owner could not read exactly one own child';
  end if;
  begin
    perform public.record_child_birth('Future Baby', 'male', current_date + 1, 3.0);
    raise exception 'A future birth date was accepted';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.record_child_birth('Tiny Weight', 'male', current_date, 0.1);
    raise exception 'An implausible birth weight was accepted';
  exception when invalid_parameter_value then null;
  end;
end;
$$;

-- Direct writes are not granted to app users.
do $$
begin
  begin
    insert into public.children (mother_id, patient_id, name, sex, date_of_birth)
    values ('c2000000-0000-0000-0000-000000000001',
            'c1000000-0000-0000-0000-000000000001', 'Direct', 'male', current_date);
    raise exception 'Direct child insert unexpectedly succeeded';
  exception when insufficient_privilege then null;
  end;
end;
$$;

-- Inactive schedule rows (open clinical questions) are invisible.
do $$
begin
  if exists (select 1 from public.child_vaccine_schedule where not active) then
    raise exception 'An inactive schedule row is visible to a mother';
  end if;
  if not exists (select 1 from public.child_vaccine_schedule
                 where vaccine_code = 'BCG' and age_in_days = 0) then
    raise exception 'BCG at birth is missing from the schedule';
  end if;
  -- 202612010001: the malaria vaccine is active; IPV 2 and OPV 4 stay hidden.
  if (select count(*) from public.child_vaccine_schedule where vaccine_code = 'MALARIA') <> 4 then
    raise exception 'Malaria vaccine doses are not all visible';
  end if;
  if exists (select 1 from public.child_vaccine_schedule
             where (vaccine_code = 'IPV' and dose_number = 2)
                or (vaccine_code = 'OPV' and dose_number = 4)) then
    raise exception 'IPV 2 or OPV 4 is visible while inactive';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Dawa Clinician records BCG and a measurement (service-role receiver).
-- ---------------------------------------------------------------------------
reset role;

do $$
declare
  child uuid := (select id from verify_ids where name = 'child');
  first_result jsonb;
  replay_result jsonb;
  payload jsonb;
begin
  if (select count(*) from public.integration_outbox
      where aggregate_type = 'child' and aggregate_id = child
        and event_type = 'child.upsert') <> 1 then
    raise exception 'Recording a birth did not queue exactly one child.upsert event';
  end if;
  payload := jsonb_build_object(
    'clinician_child_id', 'c3000000-0000-0000-0000-000000000001',
    'source_child_id', child,
    'record_id', 'c4000000-0000-0000-0000-000000000001',
    'vaccine_code', 'BCG', 'dose_number', 1,
    'date_given', current_date - 19,
    'facility_name', 'Synthetic Health Post',
    'recorded_by_name', 'Synthetic Nurse',
    'source_updated_at', now() - interval '1 minute'
  );
  first_result := public.apply_dawa_clinician_child_health_event(
    'c5000000-0000-0000-0000-000000000001', 'child_immunization.upsert', payload);
  replay_result := public.apply_dawa_clinician_child_health_event(
    'c5000000-0000-0000-0000-000000000001', 'child_immunization.upsert', payload);
  if first_result <> replay_result then
    raise exception 'A replayed event returned a different result';
  end if;
  -- Same record delivered under a new event id: still one row.
  perform public.apply_dawa_clinician_child_health_event(
    'c5000000-0000-0000-0000-000000000002', 'child_immunization.upsert', payload);
  if (select count(*) from public.child_immunizations where child_id = child) <> 1 then
    raise exception 'Duplicate immunisation rows were created';
  end if;
  if (select dawa_clinician_child_id from public.children where id = child)
     <> 'c3000000-0000-0000-0000-000000000001' then
    raise exception 'The clinician child mapping was not recorded';
  end if;

  perform public.apply_dawa_clinician_child_health_event(
    'c5000000-0000-0000-0000-000000000003', 'child_growth.upsert',
    jsonb_build_object(
      'clinician_child_id', 'c3000000-0000-0000-0000-000000000001',
      'record_id', 'c4000000-0000-0000-0000-000000000002',
      'measured_on', current_date - 5, 'weight_kg', 3.6,
      'length_height_cm', 52.1, 'measurement_position', 'lying',
      'head_circumference_cm', 36.2,
      'source_updated_at', now() - interval '1 minute'));
  if (select head_circumference_cm from public.child_growth_measurements
      where dawa_clinician_record_id = 'c4000000-0000-0000-0000-000000000002') <> 36.2 then
    raise exception 'Head circumference was not stored';
  end if;

  -- A wrong entry is voided: kept in history, hidden from the mother.
  perform public.apply_dawa_clinician_child_health_event(
    'c5000000-0000-0000-0000-000000000004', 'child_growth.voided',
    jsonb_build_object(
      'clinician_child_id', 'c3000000-0000-0000-0000-000000000001',
      'record_id', 'c4000000-0000-0000-0000-000000000002',
      'measured_on', current_date - 5, 'weight_kg', 3.6,
      'length_height_cm', 52.1, 'measurement_position', 'lying',
      'void_reason', 'Entered for the wrong child', 'voided_at', now(),
      'source_updated_at', now()));
  if (select count(*) from public.child_growth_measurements
      where child_id = child and voided_at is not null) <> 1 then
    raise exception 'Voided measurement history was not kept';
  end if;

  begin
    perform public.apply_dawa_clinician_child_health_event(
      'c5000000-0000-0000-0000-000000000005', 'child_immunization.upsert',
      payload || jsonb_build_object(
        'record_id', 'c4000000-0000-0000-0000-000000000003',
        'date_given', current_date + 3));
    raise exception 'A future vaccination date was accepted';
  exception when invalid_parameter_value then null;
  end;

  begin
    perform public.apply_dawa_clinician_child_health_event(
      'c5000000-0000-0000-0000-000000000006', 'child_immunization.upsert',
      jsonb_build_object('clinician_child_id', 'c3000000-0000-0000-0000-00000000ffff',
        'record_id', 'c4000000-0000-0000-0000-000000000004',
        'vaccine_code', 'BCG', 'dose_number', 1, 'date_given', current_date));
    raise exception 'An event for an unknown child was accepted';
  exception when no_data_found then null;
  end;
end;
$$;

-- ---------------------------------------------------------------------------
-- Mother one reads, but cannot write, clinical records.
-- ---------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claim.sub', 'c1000000-0000-0000-0000-000000000001', true);

do $$
declare
  child uuid := (select id from verify_ids where name = 'child');
begin
  if (select count(*) from public.child_immunizations) <> 1 then
    raise exception 'Owner cannot read the recorded BCG dose';
  end if;
  if (select count(*) from public.child_growth_measurements) <> 0 then
    raise exception 'A voided measurement is visible to the mother';
  end if;
  begin
    insert into public.child_immunizations (
      child_id, vaccine_code, dose_number, date_given, dawa_clinician_record_id
    ) values (child, 'OPV', 0, current_date, 'self-recorded');
    raise exception 'Mother inserted an immunisation';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.child_immunizations set date_given = current_date;
    raise exception 'Mother modified an immunisation';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from public.child_growth_measurements;
    raise exception 'Mother deleted a measurement';
  exception when insufficient_privilege then null;
  end;
  begin
    perform public.apply_dawa_clinician_child_health_event(
      gen_random_uuid(), 'child_immunization.upsert', '{}'::jsonb);
    raise exception 'Mother executed the service-role receiver';
  exception when insufficient_privilege then null;
  end;
end;
$$;

-- ---------------------------------------------------------------------------
-- Mother two cannot see or edit mother one's child.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claim.sub', 'c1000000-0000-0000-0000-000000000002', true);

do $$
declare
  child uuid := (select id from verify_ids where name = 'child');
begin
  if exists (select 1 from public.children) then
    raise exception 'Another mother can see a child that is not hers';
  end if;
  if exists (select 1 from public.child_immunizations) then
    raise exception 'Another mother can see immunisations that are not hers';
  end if;
  begin
    perform public.update_child_birth_details(child, 'Taken Over', 'male', current_date - 20, 3.0);
    raise exception 'Another mother edited a child that is not hers';
  exception when no_data_found then null;
  end;
end;
$$;

-- ---------------------------------------------------------------------------
-- Reminders (202611300002): one per visit, idempotent, respects preference.
-- ---------------------------------------------------------------------------
reset role;
do $$
declare
  child uuid := (select id from verify_ids where name = 'child');
begin
  -- OPV 0's 14-day window has passed for this 20-day-old child, so it is not
  -- chased. The 6-week visit becomes overdue after the 14-day grace period.
  if public.create_child_vaccine_reminders(current_date + 60) < 1 then
    raise exception 'No reminder for the overdue 6-week visit';
  end if;
  if public.create_child_vaccine_reminders(current_date + 60) <> 0 then
    raise exception 'Reminders were duplicated on a second run';
  end if;
  if not exists (
    select 1 from public.notifications
    where source_id = child and category = 'child_health'
      and template_key like 'child_vaccine_overdue:%' and body like '%Penta 1%'
      and body not like '%BCG%'
  ) or exists (
    select 1 from public.notifications
    where source_id = child and body like '%OPV 0%'
  ) then
    raise exception 'Overdue reminder missing, included a given dose, or chased OPV 0 after its window';
  end if;
  insert into public.dawa_mom_user_preferences (profile_id, child_health_notifications)
  values ('c1000000-0000-0000-0000-000000000001', false)
  on conflict (profile_id) do update set child_health_notifications = false;
  if public.create_child_vaccine_reminders(current_date + 30) <> 0 then
    raise exception 'A reminder was sent after the mother turned them off';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Phase 2 (202611300004): supplements are schedule data; visit links are
-- owner-only.
-- ---------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claim.sub', 'c1000000-0000-0000-0000-000000000002', true);
do $$
declare
  child uuid := (select id from verify_ids where name = 'child');
begin
  if (select count(*) from public.child_vaccine_schedule
      where category in ('vitamin_a', 'deworming')) <> 17 then
    raise exception 'Vitamin A and deworming rounds are not all visible';
  end if;
  begin
    perform public.link_child_appointment(gen_random_uuid(), child);
    raise exception 'Another mother linked a visit to a child that is not hers';
  exception when no_data_found then null;
  end;
  begin
    insert into public.child_appointment_links (appointment_id, child_id, patient_id)
    values (gen_random_uuid(), child, auth.uid());
    raise exception 'A visit link was inserted directly';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

-- ---------------------------------------------------------------------------
-- Schedule admin (202612060200): DawaClinician schedule changes apply once,
-- in order, and only through the service-role receiver.
-- ---------------------------------------------------------------------------
do $$
declare
  first_result jsonb;
  replay jsonb;
  stale jsonb;
  change jsonb := jsonb_build_object('vaccine_code', 'IPV', 'dose_number', 2,
    'active', true, 'age_in_days', 270, 'max_age_in_days', 365,
    'source_updated_at', '2026-12-06T10:00:00Z');
begin
  first_result := public.apply_dawa_clinician_schedule_event('f6000000-0000-0000-0000-000000000001', change);
  replay := public.apply_dawa_clinician_schedule_event('f6000000-0000-0000-0000-000000000001', change);
  if first_result <> replay or first_result ->> 'action' <> 'updated' then
    raise exception 'Schedule event was not applied once: % / %', first_result, replay;
  end if;
  if not exists (select 1 from public.child_vaccine_schedule
                 where vaccine_code = 'IPV' and dose_number = 2 and active
                   and age_in_days = 270 and max_age_in_days = 365) then
    raise exception 'IPV 2 was not switched on';
  end if;

  stale := public.apply_dawa_clinician_schedule_event('f6000000-0000-0000-0000-000000000002',
    change || jsonb_build_object('active', false, 'source_updated_at', '2026-12-06T09:00:00Z'));
  if stale ->> 'action' <> 'stale_ignored'
     or not (select active from public.child_vaccine_schedule where vaccine_code = 'IPV' and dose_number = 2) then
    raise exception 'An older schedule event overwrote a newer one';
  end if;

  begin
    perform public.apply_dawa_clinician_schedule_event('f6000000-0000-0000-0000-000000000003',
      change || jsonb_build_object('vaccine_code', 'NOPE'));
    raise exception 'An unknown dose was accepted';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.apply_dawa_clinician_schedule_event('f6000000-0000-0000-0000-000000000004',
      change || jsonb_build_object('age_in_days', null, 'max_age_in_days', null,
        'source_updated_at', '2026-12-06T11:00:00Z'));
    raise exception 'An active dose without a due age was accepted';
  exception when check_violation then null;
  end;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', 'c1000000-0000-0000-0000-000000000001', true);
do $$
begin
  if not exists (select 1 from public.child_vaccine_schedule where vaccine_code = 'IPV' and dose_number = 2) then
    raise exception 'A mother cannot see the newly active IPV 2';
  end if;
  begin
    perform public.apply_dawa_clinician_schedule_event(gen_random_uuid(),
      jsonb_build_object('vaccine_code', 'IPV', 'dose_number', 2, 'active', false,
        'source_updated_at', now()));
    raise exception 'A mother called the schedule receiver';
  exception when insufficient_privilege then null;
  end;
end;
$$;
reset role;

select 'CHILD_HEALTH_RLS_VERIFY passed' as result;

rollback;
