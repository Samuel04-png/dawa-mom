-- Postnatal Phase 2: vitamin A and deworming as schedule data, and links
-- between a mother's booked clinic visits and her child.
--
-- CLINICAL VERIFICATION REQUIRED BEFORE RELEASE: the vitamin A and deworming
-- rows follow the agreed defaults (vitamin A at 6 months, then every 6 months
-- to 59 months; deworming every 6 months from 12 to 59 months) and must be
-- checked against current Zambia Child Health Week guidance.
--
-- Existing-data impact: additive. Existing schedule rows become category
-- 'vaccine'. No appointment row is changed: the child link lives in its own
-- owner-scoped table because patients may only cancel appointments.

begin;

alter table public.child_vaccine_schedule
  add column if not exists category text not null default 'vaccine';
alter table public.child_vaccine_schedule
  drop constraint if exists child_vaccine_schedule_category_check;
alter table public.child_vaccine_schedule
  add constraint child_vaccine_schedule_category_check
  check (category in ('vaccine', 'vitamin_a', 'deworming'));

insert into public.child_vaccine_schedule (
  vaccine_code, vaccine_name, dose_number, dose_label, age_in_days,
  display_order, active, category, clinical_note
) values
  ('VITA', 'Vitamin A 100,000 IU', 1, 'Vitamin A 1', 183, 301, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 2, 'Vitamin A 2', 365, 302, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 3, 'Vitamin A 3', 548, 303, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 4, 'Vitamin A 4', 730, 304, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 5, 'Vitamin A 5', 913, 305, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 6, 'Vitamin A 6', 1096, 306, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 7, 'Vitamin A 7', 1278, 307, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 8, 'Vitamin A 8', 1461, 308, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('VITA', 'Vitamin A 200,000 IU', 9, 'Vitamin A 9', 1643, 309, true, 'vitamin_a',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 1, 'Deworming 1', 365, 401, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 2, 'Deworming 2', 548, 402, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 3, 'Deworming 3', 730, 403, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 4, 'Deworming 4', 913, 404, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 5, 'Deworming 5', 1096, 405, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 6, 'Deworming 6', 1278, 406, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 7, 'Deworming 7', 1461, 407, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.'),
  ('DEWORM', 'Albendazole or mebendazole', 8, 'Deworming 8', 1643, 408, true, 'deworming',
    'Verify dose and timing against current Zambia Child Health Week guidance.')
on conflict (vaccine_code, dose_number) do nothing;

-- ---------------------------------------------------------------------------
-- Child visit links
-- ---------------------------------------------------------------------------

create table if not exists public.child_appointment_links (
  appointment_id uuid primary key references public.appointments(id) on delete cascade,
  child_id uuid not null references public.children(id) on delete cascade,
  patient_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
create index if not exists child_appointment_links_child_idx
  on public.child_appointment_links(child_id);

alter table public.child_appointment_links enable row level security;
revoke all on table public.child_appointment_links from anon, authenticated;
grant select on table public.child_appointment_links to authenticated;
grant all on table public.child_appointment_links to service_role;

drop policy if exists child_appointment_links_select on public.child_appointment_links;
create policy child_appointment_links_select on public.child_appointment_links
  for select to authenticated
  using (patient_id = (select auth.uid()) or public.is_admin() or public.is_doctor());

-- Links a visit the mother booked to one of her children. Both must be hers.
create or replace function public.link_child_appointment(
  p_appointment_id uuid,
  p_child_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception using errcode = '42501', message = 'Authentication is required';
  end if;
  if not exists (
    select 1 from public.appointments a
    where a.id = p_appointment_id and a.patient_id = auth.uid()
  ) or not exists (
    select 1 from public.children c
    where c.id = p_child_id and c.patient_id = auth.uid() and c.archived_at is null
  ) then
    raise exception using errcode = 'P0002', message = 'Visit or child was not found';
  end if;
  insert into public.child_appointment_links (appointment_id, child_id, patient_id)
  values (p_appointment_id, p_child_id, auth.uid())
  on conflict (appointment_id) do update set child_id = excluded.child_id;
end;
$$;

revoke all on function public.link_child_appointment(uuid, uuid) from public, anon;
grant execute on function public.link_child_appointment(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Reminders cover vaccines and supplements (copy is product-neutral)
-- ---------------------------------------------------------------------------

create or replace function public.create_child_vaccine_reminders(
  p_today date default (now() at time zone 'Africa/Lusaka')::date,
  p_lead_days integer default 3
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  inserted integer;
begin
  with visits as (
    select
      c.id as child_id,
      c.patient_id,
      c.name as child_name,
      c.date_of_birth + s.age_in_days as due_on,
      string_agg(s.dose_label, ', ' order by s.display_order) as doses
    from public.children c
    join public.child_vaccine_schedule s on s.active and s.age_in_days is not null
    left join public.dawa_mom_user_preferences p on p.profile_id = c.patient_id
    where c.archived_at is null
      and c.date_of_birth > (p_today - interval '60 months')::date
      and coalesce(p.child_health_notifications, true)
      and not exists (
        select 1 from public.child_immunizations i
        where i.child_id = c.id
          and i.vaccine_code = s.vaccine_code
          and i.dose_number = s.dose_number
          and i.voided_at is null
      )
    group by c.id, c.patient_id, c.name, c.date_of_birth + s.age_in_days
  ),
  candidates as (
    select v.*,
      case
        when v.due_on between p_today and p_today + greatest(0, p_lead_days)
          then 'child_vaccine_due'
        when v.due_on < p_today and v.due_on >= p_today - 60
          then 'child_vaccine_overdue'
      end as template
    from visits v
  )
  insert into public.notifications (
    profile_id, category, template_key, title, body, public_title,
    public_body, route, source_type, source_id
  )
  select
    c.patient_id,
    'child_health',
    c.template || ':' || to_char(c.due_on, 'YYYY-MM-DD'),
    case c.template
      when 'child_vaccine_due' then 'Clinic visit coming up'
      else 'Clinic visit to catch up'
    end,
    left(case c.template
      when 'child_vaccine_due' then
        c.child_name || '’s next clinic visit is due on ' || to_char(c.due_on, 'FMDD Mon YYYY')
          || ': ' || c.doses || '. Take the baby’s card to the clinic.'
      else
        c.child_name || '’s visit from ' || to_char(c.due_on, 'FMDD Mon YYYY')
          || ' is not recorded yet: ' || c.doses
          || '. It is not too late. Visit your clinic when you can.'
    end, 500),
    'DawaMom reminder',
    'Open DawaMom to see an update about your child.',
    '/periodTracker',
    'child_vaccine',
    c.child_id
  from candidates c
  where c.template is not null
  on conflict (profile_id, source_type, source_id, template_key) do nothing;

  get diagnostics inserted = row_count;
  return inserted;
end;
$$;

revoke all on function public.create_child_vaccine_reminders(date, integer)
  from public, anon, authenticated;
grant execute on function public.create_child_vaccine_reminders(date, integer)
  to service_role;

notify pgrst, 'reload schema';

commit;
