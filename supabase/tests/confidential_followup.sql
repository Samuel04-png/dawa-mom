-- Transactional verification for 202612120004_confidential_followup.sql.
-- Synthetic data only; everything is rolled back.
begin;

insert into auth.users (id, aud, role, email) values
  ('00000000-0000-4000-8000-0000000c0001', 'authenticated', 'authenticated', 'mom-a@example.test'),
  ('00000000-0000-4000-8000-0000000c0002', 'authenticated', 'authenticated', 'mom-b@example.test')
on conflict (id) do nothing;
insert into public.profiles (id) values
  ('00000000-0000-4000-8000-0000000c0001'), ('00000000-0000-4000-8000-0000000c0002')
on conflict (id) do nothing;
insert into public.mothers (id, profile_id, name) values
  ('44444444-3333-4444-8555-666666666666', '00000000-0000-4000-8000-0000000c0001', 'Synthetic A')
on conflict (id) do nothing;

create or replace function pg_temp.act_as(p_uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
  perform set_config('role', 'authenticated', true);
end $$;

-- 1. She can add, read, change and remove her own answer; flag off = no sync.
select pg_temp.act_as('00000000-0000-4000-8000-0000000c0001');
insert into public.mother_private_health (profile_id, self_status) values (auth.uid(), 'positive');
update public.mother_private_health set self_status = 'negative' where profile_id = auth.uid();
do $$ begin
  if (select count(*) from public.mother_private_health) <> 1 then raise exception 'own row not readable'; end if;
  if public.confidential_followup_enabled() then raise exception 'enabled by default'; end if;
end $$;
reset role;
do $$ begin
  if exists (select 1 from public.integration_outbox where event_type = 'confidential_followup.self_report') then
    raise exception 'queued while switched off';
  end if;
end $$;

-- 2. Another mother sees nothing and cannot write hers.
select pg_temp.act_as('00000000-0000-4000-8000-0000000c0002');
do $$ begin
  if exists (select 1 from public.mother_private_health) then raise exception 'other mother can read it'; end if;
  begin
    insert into public.mother_private_health (profile_id, self_status)
    values ('00000000-0000-4000-8000-0000000c0001', 'positive');
    raise exception 'other mother can write it';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.confidential_followup (profile_id, followup_active) values (auth.uid(), true);
    raise exception 'app can write clinic follow-up';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

-- 3. Flag on: her change is queued with only her id; clinic state applies.
update public.app_feature_flags set enabled = true where key = 'confidential_followup';
select pg_temp.act_as('00000000-0000-4000-8000-0000000c0001');
delete from public.mother_private_health where profile_id = auth.uid();
reset role;
do $$
declare p jsonb; r jsonb;
begin
  select payload into p from public.integration_outbox where event_type = 'confidential_followup.self_report';
  if p is null then raise exception 'not queued'; end if;
  if p - 'source_mother_id' <> '{}'::jsonb then raise exception 'payload carries more than the id: %', p; end if;

  r := public.apply_confidential_followup('80000000-0000-4000-8000-000000000001',
    '{"source_mother_id":"44444444-3333-4444-8555-666666666666","mother_followup":true,"children":[],"source_updated_at":"2026-12-12T10:00:00Z"}');
  if not (r ->> 'applied')::boolean then raise exception 'not applied: %', r; end if;
  r := public.apply_confidential_followup('80000000-0000-4000-8000-000000000001',
    '{"source_mother_id":"44444444-3333-4444-8555-666666666666","mother_followup":false,"children":[]}');
  if (r ->> 'applied')::boolean then raise exception 'replay applied'; end if;
  r := public.apply_confidential_followup('80000000-0000-4000-8000-000000000002',
    '{"source_mother_id":"44444444-3333-4444-8555-666666666666","mother_followup":false,"children":[],"source_updated_at":"2026-12-01T10:00:00Z"}');
  if (r ->> 'applied')::boolean then raise exception 'older state applied'; end if;
  begin
    perform public.apply_confidential_followup('80000000-0000-4000-8000-000000000003',
      '{"source_mother_id":"99999999-3333-4444-8555-666666666666","children":[]}');
    raise exception 'unknown mother accepted';
  exception when sqlstate 'P0002' then null; end;
  if has_function_privilege('authenticated', 'public.apply_confidential_followup(uuid, jsonb)', 'execute') then
    raise exception 'app users can call the receiver';
  end if;
end $$;

select pg_temp.act_as('00000000-0000-4000-8000-0000000c0001');
do $$ begin
  if (select count(*) from public.confidential_followup where followup_active) <> 1 then
    raise exception 'mother cannot see her follow-up';
  end if;
end $$;
reset role;
select pg_temp.act_as('00000000-0000-4000-8000-0000000c0002');
do $$ begin
  if exists (select 1 from public.confidential_followup) then raise exception 'other mother sees follow-up'; end if;
end $$;
reset role;

-- Signed-out (anon): nothing.
do $$ begin
  if has_table_privilege('anon', 'public.mother_private_health', 'select')
     or has_table_privilege('anon', 'public.confidential_followup', 'select')
     or has_table_privilege('anon', 'public.app_feature_flags', 'select')
     or has_function_privilege('anon', 'public.confidential_followup_enabled()', 'execute') then
    raise exception 'anon has access';
  end if;
end $$;

select 'confidential_followup: ok';
rollback;
