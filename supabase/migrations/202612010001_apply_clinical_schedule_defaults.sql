begin;

-- Clinical schedule defaults agreed 2026-12-01 while Dr Kalisto's review is
-- pending. Sources:
--   * Malaria vaccine in Zambia: launched 27 Oct 2025 in 83 of 88 target
--     districts, remaining 5 in 2026 (no district targeting needed).
--     https://www.afro.who.int/countries/zambia/news/zambia-launches-malaria-vaccine-protect-over-half-million-children
--     https://www.gavi.org/vaccineswork/zambia-rolls-out-malaria-vaccine-and-not-moment-too-soon
--     Sources name different products (R21/Matrix-M vs RTS,S), so the label
--     stays generic: "Malaria vaccine".
--   * Birth-dose windows (OPV 0 within 14 days; BCG catch-up to 12 months):
--     WHO summary of routine immunization recommendations (Table 1, Jan 2025)
--     https://cdn.who.int/media/docs/default-source/immunization/immunization_schedules/table_1_january_2025_web_english.pdf
--   * Vitamin A 100,000 IU at 6-11 months then 200,000 IU every 6 months to 59
--     months; albendazole 200 mg under 24 months, 400 mg from 24 months, every
--     6 months from 12 months: Zambia's 6-monthly Child Health Week rounds.
--   * IPV 2 and OPV 4 stay inactive: no Zambian source confirms them.

alter table public.child_vaccine_schedule
  add column if not exists max_age_in_days integer;
alter table public.child_vaccine_schedule
  drop constraint if exists child_vaccine_schedule_max_age_check;
alter table public.child_vaccine_schedule
  add constraint child_vaccine_schedule_max_age_check check (
    max_age_in_days is null or (age_in_days is not null and max_age_in_days >= age_in_days)
  );

comment on column public.child_vaccine_schedule.max_age_in_days is
  'Oldest age (days) at which the dose may still be given. After it the dose is shown as "window passed", not overdue.';

update public.child_vaccine_schedule
set max_age_in_days = 14,
    clinical_note = 'Birth dose: give within the first 14 days (WHO Table 1, Jan 2025).'
where vaccine_code = 'OPV' and dose_number = 0;

update public.child_vaccine_schedule
set max_age_in_days = 365,
    clinical_note = 'Give at birth; catch-up allowed up to 12 months (WHO Table 1, Jan 2025).'
where vaccine_code = 'BCG' and dose_number = 1;

update public.child_vaccine_schedule
set active = true,
    vaccine_name = 'Malaria vaccine',
    dose_label = 'Malaria ' || dose_number,
    clinical_note = 'Zambia national rollout from 27 Oct 2025 (WHO AFRO, Gavi). Product varies by source; label kept generic.'
where vaccine_code = 'MALARIA' and dose_number between 1 and 4;

update public.child_vaccine_schedule
set clinical_note = 'Inactive: no Zambian source confirms IPV dose 2 at 9 months. Clinical review pending.'
where vaccine_code = 'IPV' and dose_number = 2;

update public.child_vaccine_schedule
set clinical_note = 'Inactive: OPV 4 has no defined due age in Zambian guidance found. Clinical review pending.'
where vaccine_code = 'OPV' and dose_number = 4;

update public.child_vaccine_schedule
set clinical_note = 'Child Health Week round: 100,000 IU at 6-11 months, then 200,000 IU every 6 months to 59 months.'
where vaccine_code = 'VITA';

update public.child_vaccine_schedule
set vaccine_name = case when age_in_days < 730 then 'Albendazole 200 mg' else 'Albendazole 400 mg' end,
    clinical_note = 'Child Health Week round: every 6 months from 12 to 59 months; 200 mg under 24 months, 400 mg from 24 months.'
where vaccine_code = 'DEWORM';

-- Reminders follow the mother-facing rules: an overdue reminder only after the
-- 14-day grace period, and never for a dose whose window has passed.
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
      -- A dose whose window has passed (OPV 0 after 14 days) is not chased.
      and (s.max_age_in_days is null or c.date_of_birth + s.max_age_in_days >= p_today)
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
        -- Mothers see "Due" for 14 days after the due date, then "Overdue".
        when v.due_on < p_today - 14 and v.due_on >= p_today - 74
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
