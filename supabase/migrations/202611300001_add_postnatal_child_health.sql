-- Postnatal "baby mode": children, the routine immunisation schedule, and
-- clinician-recorded immunisations and growth measurements.
--
-- Purpose:
--   * add a third maternal life stage (`pregnancy_status = 'postpartum'`)
--   * store children entered by the mother (birth details only)
--   * store the routine EPI schedule as data (no release needed to change it)
--   * mirror immunisations and growth measurements recorded in Dawa Clinician;
--     mothers can read them but can never write them
--   * reuse the existing durable `integration_outbox` for child delivery to
--     Dawa Clinician, and the existing `processed_integration_events` ledger for
--     idempotent inbound child-health events
--
-- CLINICAL VERIFICATION REQUIRED BEFORE RELEASE:
--   The seeded schedule follows the Zambia EPI defaults agreed for Phase 1. A
--   clinician must verify every row against current Ministry of Health
--   guidance before release. The malaria vaccine (R21), IPV dose 2 and OPV 4 are
--   seeded inactive pending the clinical lead's answer; inactive rows are not
--   visible to any app user until a reviewer sets `active = true`.
--
-- Existing-data impact:
--   Additive only. The pregnancy status check gains one value. No existing row
--   is rewritten.
--
-- RLS impact:
--   RLS is enabled on every new table. Mothers read only their own children and
--   their non-voided records; they write birth details only through
--   security-definer RPCs. Immunisations and measurements are written only by
--   the service-role receiver.
--
-- Rollback:
--   Disable `enqueue_dawa_mom_child_sync`, let the outbox drain, and keep the
--   additive tables; they hold clinical history and reconciliation evidence.

begin;

-- ---------------------------------------------------------------------------
-- 1. Life stage
-- ---------------------------------------------------------------------------

alter table public.mothers
  drop constraint if exists mothers_pregnancy_status_check;
alter table public.mothers
  add constraint mothers_pregnancy_status_check check (
    pregnancy_status in (
      'not_provided', 'pregnant', 'not_pregnant', 'prefer_not_to_say',
      'postpartum'
    )
  );

comment on column public.mothers.pregnancy_status is
  'Maternal life stage. ''postpartum'' is set by record_child_birth (or the health profile form) and drives DawaMom baby mode.';

-- Dawa Clinician accepts four pregnancy states. A postpartum mother is not
-- pregnant, so she is mirrored as `not_pregnant` rather than `not_provided`.
-- This body is the 202607210002 definition with that single mapping added.
create or replace function public.build_dawa_mom_patient_sync_payload(
  p_mother_id uuid,
  p_source_updated_at timestamptz default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  mother_row public.mothers%rowtype;
  first_encounter_row public.first_encounters%rowtype;
  profile_email text;
  safe_pregnancy_status text;
  pregnancy_updated_at timestamptz;
begin
  select * into mother_row
  from public.mothers m
  where m.id = p_mother_id;

  if mother_row.id is null then
    raise exception using errcode = 'P0002', message = 'Mother profile was not found';
  end if;

  select p.email into profile_email
  from public.profiles p
  where p.id = mother_row.profile_id;

  select * into first_encounter_row
  from public.first_encounters f
  where f.id = mother_row.first_encounter_id
     or f.mother_id = mother_row.id
  order by
    case when f.id = mother_row.first_encounter_id then 0 else 1 end,
    f.updated_at desc
  limit 1;

  safe_pregnancy_status := case
    when mother_row.pregnancy_status in (
      'pregnant', 'not_pregnant', 'not_provided', 'prefer_not_to_say'
    ) then mother_row.pregnancy_status
    when mother_row.pregnancy_status = 'postpartum' then 'not_pregnant'
    else 'not_provided'
  end;
  pregnancy_updated_at := greatest(
    mother_row.updated_at,
    first_encounter_row.updated_at,
    p_source_updated_at
  );

  return jsonb_strip_nulls(jsonb_build_object(
    'source', 'dawa_mom',
    'source_mother_id', mother_row.id,
    'source_user_id', mother_row.profile_id,
    'name', nullif(trim(mother_row.name), ''),
    'phone_number', nullif(trim(mother_row.phone_number), ''),
    'email', nullif(lower(trim(profile_email)), ''),
    'date_of_birth', mother_row.date_of_birth,
    'occupation', nullif(trim(mother_row.occupation), ''),
    'address', nullif(trim(mother_row.address), ''),
    'source_updated_at', greatest(
      mother_row.updated_at,
      first_encounter_row.updated_at,
      p_source_updated_at
    ),
    'pregnancy', jsonb_build_object(
      'status', safe_pregnancy_status,
      'lnmp', case when safe_pregnancy_status = 'pregnant'
        then first_encounter_row.lnmp else null end,
      'estimated_due_date', case when safe_pregnancy_status = 'pregnant'
        then first_encounter_row.estimated_due_date else null end,
      'provenance', 'patient',
      'updated_at', pregnancy_updated_at
    )
  ));
end;
$$;


-- The health profile form shows the postpartum stage once a birth is recorded,
-- so saving that form unchanged must keep working. This is the 202607150002
-- body with 'postpartum' added to the accepted values.
create or replace function public.upsert_patient_health_profile(
  p_pregnancy_status text,
  p_lnmp date default null,
  p_estimated_due_date date default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target_profile_id uuid := auth.uid();
  target_mother_id uuid;
  target_encounter_id uuid;
begin
  if target_profile_id is null then
    raise exception 'Authentication is required';
  end if;

  if p_pregnancy_status not in (
    'not_provided',
    'pregnant',
    'not_pregnant',
    'prefer_not_to_say',
    'postpartum'
  ) then
    raise exception 'Unsupported pregnancy status';
  end if;

  select id, first_encounter_id
  into target_mother_id, target_encounter_id
  from public.mothers
  where profile_id = target_profile_id;

  if target_mother_id is null then
    raise exception 'Complete your personal profile first';
  end if;

  update public.mothers
  set pregnancy_status = p_pregnancy_status
  where id = target_mother_id;

  if p_pregnancy_status <> 'pregnant' then
    return target_encounter_id;
  end if;

  if p_lnmp is not null and p_lnmp > current_date then
    raise exception 'Last menstrual period cannot be in the future';
  end if;

  if p_estimated_due_date is not null and p_estimated_due_date < current_date then
    raise exception 'Estimated due date cannot be in the past';
  end if;

  if target_encounter_id is null then
    select id
    into target_encounter_id
    from public.first_encounters
    where mother_id = target_mother_id
    order by created_at
    limit 1;
  end if;

  if target_encounter_id is null then
    insert into public.first_encounters (
      mother_id,
      lnmp,
      estimated_due_date
    )
    values (
      target_mother_id,
      p_lnmp,
      p_estimated_due_date
    )
    returning id into target_encounter_id;
  else
    update public.first_encounters
    set
      lnmp = p_lnmp,
      estimated_due_date = p_estimated_due_date
    where id = target_encounter_id
      and mother_id = target_mother_id;
  end if;

  update public.mothers
  set first_encounter_id = target_encounter_id
  where id = target_mother_id;

  return target_encounter_id;
end;
$$;

revoke all on function public.upsert_patient_health_profile(text, date, date) from public;
grant execute on function public.upsert_patient_health_profile(text, date, date) to authenticated;

-- ---------------------------------------------------------------------------
-- 2. Children
-- ---------------------------------------------------------------------------

create table if not exists public.children (
  id uuid primary key default extensions.gen_random_uuid(),
  mother_id uuid not null references public.mothers(id) on delete cascade,
  patient_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  sex text not null,
  date_of_birth date not null,
  birth_weight_kg numeric(4, 2),
  birth_length_cm numeric(4, 1),
  place_of_birth text,
  source text not null default 'dawa_mom',
  dawa_clinician_child_id text,
  integration_status text not null default 'pending',
  integration_synced_at timestamptz,
  integration_error_code text,
  source_updated_at timestamptz,
  archived_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint children_name_check check (length(trim(name)) between 1 and 80),
  constraint children_sex_check check (sex in ('female', 'male')),
  constraint children_birth_weight_check check (
    birth_weight_kg is null or birth_weight_kg between 0.3 and 7.0
  ),
  constraint children_birth_length_check check (
    birth_length_cm is null or birth_length_cm between 20 and 65
  ),
  constraint children_place_of_birth_check check (
    place_of_birth is null or length(place_of_birth) <= 120
  ),
  constraint children_source_check check (source in ('dawa_mom', 'dawa_clinician')),
  constraint children_integration_status_check check (
    integration_status in ('pending', 'queued', 'synced', 'failed', 'not_required')
  )
);

create index if not exists children_mother_idx
  on public.children(mother_id, date_of_birth desc);
create index if not exists children_patient_idx
  on public.children(patient_id) where archived_at is null;
create unique index if not exists children_clinician_child_uidx
  on public.children(dawa_clinician_child_id)
  where dawa_clinician_child_id is not null;

drop trigger if exists set_children_updated_at on public.children;
create trigger set_children_updated_at
  before update on public.children
  for each row execute function public.set_updated_at();

alter table public.children enable row level security;
revoke all on table public.children from anon, authenticated;
grant select on table public.children to authenticated;
grant all on table public.children to service_role;

drop policy if exists children_select_allowed on public.children;
create policy children_select_allowed
  on public.children
  for select
  to authenticated
  using (
    public.is_admin()
    or (public.is_doctor() and public.doctor_assigned_to_mother(mother_id))
    or (
      patient_id = (select auth.uid())
      and archived_at is null
      and public.owns_mother(mother_id)
    )
  );

comment on table public.children is
  'Children followed in DawaMom baby mode. Mothers create and edit birth details through record_child_birth/update_child_birth_details only.';

-- ---------------------------------------------------------------------------
-- 3. Routine immunisation schedule (data, not code)
-- ---------------------------------------------------------------------------

create table if not exists public.child_vaccine_schedule (
  id uuid primary key default extensions.gen_random_uuid(),
  vaccine_code text not null,
  vaccine_name text not null,
  dose_number integer not null,
  dose_label text not null,
  age_in_days integer,
  display_order integer not null,
  active boolean not null default true,
  clinical_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint child_vaccine_schedule_dose_unique unique (vaccine_code, dose_number),
  constraint child_vaccine_schedule_code_check check (vaccine_code ~ '^[A-Z0-9_]{2,20}$'),
  constraint child_vaccine_schedule_dose_check check (dose_number between 0 and 10),
  constraint child_vaccine_schedule_age_check check (
    age_in_days is null or age_in_days between 0 and 1826
  ),
  -- A dose without a defined age cannot be due, so it cannot be active.
  constraint child_vaccine_schedule_active_age_check check (
    not active or age_in_days is not null
  )
);

drop trigger if exists set_child_vaccine_schedule_updated_at
  on public.child_vaccine_schedule;
create trigger set_child_vaccine_schedule_updated_at
  before update on public.child_vaccine_schedule
  for each row execute function public.set_updated_at();

alter table public.child_vaccine_schedule enable row level security;
revoke all on table public.child_vaccine_schedule from anon, authenticated;
grant select on table public.child_vaccine_schedule to authenticated;
grant all on table public.child_vaccine_schedule to service_role;

drop policy if exists child_vaccine_schedule_read_active
  on public.child_vaccine_schedule;
-- Inactive rows (open clinical questions) are invisible to every app user.
create policy child_vaccine_schedule_read_active
  on public.child_vaccine_schedule
  for select
  to authenticated
  using (active or public.is_admin());

insert into public.child_vaccine_schedule (
  vaccine_code, vaccine_name, dose_number, dose_label, age_in_days,
  display_order, active, clinical_note
) values
  ('BCG', 'BCG', 1, 'BCG', 0, 10, true, null),
  ('OPV', 'Polio (OPV)', 0, 'OPV 0', 0, 20, true, null),
  ('OPV', 'Polio (OPV)', 1, 'OPV 1', 42, 30, true, null),
  ('PENTA', 'Pentavalent', 1, 'Penta 1', 42, 40, true, null),
  ('PCV', 'Pneumococcal (PCV)', 1, 'PCV 1', 42, 50, true, null),
  ('ROTA', 'Rotavirus', 1, 'Rota 1', 42, 60, true, null),
  ('OPV', 'Polio (OPV)', 2, 'OPV 2', 70, 70, true, null),
  ('PENTA', 'Pentavalent', 2, 'Penta 2', 70, 80, true, null),
  ('PCV', 'Pneumococcal (PCV)', 2, 'PCV 2', 70, 90, true, null),
  ('ROTA', 'Rotavirus', 2, 'Rota 2', 70, 100, true, null),
  ('OPV', 'Polio (OPV)', 3, 'OPV 3', 98, 110, true, null),
  ('PENTA', 'Pentavalent', 3, 'Penta 3', 98, 120, true, null),
  ('PCV', 'Pneumococcal (PCV)', 3, 'PCV 3', 98, 130, true, null),
  ('ROTA', 'Rotavirus', 3, 'Rota 3', 98, 140, true, null),
  ('IPV', 'Polio (IPV)', 1, 'IPV 1', 98, 150, true, null),
  ('MALARIA', 'Malaria (R21)', 1, 'Malaria 1', 183, 160, false,
    'Open clinical question: confirm R21 is in the national schedule for target districts.'),
  ('MALARIA', 'Malaria (R21)', 2, 'Malaria 2', 213, 170, false,
    'Open clinical question: confirm R21 is in the national schedule for target districts.'),
  ('MALARIA', 'Malaria (R21)', 3, 'Malaria 3', 244, 180, false,
    'Open clinical question: confirm R21 is in the national schedule for target districts.'),
  ('MR', 'Measles-Rubella (MR)', 1, 'MR 1', 274, 190, true, null),
  ('IPV', 'Polio (IPV)', 2, 'IPV 2', 274, 200, false,
    'Open clinical question: confirm IPV dose 2 at 9 months.'),
  ('MR', 'Measles-Rubella (MR)', 2, 'MR 2', 548, 210, true, null),
  ('MALARIA', 'Malaria (R21)', 4, 'Malaria 4', 548, 220, false,
    'Open clinical question: confirm R21 is in the national schedule for target districts.'),
  ('OPV', 'Polio (OPV)', 4, 'OPV 4', null, 230, false,
    'Open clinical question: OPV 4 has no defined due age. Set age_in_days before activating.')
on conflict (vaccine_code, dose_number) do nothing;

comment on table public.child_vaccine_schedule is
  'Routine childhood immunisation schedule (Zambia EPI defaults). MUST be verified by a clinician against current MoH guidance before release. Inactive rows are open clinical questions and are hidden from app users.';

-- ---------------------------------------------------------------------------
-- 4. Clinician-recorded immunisations and growth (read-only for mothers)
-- ---------------------------------------------------------------------------

create table if not exists public.child_immunizations (
  id uuid primary key default extensions.gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  vaccine_code text not null,
  dose_number integer not null,
  date_given date not null,
  facility_name text,
  batch_number text,
  recorded_by_name text,
  dawa_clinician_record_id text not null,
  source_updated_at timestamptz,
  voided_at timestamptz,
  void_reason text,
  voided_by_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint child_immunizations_record_unique unique (dawa_clinician_record_id),
  constraint child_immunizations_dose_check check (dose_number between 0 and 10),
  constraint child_immunizations_text_check check (
    coalesce(length(facility_name), 0) <= 160
    and coalesce(length(batch_number), 0) <= 60
    and coalesce(length(recorded_by_name), 0) <= 160
    and coalesce(length(void_reason), 0) <= 500
  ),
  constraint child_immunizations_void_check check (
    (voided_at is null and void_reason is null)
    or (voided_at is not null and length(trim(void_reason)) >= 5)
  )
);

create index if not exists child_immunizations_child_idx
  on public.child_immunizations(child_id, date_given desc);

create table if not exists public.child_growth_measurements (
  id uuid primary key default extensions.gen_random_uuid(),
  child_id uuid not null references public.children(id) on delete cascade,
  measured_on date not null,
  weight_kg numeric(5, 2),
  length_height_cm numeric(5, 1),
  measurement_position text,
  muac_cm numeric(4, 1),
  facility_name text,
  recorded_by_name text,
  dawa_clinician_record_id text not null,
  source_updated_at timestamptz,
  voided_at timestamptz,
  void_reason text,
  voided_by_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint child_growth_record_unique unique (dawa_clinician_record_id),
  constraint child_growth_weight_check check (
    weight_kg is null or weight_kg between 0.5 and 30
  ),
  constraint child_growth_length_check check (
    length_height_cm is null or length_height_cm between 30 and 125
  ),
  constraint child_growth_muac_check check (
    muac_cm is null or muac_cm between 5 and 25
  ),
  constraint child_growth_position_check check (
    measurement_position is null or measurement_position in ('lying', 'standing')
  ),
  constraint child_growth_has_value_check check (
    weight_kg is not null or length_height_cm is not null or muac_cm is not null
  ),
  constraint child_growth_text_check check (
    coalesce(length(facility_name), 0) <= 160
    and coalesce(length(recorded_by_name), 0) <= 160
    and coalesce(length(void_reason), 0) <= 500
  ),
  constraint child_growth_void_check check (
    (voided_at is null and void_reason is null)
    or (voided_at is not null and length(trim(void_reason)) >= 5)
  )
);

create index if not exists child_growth_child_idx
  on public.child_growth_measurements(child_id, measured_on desc);

drop trigger if exists set_child_immunizations_updated_at
  on public.child_immunizations;
create trigger set_child_immunizations_updated_at
  before update on public.child_immunizations
  for each row execute function public.set_updated_at();

drop trigger if exists set_child_growth_updated_at
  on public.child_growth_measurements;
create trigger set_child_growth_updated_at
  before update on public.child_growth_measurements
  for each row execute function public.set_updated_at();

create or replace function public.can_read_child(p_child_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.children c
    where c.id = p_child_id
      and (
        public.is_admin()
        or (public.is_doctor() and public.doctor_assigned_to_mother(c.mother_id))
        or (
          c.patient_id = auth.uid()
          and c.archived_at is null
          and public.owns_mother(c.mother_id)
        )
      )
  );
$$;

revoke all on function public.can_read_child(uuid) from public, anon;
grant execute on function public.can_read_child(uuid) to authenticated;

alter table public.child_immunizations enable row level security;
alter table public.child_growth_measurements enable row level security;
revoke all on table public.child_immunizations from anon, authenticated;
revoke all on table public.child_growth_measurements from anon, authenticated;
grant select on table public.child_immunizations to authenticated;
grant select on table public.child_growth_measurements to authenticated;
grant all on table public.child_immunizations to service_role;
grant all on table public.child_growth_measurements to service_role;

-- Entries a clinician voided ("entered in error") disappear from the mother's
-- view; admin/clinical roles keep the full history.
drop policy if exists child_immunizations_select_allowed
  on public.child_immunizations;
create policy child_immunizations_select_allowed
  on public.child_immunizations
  for select
  to authenticated
  using (
    public.can_read_child(child_id)
    and (voided_at is null or public.is_admin() or public.is_doctor())
  );

drop policy if exists child_growth_select_allowed
  on public.child_growth_measurements;
create policy child_growth_select_allowed
  on public.child_growth_measurements
  for select
  to authenticated
  using (
    public.can_read_child(child_id)
    and (voided_at is null or public.is_admin() or public.is_doctor())
  );

comment on table public.child_immunizations is
  'Immunisations recorded in Dawa Clinician and mirrored server-to-server. Never written by Flutter.';
comment on table public.child_growth_measurements is
  'Growth measurements recorded in Dawa Clinician and mirrored server-to-server. Never written by Flutter.';

-- ---------------------------------------------------------------------------
-- 5. Mother-facing RPCs (birth details only)
-- ---------------------------------------------------------------------------

create or replace function public.validate_child_birth_details(
  p_name text,
  p_sex text,
  p_date_of_birth date,
  p_birth_weight_kg numeric,
  p_birth_length_cm numeric,
  p_place_of_birth text
)
returns void
language plpgsql
immutable
set search_path = public
as $$
begin
  if length(trim(coalesce(p_name, ''))) not between 1 and 80 then
    raise exception using errcode = '22023', message = 'Enter the baby''s name';
  end if;
  if p_sex is null or p_sex not in ('female', 'male') then
    raise exception using errcode = '22023', message = 'Choose the baby''s sex';
  end if;
  if p_date_of_birth is null then
    raise exception using errcode = '22023', message = 'Enter the date of birth';
  end if;
  if p_birth_weight_kg is null or p_birth_weight_kg not between 0.3 and 7.0 then
    raise exception using errcode = '22023', message = 'Birth weight must be between 0.3 and 7 kg';
  end if;
  if p_birth_length_cm is not null and p_birth_length_cm not between 20 and 65 then
    raise exception using errcode = '22023', message = 'Birth length must be between 20 and 65 cm';
  end if;
  if p_place_of_birth is not null and length(p_place_of_birth) > 120 then
    raise exception using errcode = '22023', message = 'Place of birth is too long';
  end if;
end;
$$;

create or replace function public.record_child_birth(
  p_name text,
  p_sex text,
  p_date_of_birth date,
  p_birth_weight_kg numeric,
  p_birth_length_cm numeric default null,
  p_place_of_birth text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target_profile_id uuid := auth.uid();
  target_mother_id uuid;
  existing_child_id uuid;
  new_child_id uuid;
begin
  if target_profile_id is null then
    raise exception using errcode = '42501', message = 'Authentication is required';
  end if;

  perform public.validate_child_birth_details(
    p_name, p_sex, p_date_of_birth, p_birth_weight_kg, p_birth_length_cm,
    p_place_of_birth
  );
  if p_date_of_birth > current_date then
    raise exception using errcode = '22023', message = 'Date of birth cannot be in the future';
  end if;
  if p_date_of_birth < (current_date - interval '60 months')::date then
    raise exception using errcode = '22023', message = 'Baby mode follows children under 5 years';
  end if;

  select id into target_mother_id
  from public.mothers
  where profile_id = target_profile_id;
  if target_mother_id is null then
    raise exception using errcode = 'P0001', message = 'Complete your personal profile first';
  end if;

  -- A retried submission (same name and birth date) returns the first child
  -- instead of creating a duplicate.
  select id into existing_child_id
  from public.children
  where mother_id = target_mother_id
    and archived_at is null
    and date_of_birth = p_date_of_birth
    and lower(trim(name)) = lower(trim(p_name))
  limit 1;
  if existing_child_id is not null then
    return existing_child_id;
  end if;

  insert into public.children (
    mother_id, patient_id, name, sex, date_of_birth, birth_weight_kg,
    birth_length_cm, place_of_birth, source, created_by, source_updated_at
  ) values (
    target_mother_id, target_profile_id, trim(p_name), p_sex, p_date_of_birth,
    p_birth_weight_kg, p_birth_length_cm, nullif(trim(p_place_of_birth), ''),
    'dawa_mom', target_profile_id, now()
  )
  returning id into new_child_id;

  update public.mothers
  set pregnancy_status = 'postpartum'
  where id = target_mother_id
    and pregnancy_status is distinct from 'postpartum';

  return new_child_id;
end;
$$;

create or replace function public.update_child_birth_details(
  p_child_id uuid,
  p_name text,
  p_sex text,
  p_date_of_birth date,
  p_birth_weight_kg numeric,
  p_birth_length_cm numeric default null,
  p_place_of_birth text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  child_row public.children%rowtype;
  earliest_record date;
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'Authentication is required';
  end if;
  perform public.validate_child_birth_details(
    p_name, p_sex, p_date_of_birth, p_birth_weight_kg, p_birth_length_cm,
    p_place_of_birth
  );
  if p_date_of_birth > current_date then
    raise exception using errcode = '22023', message = 'Date of birth cannot be in the future';
  end if;

  select * into child_row
  from public.children c
  where c.id = p_child_id
    and c.patient_id = auth.uid()
    and c.archived_at is null
    and public.owns_mother(c.mother_id)
  for update;
  if child_row.id is null then
    raise exception using errcode = 'P0002', message = 'Child was not found';
  end if;
  if child_row.source <> 'dawa_mom' then
    raise exception using
      errcode = '42501',
      message = 'These details were recorded by your clinic. Ask your health worker to correct them.';
  end if;

  select least(
    (select min(date_given) from public.child_immunizations
      where child_id = p_child_id and voided_at is null),
    (select min(measured_on) from public.child_growth_measurements
      where child_id = p_child_id and voided_at is null)
  ) into earliest_record;
  if earliest_record is not null and p_date_of_birth > earliest_record then
    raise exception using
      errcode = '22023',
      message = 'Date of birth cannot be after a recorded vaccine or measurement';
  end if;

  update public.children
  set name = trim(p_name),
      sex = p_sex,
      date_of_birth = p_date_of_birth,
      birth_weight_kg = p_birth_weight_kg,
      birth_length_cm = p_birth_length_cm,
      place_of_birth = nullif(trim(p_place_of_birth), ''),
      source_updated_at = now()
  where id = p_child_id;

  return p_child_id;
end;
$$;

-- A mother may remove a child she added by mistake, but only before a clinic
-- has recorded anything for that child. Removal is a soft archive.
create or replace function public.archive_own_child(p_child_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  child_row public.children%rowtype;
begin
  select * into child_row
  from public.children c
  where c.id = p_child_id
    and c.patient_id = auth.uid()
    and c.archived_at is null
    and public.owns_mother(c.mother_id)
  for update;
  if child_row.id is null then
    raise exception using errcode = 'P0002', message = 'Child was not found';
  end if;
  if child_row.source <> 'dawa_mom'
     or exists (select 1 from public.child_immunizations where child_id = p_child_id)
     or exists (select 1 from public.child_growth_measurements where child_id = p_child_id) then
    raise exception using
      errcode = '42501',
      message = 'This child has clinic records. Ask your health worker for help.';
  end if;
  update public.children
  set archived_at = now(), source_updated_at = now()
  where id = p_child_id;
end;
$$;

revoke all on function public.validate_child_birth_details(text, text, date, numeric, numeric, text)
  from public, anon;
revoke all on function public.record_child_birth(text, text, date, numeric, numeric, text)
  from public, anon;
revoke all on function public.update_child_birth_details(uuid, text, text, date, numeric, numeric, text)
  from public, anon;
revoke all on function public.archive_own_child(uuid) from public, anon;
grant execute on function public.record_child_birth(text, text, date, numeric, numeric, text)
  to authenticated;
grant execute on function public.update_child_birth_details(uuid, text, text, date, numeric, numeric, text)
  to authenticated;
grant execute on function public.archive_own_child(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Outbound child sync (existing outbox, new vocabulary)
-- ---------------------------------------------------------------------------

alter table public.integration_outbox
  drop constraint if exists integration_outbox_event_type_check;
alter table public.integration_outbox
  add constraint integration_outbox_event_type_check check (
    event_type in (
      'patient.upsert', 'patient.archived',
      'appointment.created', 'appointment.cancelled',
      'risk_alert.upsert', 'risk_alert.archived',
      'care_item.upsert', 'care_item.archived',
      'child.upsert', 'child.archived'
    )
  );

alter table public.integration_outbox
  drop constraint if exists integration_outbox_aggregate_type_check;
alter table public.integration_outbox
  add constraint integration_outbox_aggregate_type_check check (
    aggregate_type in ('mother', 'appointment', 'risk_alert', 'care_item', 'child')
  );

create or replace function public.build_dawa_mom_child_sync_payload_from_row(
  p_child jsonb,
  p_effective_at timestamptz default null,
  p_source_deleted_at timestamptz default null
)
returns jsonb
language plpgsql
immutable
set search_path = public
as $$
declare
  row_updated_at timestamptz;
begin
  if p_child is null or jsonb_typeof(p_child) <> 'object' then
    raise exception using errcode = '22023', message = 'Child row is required';
  end if;
  row_updated_at := nullif(p_child ->> 'updated_at', '')::timestamptz;
  return jsonb_build_object(
    'source', 'dawa_mom',
    'source_child_id', p_child ->> 'id',
    'source_mother_id', p_child ->> 'mother_id',
    'name', p_child ->> 'name',
    'sex', p_child ->> 'sex',
    'date_of_birth', p_child ->> 'date_of_birth',
    'birth_weight_kg', p_child -> 'birth_weight_kg',
    'birth_length_cm', p_child -> 'birth_length_cm',
    'place_of_birth', p_child ->> 'place_of_birth',
    'source_created_at', p_child -> 'created_at',
    'source_updated_at', greatest(
      coalesce(row_updated_at, to_timestamp(0)),
      coalesce(p_effective_at, row_updated_at, now())
    ),
    'source_deleted_at', p_source_deleted_at
  );
end;
$$;

revoke all on function public.build_dawa_mom_child_sync_payload_from_row(jsonb, timestamptz, timestamptz)
  from public, anon, authenticated;

create or replace function public.enqueue_dawa_mom_child_sync()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  effective_at timestamptz;
  archived boolean;
begin
  -- Rows written by the inbound receiver (clinician-created children, mapping
  -- write-backs) must never echo back to Dawa Clinician.
  if coalesce(current_setting('dawa.integration_transition', true), '') = 'allowed' then
    return coalesce(new, old);
  end if;
  -- Clinician-created children are owned by Dawa Clinician.
  if coalesce(new.source, old.source) <> 'dawa_mom' then
    return coalesce(new, old);
  end if;

  archived := tg_op = 'DELETE' or new.archived_at is not null;
  effective_at := case when tg_op = 'DELETE' then now() else new.updated_at end;

  insert into public.integration_outbox (
    event_type, aggregate_type, aggregate_id, payload
  ) values (
    case when archived then 'child.archived' else 'child.upsert' end,
    'child',
    coalesce(new.id, old.id),
    public.build_dawa_mom_child_sync_payload_from_row(
      to_jsonb(coalesce(new, old)),
      effective_at,
      case
        when tg_op = 'DELETE' then effective_at
        when new.archived_at is not null then new.archived_at
        else null
      end
    )
  );
  return coalesce(new, old);
end;
$$;

revoke all on function public.enqueue_dawa_mom_child_sync() from public;

drop trigger if exists enqueue_dawa_mom_child_sync on public.children;
-- Integration mapping columns are deliberately absent from the column list.
create trigger enqueue_dawa_mom_child_sync
  after insert or delete or update of name, sex, date_of_birth, birth_weight_kg,
    birth_length_cm, place_of_birth, archived_at
  on public.children
  for each row execute function public.enqueue_dawa_mom_child_sync();

-- Same recoverable-lease claim as 202610090001, with `child` ordered behind its
-- own earlier events like the other mirrored aggregates.
create or replace function public.claim_dawa_platform_outbox_events(
  p_limit integer,
  p_worker_id text
)
returns setof public.integration_outbox
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_worker_id is null or length(trim(p_worker_id)) < 8 then
    raise exception 'A valid worker id is required';
  end if;
  return query
  with candidates as (
    select o.id
    from public.integration_outbox o
    where (
      (o.status in ('pending', 'retrying') and o.next_attempt_at <= now())
      or (o.status = 'processing' and o.processing_started_at < now() - interval '10 minutes')
    ) and not exists (
      select 1
      from public.integration_outbox earlier
      where earlier.aggregate_type = o.aggregate_type
        and earlier.aggregate_id = o.aggregate_id
        and (earlier.created_at, earlier.id) < (o.created_at, o.id)
        and (
          (o.aggregate_type = 'appointment' and earlier.status <> 'completed')
          or (
            o.aggregate_type in ('mother', 'risk_alert', 'care_item', 'child')
            and earlier.status not in ('completed', 'permanently_failed')
          )
        )
    )
    order by o.next_attempt_at, o.created_at
    for update skip locked
    limit greatest(1, least(coalesce(p_limit, 10), 50))
  )
  update public.integration_outbox o
  set status = 'processing',
      attempt_count = o.attempt_count + 1,
      processing_started_at = now(),
      locked_by = trim(p_worker_id),
      updated_at = now()
  from candidates c
  where o.id = c.id
  returning o.*;
end;
$$;

-- Same completion contract as 202610090001 plus a `child` mapping branch.
create or replace function public.complete_dawa_platform_outbox_event(
  p_job_id uuid,
  p_worker_id text,
  p_success boolean,
  p_destination_id text default null,
  p_error_code text default null,
  p_retry_at timestamptz default null,
  p_permanent boolean default false
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  target_event public.integration_outbox%rowtype;
  final_status text;
  safe_error_code text;
begin
  perform set_config('dawa.integration_transition', 'allowed', true);
  final_status := case
    when p_success then 'completed'
    when p_permanent then 'permanently_failed'
    else 'retrying'
  end;
  safe_error_code := left(nullif(trim(p_error_code), ''), 120);
  update public.integration_outbox o
  set status = final_status,
      destination_id = case when p_success then coalesce(nullif(trim(p_destination_id), ''), o.destination_id) else o.destination_id end,
      last_error_code = case when p_success then null else safe_error_code end,
      next_attempt_at = case when p_success or p_permanent then o.next_attempt_at else coalesce(p_retry_at, now() + interval '15 minutes') end,
      processing_started_at = null,
      locked_by = null,
      processed_at = case when p_success or p_permanent then now() else null end,
      updated_at = now()
  where o.id = p_job_id and o.status = 'processing' and o.locked_by = trim(p_worker_id)
  returning o.* into target_event;
  if target_event.id is null then
    raise exception 'Integration event is not claimed by this worker';
  end if;

  if target_event.aggregate_type = 'child' then
    update public.children c
    set dawa_clinician_child_id = case
          when p_success then coalesce(nullif(trim(p_destination_id), ''), c.dawa_clinician_child_id)
          else c.dawa_clinician_child_id
        end,
        integration_status = case
          when p_success then 'synced'
          when p_permanent then 'failed'
          else 'queued'
        end,
        integration_synced_at = case when p_success then now() else c.integration_synced_at end,
        integration_error_code = case when p_success then null else safe_error_code end
    where c.id = target_event.aggregate_id;
  elsif target_event.aggregate_type = 'care_item' then
    perform set_config('dawa.care_plan_transition', 'allowed', true);
    update public.care_plan_items item
    set dawa_clinician_care_item_id = case
          when p_success then coalesce(nullif(trim(p_destination_id), ''), item.dawa_clinician_care_item_id)
          else item.dawa_clinician_care_item_id
        end,
        integration_status = case
          when p_success then 'synced'
          when p_permanent then 'failed'
          else 'queued'
        end,
        integration_synced_at = case when p_success then now() else item.integration_synced_at end,
        integration_error_code = case when p_success then null else safe_error_code end
    where item.id = target_event.aggregate_id;
  elsif target_event.aggregate_type = 'mother' then
    update public.mothers m
    set dawa_clinician_patient_id = case when p_success then coalesce(nullif(trim(p_destination_id), ''), m.dawa_clinician_patient_id) else m.dawa_clinician_patient_id end,
        dawa_clinician_synced_at = case when p_success then now() else m.dawa_clinician_synced_at end,
        dawa_clinician_sync_error_code = case when p_success then null else safe_error_code end
    where m.id = target_event.aggregate_id;
  elsif target_event.aggregate_type = 'appointment' then
    update public.appointments a
    set dawa_clinician_appointment_id = case when p_success then coalesce(nullif(trim(p_destination_id), ''), a.dawa_clinician_appointment_id) else a.dawa_clinician_appointment_id end,
        external_appointment_id = case when p_success then coalesce(nullif(trim(p_destination_id), ''), a.external_appointment_id) else a.external_appointment_id end,
        integration_status = case when p_success then 'synced' when p_permanent then 'failed' else 'queued' end,
        integration_synced_at = case when p_success then now() else a.integration_synced_at end,
        integration_error_code = case when p_success then null else safe_error_code end
    where a.id = target_event.aggregate_id;
  elsif target_event.aggregate_type = 'risk_alert' then
    update public.clinician_risk_alerts a
    set dawa_clinician_alert_id = case when p_success then coalesce(nullif(trim(p_destination_id), ''), a.dawa_clinician_alert_id) else a.dawa_clinician_alert_id end,
        integration_status = case when p_success then 'synced' when p_permanent then 'failed' else 'queued' end,
        integration_synced_at = case when p_success then now() else a.integration_synced_at end,
        integration_error_code = case when p_success then null else safe_error_code end
    where a.id = target_event.aggregate_id;
  end if;
end;
$$;

revoke all on function public.claim_dawa_platform_outbox_events(integer, text)
  from public, anon, authenticated;
revoke all on function public.complete_dawa_platform_outbox_event(
  uuid, text, boolean, text, text, timestamptz, boolean
) from public, anon, authenticated;
grant execute on function public.claim_dawa_platform_outbox_events(integer, text)
  to service_role;
grant execute on function public.complete_dawa_platform_outbox_event(
  uuid, text, boolean, text, text, timestamptz, boolean
) to service_role;

-- ---------------------------------------------------------------------------
-- 7. Inbound child-health events from Dawa Clinician (idempotent)
-- ---------------------------------------------------------------------------

create or replace function public.apply_dawa_clinician_child_health_event(
  p_event_id uuid,
  p_event_type text,
  p_payload jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  previous_result jsonb;
  normalized_event text := lower(trim(coalesce(p_event_type, '')));
  child_row public.children%rowtype;
  mother_row public.mothers%rowtype;
  clinician_child_id text := nullif(trim(p_payload ->> 'clinician_child_id'), '');
  source_child_id uuid;
  record_id text := nullif(trim(p_payload ->> 'record_id'), '');
  incoming_updated_at timestamptz := coalesce(
    nullif(p_payload ->> 'source_updated_at', '')::timestamptz, now()
  );
  is_void boolean := normalized_event like '%.voided';
  void_reason_text text := nullif(trim(coalesce(p_payload ->> 'void_reason', '')), '');
  voided_at_value timestamptz;
  existing_updated_at timestamptz;
  target_id uuid;
  action text;
  result_payload jsonb;
  dob date;
  sex_value text;
  event_date date;
  weight_value numeric;
  length_value numeric;
  muac_value numeric;
  position_value text;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_event_id::text, 0));
  perform set_config('dawa.integration_transition', 'allowed', true);

  select e.result into previous_result
  from public.processed_integration_events e
  where e.source = 'dawa_clinician'
    and e.event_id = p_event_id;
  if previous_result is not null then
    return previous_result;
  end if;

  if normalized_event not in (
    'child.upsert',
    'child_immunization.upsert', 'child_immunization.voided',
    'child_growth.upsert', 'child_growth.voided'
  ) then
    raise exception using errcode = '22023', message = 'Unsupported child health event';
  end if;
  if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception using errcode = '22023', message = 'Event payload is required';
  end if;
  if clinician_child_id is null then
    raise exception using errcode = '22023', message = 'Clinician child id is required';
  end if;

  begin
    source_child_id := nullif(trim(p_payload ->> 'source_child_id'), '')::uuid;
  exception when invalid_text_representation then
    raise exception using errcode = '22023', message = 'Invalid source child id';
  end;

  perform pg_advisory_xact_lock(hashtextextended('dawa-child:' || clinician_child_id, 0));

  select * into child_row
  from public.children c
  where (source_child_id is not null and c.id = source_child_id)
     or c.dawa_clinician_child_id = clinician_child_id
  order by case when c.id = source_child_id then 0 else 1 end
  limit 1
  for update;

  if normalized_event = 'child.upsert' then
    dob := nullif(p_payload ->> 'date_of_birth', '')::date;
    sex_value := lower(nullif(trim(p_payload ->> 'sex'), ''));
    if dob is null or dob > current_date or sex_value not in ('female', 'male')
       or length(trim(coalesce(p_payload ->> 'name', ''))) not between 1 and 80 then
      raise exception using errcode = '22023', message = 'Invalid child details';
    end if;

    if child_row.id is null then
      begin
        select * into mother_row
        from public.mothers m
        where m.id = nullif(trim(p_payload ->> 'source_mother_id'), '')::uuid;
      exception when invalid_text_representation then
        raise exception using errcode = '22023', message = 'Invalid source mother id';
      end;
      if mother_row.id is null then
        raise exception using errcode = 'P0002', message = 'Mother was not found';
      end if;
      insert into public.children (
        mother_id, patient_id, name, sex, date_of_birth, birth_weight_kg,
        birth_length_cm, place_of_birth, source, dawa_clinician_child_id,
        integration_status, integration_synced_at, source_updated_at
      ) values (
        mother_row.id, mother_row.profile_id, trim(p_payload ->> 'name'),
        sex_value, dob,
        nullif(p_payload ->> 'birth_weight_kg', '')::numeric,
        nullif(p_payload ->> 'birth_length_cm', '')::numeric,
        nullif(trim(coalesce(p_payload ->> 'place_of_birth', '')), ''),
        'dawa_clinician', clinician_child_id, 'not_required', now(),
        incoming_updated_at
      )
      returning id into target_id;
      action := 'inserted';
    elsif child_row.source = 'dawa_mom' then
      -- Mother-entered details stay authoritative; only record the mapping.
      update public.children
      set dawa_clinician_child_id = coalesce(dawa_clinician_child_id, clinician_child_id)
      where id = child_row.id;
      target_id := child_row.id;
      action := 'mapped';
    elsif child_row.source_updated_at is not null
          and incoming_updated_at <= child_row.source_updated_at then
      target_id := child_row.id;
      action := 'stale_noop';
    else
      update public.children
      set name = trim(p_payload ->> 'name'),
          sex = sex_value,
          date_of_birth = dob,
          birth_weight_kg = nullif(p_payload ->> 'birth_weight_kg', '')::numeric,
          birth_length_cm = nullif(p_payload ->> 'birth_length_cm', '')::numeric,
          place_of_birth = nullif(trim(coalesce(p_payload ->> 'place_of_birth', '')), ''),
          source_updated_at = incoming_updated_at
      where id = child_row.id;
      target_id := child_row.id;
      action := 'updated';
    end if;
  else
    if child_row.id is null then
      -- Ordering on the clinician side delivers the child first; if it is not
      -- here yet the event is retried rather than dropped.
      raise exception using errcode = 'P0002', message = 'Child was not found';
    end if;
    if record_id is null then
      raise exception using errcode = '22023', message = 'Record id is required';
    end if;
    if child_row.dawa_clinician_child_id is null then
      update public.children set dawa_clinician_child_id = clinician_child_id
      where id = child_row.id;
    end if;
    if is_void then
      if void_reason_text is null or length(void_reason_text) < 5 then
        raise exception using errcode = '22023', message = 'A void reason is required';
      end if;
      voided_at_value := coalesce(nullif(p_payload ->> 'voided_at', '')::timestamptz, now());
    end if;

    if normalized_event like 'child_immunization.%' then
      event_date := nullif(p_payload ->> 'date_given', '')::date;
      if event_date is null or event_date > current_date or event_date < child_row.date_of_birth then
        raise exception using errcode = '22023', message = 'Invalid vaccination date';
      end if;
      if not exists (
        select 1 from public.child_vaccine_schedule s
        where s.vaccine_code = upper(p_payload ->> 'vaccine_code')
          and s.dose_number = (p_payload ->> 'dose_number')::integer
      ) then
        raise exception using errcode = '22023', message = 'Unknown vaccine dose';
      end if;

      select source_updated_at into existing_updated_at
      from public.child_immunizations where dawa_clinician_record_id = record_id;

      if existing_updated_at is not null and incoming_updated_at <= existing_updated_at then
        action := 'stale_noop';
      else
        insert into public.child_immunizations (
          child_id, vaccine_code, dose_number, date_given, facility_name,
          batch_number, recorded_by_name, dawa_clinician_record_id,
          source_updated_at, voided_at, void_reason, voided_by_name
        ) values (
          child_row.id, upper(p_payload ->> 'vaccine_code'),
          (p_payload ->> 'dose_number')::integer, event_date,
          left(nullif(trim(coalesce(p_payload ->> 'facility_name', '')), ''), 160),
          left(nullif(trim(coalesce(p_payload ->> 'batch_number', '')), ''), 60),
          left(nullif(trim(coalesce(p_payload ->> 'recorded_by_name', '')), ''), 160),
          record_id, incoming_updated_at,
          case when is_void then voided_at_value end,
          case when is_void then left(void_reason_text, 500) end,
          case when is_void then left(nullif(trim(coalesce(p_payload ->> 'voided_by_name', '')), ''), 160) end
        )
        on conflict (dawa_clinician_record_id) do update
        set vaccine_code = excluded.vaccine_code,
            dose_number = excluded.dose_number,
            date_given = excluded.date_given,
            facility_name = excluded.facility_name,
            batch_number = excluded.batch_number,
            recorded_by_name = excluded.recorded_by_name,
            source_updated_at = excluded.source_updated_at,
            voided_at = excluded.voided_at,
            void_reason = excluded.void_reason,
            voided_by_name = excluded.voided_by_name;
        action := case when is_void then 'voided' else 'upserted' end;
      end if;
      select id into target_id from public.child_immunizations
      where dawa_clinician_record_id = record_id;
    else
      event_date := nullif(p_payload ->> 'measured_on', '')::date;
      weight_value := nullif(p_payload ->> 'weight_kg', '')::numeric;
      length_value := nullif(p_payload ->> 'length_height_cm', '')::numeric;
      muac_value := nullif(p_payload ->> 'muac_cm', '')::numeric;
      position_value := lower(nullif(trim(p_payload ->> 'measurement_position'), ''));
      if event_date is null or event_date > current_date or event_date < child_row.date_of_birth then
        raise exception using errcode = '22023', message = 'Invalid measurement date';
      end if;
      if (weight_value is null and length_value is null and muac_value is null)
         or (weight_value is not null and weight_value not between 0.5 and 30)
         or (length_value is not null and length_value not between 30 and 125)
         or (muac_value is not null and muac_value not between 5 and 25)
         or (position_value is not null and position_value not in ('lying', 'standing')) then
        raise exception using errcode = '22023', message = 'Invalid growth measurement';
      end if;

      select source_updated_at into existing_updated_at
      from public.child_growth_measurements where dawa_clinician_record_id = record_id;

      if existing_updated_at is not null and incoming_updated_at <= existing_updated_at then
        action := 'stale_noop';
      else
        insert into public.child_growth_measurements (
          child_id, measured_on, weight_kg, length_height_cm,
          measurement_position, muac_cm, facility_name, recorded_by_name,
          dawa_clinician_record_id, source_updated_at, voided_at, void_reason,
          voided_by_name
        ) values (
          child_row.id, event_date, weight_value, length_value, position_value,
          muac_value,
          left(nullif(trim(coalesce(p_payload ->> 'facility_name', '')), ''), 160),
          left(nullif(trim(coalesce(p_payload ->> 'recorded_by_name', '')), ''), 160),
          record_id, incoming_updated_at,
          case when is_void then voided_at_value end,
          case when is_void then left(void_reason_text, 500) end,
          case when is_void then left(nullif(trim(coalesce(p_payload ->> 'voided_by_name', '')), ''), 160) end
        )
        on conflict (dawa_clinician_record_id) do update
        set measured_on = excluded.measured_on,
            weight_kg = excluded.weight_kg,
            length_height_cm = excluded.length_height_cm,
            measurement_position = excluded.measurement_position,
            muac_cm = excluded.muac_cm,
            facility_name = excluded.facility_name,
            recorded_by_name = excluded.recorded_by_name,
            source_updated_at = excluded.source_updated_at,
            voided_at = excluded.voided_at,
            void_reason = excluded.void_reason,
            voided_by_name = excluded.voided_by_name;
        action := case when is_void then 'voided' else 'upserted' end;
      end if;
      select id into target_id from public.child_growth_measurements
      where dawa_clinician_record_id = record_id;
    end if;
  end if;

  result_payload := jsonb_build_object(
    'ok', true,
    'event_id', p_event_id,
    'event_type', normalized_event,
    'action', action,
    'child_id', coalesce(child_row.id, case when normalized_event = 'child.upsert' then target_id end),
    'record_id', target_id
  );

  insert into public.processed_integration_events (
    source, event_id, event_type, aggregate_id, destination_id, result
  ) values (
    'dawa_clinician', p_event_id, normalized_event,
    coalesce(child_row.id, target_id), target_id::text, result_payload
  )
  on conflict (source, event_id) do nothing;

  return result_payload;
end;
$$;

revoke all on function public.apply_dawa_clinician_child_health_event(uuid, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.apply_dawa_clinician_child_health_event(uuid, text, jsonb)
  to service_role;

comment on function public.apply_dawa_clinician_child_health_event(uuid, text, jsonb) is
  'Service-role-only idempotent receiver for Dawa Clinician child, immunisation and growth events.';

notify pgrst, 'reload schema';

commit;
