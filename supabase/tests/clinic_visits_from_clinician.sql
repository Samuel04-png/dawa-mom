-- Transactional verification for 202612120001_clinic_visits_from_clinician.sql.
--   psql "$LOCAL_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/clinic_visits_from_clinician.sql
-- Synthetic data only; everything is rolled back.
begin;

insert into auth.users (instance_id, id, aud, role, email, created_at, updated_at)
values ('00000000-0000-0000-0000-000000000000', 'b9000000-0000-0000-0000-00000000000a', 'authenticated',
        'authenticated', 'visit-mom-a@example.invalid', now(), now()),
       ('00000000-0000-0000-0000-000000000000', 'b9000000-0000-0000-0000-00000000000b', 'authenticated',
        'authenticated', 'visit-mom-b@example.invalid', now(), now());
insert into public.profiles (id) values ('b9000000-0000-0000-0000-00000000000a'), ('b9000000-0000-0000-0000-00000000000b')
  on conflict (id) do nothing;
insert into public.mothers (id, profile_id, name)
values ('c9000000-0000-4000-8000-00000000000a', 'b9000000-0000-0000-0000-00000000000a', 'Synthetic Mother A');

create temporary table seen(who text, n int) on commit drop;
grant all on seen to authenticated;

select public.apply_dawa_clinician_clinic_visit('d9000000-0000-4000-8000-000000000001', jsonb_build_object(
  'visit_id', 'encounter:SYN1', 'source_mother_id', 'c9000000-0000-4000-8000-00000000000a',
  'visit_kind', 'clinic_visit', 'visit_date', '2027-01-05', 'start_time', '09:30',
  'clinic_name', 'Synthetic Clinic', 'status', 'scheduled', 'source_updated_at', '2026-12-12T10:00:00Z'));
-- Replay of the same event: no change.
select public.apply_dawa_clinician_clinic_visit('d9000000-0000-4000-8000-000000000001', jsonb_build_object(
  'visit_id', 'encounter:SYN1', 'source_mother_id', 'c9000000-0000-4000-8000-00000000000a',
  'visit_date', '2030-01-01', 'status', 'cancelled'));
-- Moved.
select public.apply_dawa_clinician_clinic_visit('d9000000-0000-4000-8000-000000000002', jsonb_build_object(
  'visit_id', 'encounter:SYN1', 'source_mother_id', 'c9000000-0000-4000-8000-00000000000a',
  'visit_date', '2027-01-06', 'start_time', '10:00', 'clinic_name', 'Synthetic Clinic',
  'status', 'scheduled', 'source_updated_at', '2026-12-12T11:00:00Z'));
-- Older event arriving late: ignored.
select public.apply_dawa_clinician_clinic_visit('d9000000-0000-4000-8000-000000000003', jsonb_build_object(
  'visit_id', 'encounter:SYN1', 'source_mother_id', 'c9000000-0000-4000-8000-00000000000a',
  'visit_date', '2027-01-04', 'status', 'cancelled', 'source_updated_at', '2026-12-12T09:00:00Z'));

do $$
begin
  begin
    perform public.apply_dawa_clinician_clinic_visit('d9000000-0000-4000-8000-000000000004', jsonb_build_object(
      'visit_id', 'encounter:SYN2', 'source_mother_id', 'c9000000-0000-4000-8000-0000000000ff',
      'visit_date', '2027-01-05'));
    raise exception 'Unknown mother was accepted';
  exception when sqlstate 'P0002' then null;
  end;
  if (select visit_date from public.clinic_visits where external_visit_id = 'encounter:SYN1') <> date '2027-01-06'
     or (select status from public.clinic_visits where external_visit_id = 'encounter:SYN1') <> 'scheduled' then
    raise exception 'Replay or out-of-order event changed the visit';
  end if;
end $$;

-- The mother sees her visit; another mother and anon see nothing.
select set_config('request.jwt.claim.sub', 'b9000000-0000-0000-0000-00000000000a', true);
set local role authenticated;
insert into seen select 'a', count(*) from public.clinic_visits;
do $$ begin
  update public.clinic_visits set status = 'cancelled';
  if found then raise exception 'A mother changed a clinic visit'; end if;
exception when insufficient_privilege then null; end $$;
reset role;
select set_config('request.jwt.claim.sub', 'b9000000-0000-0000-0000-00000000000b', true);
set local role authenticated;
insert into seen select 'b', count(*) from public.clinic_visits;
reset role;
set local role anon;
do $$ begin
  perform 1 from public.clinic_visits;
  raise exception 'anon can read clinic visits';
exception when insufficient_privilege then null; end $$;
reset role;

do $$ begin
  if (select n from seen where who = 'a') <> 1 or (select n from seen where who = 'b') <> 0 then
    raise exception 'Visit visibility is wrong: %', (select json_agg(seen) from seen);
  end if;
  raise notice 'clinic_visits_from_clinician: OK (idempotent, ordered, owner-only, anon blocked)';
end $$;

rollback;
