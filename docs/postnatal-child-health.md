# Postnatal baby mode (Phase 1)

DawaMom follows a mother after birth: the vaccination card and growth chart of
each child under five, recorded by clinicians in DawaClinician and read-only
here. The mother enters birth details only.

Plan and decisions: `../../PHASE1_POSTNATAL_PLAN.md` (workspace root).

## Life stage

`mothers.pregnancy_status` gains `postpartum` (`PregnancyProfileStatus.postnatal`).
`record_child_birth` sets it. **Baby mode** = `postpartum` and at least one child
under 60 months.

| Situation | Home | Track |
| --- | --- | --- |
| Postpartum, child under 5 | Baby card (age, next or overdue vaccines) | Baby segment selected |
| New pregnancy recorded | Pregnancy leads | Baby segment stays available |
| Switched back to period tracker | Her own stage | Baby segment stays available |
| All children 5 or older | Her own stage | Records readable under Baby |

The vaccine card shows **Schedule complete** after the last active dose; growth
tracking continues to 60 months.

## Data (migration `202611300001_add_postnatal_child_health.sql`)

| Table | Written by | Mother can |
| --- | --- | --- |
| `children` | `record_child_birth`, `update_child_birth_details`, `archive_own_child` (mother); receiver (clinic-created) | read own; edit own birth details through RPCs |
| `child_vaccine_schedule` | service role / admin | read active rows only |
| `child_immunizations` | receiver only | read own, non-voided |
| `child_growth_measurements` | receiver only | read own, non-voided |

Verification: `supabase/CHILD_HEALTH_RLS_VERIFY.sql` (owner reads only her own
child; no inserts, updates or deletes of clinical rows; voided rows hidden;
inactive schedule rows hidden; idempotent receiver; reminders).

**Clinical verification required before release:** the seeded Zambia EPI
schedule must be checked against current MoH guidance; R21 (6/7/8/18 months),
IPV 2 (9 months) and OPV 4 (no age) are seeded inactive as open questions; MUAC
thresholds (shown to clinicians only) need Zambia IMAM confirmation.

## Growth

WHO Child Growth Standards LMS tables are bundled in `assets/who_growth/`
(source, version and checksums in `SOURCE.md`). Z-scores are computed in
`lib/features/child_health/domain/who_growth.dart`, shared with DawaClinician
and tested against WHO's own SD values. The mother sees calm wording only:
*Growing well*, *Below the expected range* (z < −2), *Well below the expected
range* (z < −3). MUAC is shown as a value without a zone.

## Sync

| Direction | Events | Endpoint |
| --- | --- | --- |
| DawaMom → Clinician | `child.upsert`, `child.archived` (outbox aggregate `child`) | `DAWA_CLINICIAN_CHILD_URL` → Clinician `sync-dawa-mom-child` |
| Clinician → DawaMom | `child.upsert`, `child_immunization.upsert/.voided`, `child_growth.upsert/.voided` | `receive-dawa-clinician-child-health` (this project) |

Child payload sent to the clinician:

```json
{
  "source": "dawa_mom", "source_child_id": "uuid", "source_mother_id": "uuid",
  "name": "…", "sex": "female", "date_of_birth": "2026-11-30",
  "birth_weight_kg": 3.1, "birth_length_cm": 49.5, "place_of_birth": null,
  "source_updated_at": "…", "source_deleted_at": null
}
```

The receiver authenticates exactly like `receive-dawa-clinician-appointment-status`
(`x-dawa-sync-secret` = `DAWA_MOM_SYNC_SECRET`), validates the payload
(`sanitize.ts`, tested with `deno test`), and calls the service-role RPC
`apply_dawa_clinician_child_health_event`. That RPC is idempotent through
`processed_integration_events` and `dawa_clinician_record_id`, ignores stale
versions, and answers `CHILD_NOT_FOUND` (retryable) if the child has not arrived
yet. Clinic records never echo back to DawaClinician.

### Environment variables

| Variable | Where | Notes |
| --- | --- | --- |
| `DAWA_CLINICIAN_CHILD_URL` | `process-dawa-platform-outbox` | Optional. While unset only child events wait. |
| `DAWA_MOM_SYNC_SECRET` | `receive-dawa-clinician-child-health` | Existing secret, reused. |
| `DAWA_CLINICIAN_SYNC_SECRET` | `process-dawa-platform-outbox` | Existing secret, reused. |

## Reminders (`202611300002`, `202611300003`)

`create_child_vaccine_reminders()` runs daily at 06:00 UTC (08:00 Lusaka) via
pg_cron and writes owner-scoped in-app notifications (category
`child_health`): one 3 days before each vaccine visit and one when the visit is
overdue. It respects the new **Child health** switch in notification
preferences (`child_health_notifications`, default on) and is idempotent.

## Translations

New strings use the existing localisation mechanism but are English until a
native speaker reviews them: `docs/postnatal-translation-review.md`.

## Phase 2 (migration `202611300004_add_child_supplements_and_visit_links.sql`)

### Vitamin A and deworming

`child_vaccine_schedule.category` is now `vaccine`, `vitamin_a` or `deworming`.
The seeded rounds are vitamin A at 6 months (100,000 IU) and then every 6 months
to 54 months (200,000 IU), and deworming every 6 months from 12 to 54 months.
**Verify both against current Zambia Child Health Week guidance before
release.** Clinicians record them through the same RPC and sync events as
vaccines, so no new event types exist.

The Baby tab lists them under "Vitamin A and deworming", showing past rounds
and the next one. A round that was skipped becomes "Not recorded" (`missed`)
once the next round is due, rather than staying overdue. "Schedule complete"
counts vaccines only. Reminders cover both, with product-neutral wording.

### Booking the next clinic visit

The baby summary card offers **Book a clinic visit**. It opens the existing
booking sheet with `appointment_type = 'child_immunization'` and a reason that
lists the doses due. After booking, `link_child_appointment` stores the link in
the owner-only `child_appointment_links` table. Appointments themselves are
unchanged, because patients may only cancel them. The card then shows "Clinic
visit booked", or "Visit not recorded … Book again" once the date passes without
the visit being completed. The appointment reaches DawaClinician through the
existing appointment sync.
