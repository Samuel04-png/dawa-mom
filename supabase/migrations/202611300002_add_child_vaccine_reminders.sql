-- Child vaccine reminders through the existing owner-scoped in-app
-- notifications (202607270003). External push/SMS stays behind the existing
-- server adapters; this migration adds no provider or credential.
--
-- A mother receives one reminder a few days before each vaccine visit and one
-- when that visit's doses become overdue. Reminders respect the new
-- `child_health_notifications` preference (default on) and are idempotent per
-- child, visit and template through the existing unique key.
--
-- Rollback: unschedule `dawa-mom-child-vaccine-reminders` (202611300003);
-- existing notification rows are harmless and remain readable.

begin;

alter table public.dawa_mom_user_preferences
  add column if not exists child_health_notifications boolean not null default true;

comment on column public.dawa_mom_user_preferences.child_health_notifications is
  'User consent for in-app reminders about her children''s vaccine visits.';

alter table public.notifications
  drop constraint if exists notifications_category_check;
alter table public.notifications
  add constraint notifications_category_check check (
    category in (
      'appointments', 'cycle', 'pregnancy', 'learning', 'rewards',
      'check_ins', 'account', 'child_health'
    )
  );

-- Service-role maintenance job. `p_today` is injectable for verification.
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
    select
      v.*,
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
      when 'child_vaccine_due' then 'Vaccines coming up'
      else 'Vaccines to catch up'
    end,
    left(case c.template
      when 'child_vaccine_due' then
        c.child_name || '’s vaccines are due on ' || to_char(c.due_on, 'FMDD Mon YYYY')
          || ': ' || c.doses || '. Take the baby’s card to the clinic.'
      else
        c.child_name || '’s vaccines from ' || to_char(c.due_on, 'FMDD Mon YYYY')
          || ' are not recorded yet: ' || c.doses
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

comment on function public.create_child_vaccine_reminders(date, integer) is
  'Service-role daily job: in-app reminders before and after a child''s vaccine visit. Idempotent.';

commit;
