-- Child Health ID for the QR code on a child's card (feature/child-qr-lookup).
--
-- Existing-data impact: every existing child gets a new random ID. The ID is
-- generated where the child is created and travels in child.upsert, so both
-- apps show the same ID. Receivers keep an existing ID.

begin;

-- Child Health ID: random and opaque (no name, date or phone), e.g. DWC-7KQM-X3PA.
-- The alphabet leaves out 0/O and 1/I/L so the ID can be read out at the clinic.
create or replace function public.generate_child_health_id()
returns text
language plpgsql
volatile
set search_path = public
as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  hex text := replace(gen_random_uuid()::text, '-', '');
  code text := '';
  i integer;
begin
  for i in 0..7 loop
    code := code || substr(alphabet, (('x' || substr(hex, i * 2 + 1, 2))::bit(8)::integer % 31) + 1, 1);
  end loop;
  return 'DWC-' || substr(code, 1, 4) || '-' || substr(code, 5, 4);
end;
$$;

-- Accepts "dwc7kqmx3pa", "DWC-7KQM-X3PA" or a scanned "dawa-child:DWC-7KQM-X3PA".
create or replace function public.normalize_child_health_id(p_value text)
returns text
language sql
immutable
set search_path = public
as $$
  select case
    when length(c) = 11 and left(c, 3) = 'DWC'
      then 'DWC-' || substr(c, 4, 4) || '-' || substr(c, 8, 4)
    else null
  end
  from (
    select upper(regexp_replace(regexp_replace(coalesce(p_value, ''), '^dawa-child:', '', 'i'), '[^A-Za-z0-9]', '', 'g')) as c
  ) normalized;
$$;

alter table public.children add column if not exists child_health_id text;
update public.children set child_health_id = public.generate_child_health_id()
where child_health_id is null;
alter table public.children alter column child_health_id set default public.generate_child_health_id();
alter table public.children alter column child_health_id set not null;
alter table public.children drop constraint if exists children_child_health_id_format_check;
alter table public.children add constraint children_child_health_id_format_check
  check (child_health_id ~ '^DWC-[A-HJKMNP-Z2-9]{4}-[A-HJKMNP-Z2-9]{4}$');
create unique index if not exists children_child_health_id_uidx on public.children(child_health_id);

comment on column public.children.child_health_id is
  'Opaque Child Health ID shown as a QR code to mothers and used by clinicians to find the child. Carries no personal data. Shared across DawaMom and DawaClinician through child sync.';

-- The outbound child payload now carries the Child Health ID (202611300001
-- body plus one key).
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
    'child_health_id', p_child ->> 'child_health_id',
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

-- Clinician-created children keep the clinician's Child Health ID
-- (202611300001 body; only the children insert changes).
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
        integration_status, integration_synced_at, source_updated_at,
        child_health_id
      ) values (
        mother_row.id, mother_row.profile_id, trim(p_payload ->> 'name'),
        sex_value, dob,
        nullif(p_payload ->> 'birth_weight_kg', '')::numeric,
        nullif(p_payload ->> 'birth_length_cm', '')::numeric,
        nullif(trim(coalesce(p_payload ->> 'place_of_birth', '')), ''),
        'dawa_clinician', clinician_child_id, 'not_required', now(),
        incoming_updated_at,
        coalesce(
          public.normalize_child_health_id(p_payload ->> 'child_health_id'),
          public.generate_child_health_id()
        )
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

notify pgrst, 'reload schema';

commit;
