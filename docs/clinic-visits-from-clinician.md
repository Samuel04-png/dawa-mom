# Clinic visits booked by the clinician

When a clinician books, moves, cancels or completes a visit for a DawaMom
mother, DawaMom shows it on Home as **Next clinic visit**, or **Baby's
clinic visit** for a child clinic visit, with the date, time and clinic.
The mother can only read it; she can't change or cancel it.

**Status: built and tested locally, NOT deployed (needs Samuel's OK).**

## Flow
- **DawaClinician** (`202612120004_sync_clinic_visits_to_dawa_mom.sql`):
  triggers on `encounter` (scheduled, not walk-in) and on clinician-created
  `appointments` queue `clinic_visit.upsert` in `integration_outbox`. This
  only happens for mothers whose `source_project` is `dawa_mom`.
- **Worker** (`process-dawa-mom-status-outbox`): sends the event to
  `DAWA_MOM_STATUS_CALLBACK_URL`, the existing appointment receiver.
- **DawaMom** (`receive-dawa-clinician-appointment-status`): the new
  `clinic_visit.upsert` branch keeps only the visit fields and calls
  `apply_dawa_clinician_clinic_visit`. That function:
  - is idempotent per event
  - ignores older updates that arrive late
  - returns `MOTHER_NOT_FOUND` (retryable) while the mother hasn't synced yet
- **Table** `clinic_visits`: RLS lets a mother read only her own rows. Anon
  has no access, and only the service role writes.

The payload carries the visit id, DawaMom mother id, date, time, clinic name,
kind and status. It never carries clinical notes.

## Deploy order (when approved)
1. DawaMom: migration `202612120001_clinic_visits_from_clinician.sql`, then
   the `receive-dawa-clinician-appointment-status` function.
2. DawaClinician: migration `202612120004_sync_clinic_visits_to_dawa_mom.sql`,
   then the `process-dawa-mom-status-outbox` function.
3. Ship the DawaMom app (Home card).

## Tests
- `supabase/tests/clinic_visits_from_clinician.sql` (rolled back): checks
  idempotency, out-of-order updates, owner-only reads and that anon is blocked.
- `supabase/functions/receive-dawa-clinician-appointment-status/index_test.ts`
- `test/dawa_clinic_visit_test.dart`
