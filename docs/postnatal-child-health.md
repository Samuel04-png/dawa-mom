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

## Clinical defaults applied 2026-12-01 (pending Dr Kalisto's review)

Applied by migration `202612010001_apply_clinical_schedule_defaults.sql` (both projects) and in code. Dr Kalisto had not yet replied, so Samuel asked for researched defaults.

| Item | Default | Source |
| --- | --- | --- |
| Malaria vaccine | **Active**: 4 doses at 6, 7, 8 and 18 months, labelled "Malaria vaccine". Sources name different products (R21/Matrix-M vs RTS,S). Zambia launched it on 27 Oct 2025 in 83 of 88 target districts, with the remaining 5 in 2026, so there is no district targeting. | [WHO AFRO](https://www.afro.who.int/countries/zambia/news/zambia-launches-malaria-vaccine-protect-over-half-million-children), [Gavi](https://www.gavi.org/vaccineswork/zambia-rolls-out-malaria-vaccine-and-not-moment-too-soon) |
| IPV 2, OPV 4 | **Inactive**. No Zambian source confirms them. | none |
| Overdue | Mothers see "Due" until 14 days after the due date, then "Overdue". Clinicians see overdue from the day after. Mother reminders follow the 14-day rule. | Product decision |
| OPV 0 | Birth dose, given only in the first 14 days. After day 14 the mother sees "Birth dose window passed. Ask your clinic." It is not counted as overdue. | [WHO Table 1, Jan 2025](https://cdn.who.int/media/docs/default-source/immunization/immunization_schedules/table_1_january_2025_web_english.pdf) |
| BCG | Catch-up allowed up to 12 months, then "window passed". | WHO Table 1, Jan 2025 |
| MUAC | Red < 11.5 cm, yellow 11.5 to < 12.5 cm, green ≥ 12.5 cm. Clinicians see the zones; mothers see the number only. | WHO/UNICEF joint statement (2009); Zambia IMAM |
| Vitamin A | 100,000 IU at 6–11 months, then 200,000 IU every 6 months from 12 to 59 months. | Zambia Child Health Week rounds |
| Deworming | Every 6 months from 12 to 59 months: albendazole 200 mg under 24 months, 400 mg from 24 months. | Zambia Child Health Week rounds |

`child_vaccine_schedule.max_age_in_days` holds each dose's window (OPV 0 = 14 days, BCG = 365 days). All of these remain data or constants, so Dr Kalisto's answers can still change them.

## Child Health ID and QR lookup (migration `202612010002_add_child_health_id.sql`, both projects)

Every child has a `child_health_id` such as `DWC-7KQM-X3PA`. It is random and opaque: it encodes no name, date or phone number. The alphabet leaves out 0/O and 1/I/L so the ID can be read out.

- The ID is generated where the child is created and travels in `child.upsert`, so both apps show the same ID. Receivers keep an existing ID.
- **DawaMom:** the Baby tab shows the ID and a QR code encoding `dawa-child:<ID>`. Tap it for a larger code to show at the clinic.
- **DawaClinician:** go to Patients → **Find child** (`/childLookup`), then scan the QR code (camera, `mobile_scanner`) or type the ID.
  - The lookup calls `find_child_by_health_id`, which is gated by `can_access_child_health()`, the same access rule as the child record.
  - Other QR codes are ignored.
  - iOS needs `NSCameraUsageDescription`, which is now in `Info.plist`.

## Schedule changes from DawaClinician admins

DawaClinician admins can switch schedule doses on or off and change due ages.
Each change arrives as a `child_schedule.upsert` event at
`receive-dawa-clinician-child-health`, which validates it
(`sanitizeChildScheduleEvent`) and calls `apply_dawa_clinician_schedule_event`
(migration `202612060200`). The function is service-role only, idempotent per
event id, and ignores a change older than the last one applied
(`child_vaccine_schedule.clinician_updated_at`). The payload carries no child
or personal data, and no admin name or reason.

Because the Baby tab, catch-up list and `create_child_vaccine_reminders` all
read `child_vaccine_schedule`, nothing in the app changes. Verified in
`supabase/CHILD_HEALTH_RLS_VERIFY.sql` and the receiver's `sanitize_test.ts`.

## Printable child health card (PDF)

Branch `feature/child-health-card-pdf`. No database change.

- `lib/features/child_health/presentation/child_health_card_pdf.dart` builds an
  A4 card. The file is identical in both apps. It shows:
  - name, sex, date of birth, and the Child Health ID with its QR code
  - birth details
  - the next visit, or "Catch up now" with the overdue date if a dose is late
  - every vaccine dose, with the date given, where it was given and the batch
  - vitamin A and deworming
  - the 12 most recent measurements
  It uses black text and one brand tint, so it prints and photocopies well.
  There are no z-scores or flags on the card, and no HIV or other sensitive
  programme data must ever be added to it.
- DawaClinician: **Print card** on the child health record opens the system
  print/save/share dialog (`printing`).
- DawaMom: **Share health card** in the Baby tab actions opens the share
  sheet with the PDF, so the mother can send or print it.
- New packages: `pdf` and `printing` (DavBfr). These add `barcode`, `bidi`,
  `qr`, `path_parsing` and `pdf_widget_wrapper` to the lockfile. No existing
  package changed version.
- The PDF text is English only for now. Translating the printed card is a
  follow-up for when the translation review is done.
- Sample (synthetic): DawaClinician `docs/qa/child-health-card/sample.pdf`
  and `sample-page1.png`. To regenerate it, run
  `DAWA_WRITE_CARD_SAMPLE=1 flutter test test/child_health_card_pdf_test.dart`.

## Extra growth charts (migration `202612060001_add_head_circumference.sql`, both projects)

Branch `feature/growth-charts-extra`.

- **WHO tables.** `assets/who_growth/who_growth_lms.json` now also holds head
  circumference-for-age (`hcfa`) and BMI-for-age (`bfa`), 0 to 1856 days, from
  WHO's z-score expanded tables (downloaded 2026-12-06; checksums in the JSON).
  `test/fixtures/who_growth_reference_vectors.json` gained WHO's published SD
  values for both, and the unit tests reproduce them. The JSON and the test are
  identical in both apps.
- **Z-scores.** HCZ uses the plain LMS formula (not weight-based). BAZ uses
  WHO's restricted application beyond ±3 SD, like the other weight-based
  indicators. BMI is weight / (length or height in m)² after the ±0.7 cm
  lying/standing adjustment, so it matches WHO's length-based (under 24 months)
  and height-based (from 24 months) tables.
- **Flags (clinician only).** Overweight above +2 SD and obese above +3 SD
  (weight-for-length/height, or BMI-for-age when that is out of table range);
  head circumference outside ±2 SD (severe outside ±3 SD). The mother's calm
  status still uses weight-for-age, length-for-age and weight-for-length only.
  **Clinical review:** confirm the overweight and head-size wording and the
  follow-up notes with Dr Kalisto.
- **Charts.** Clinician: Weight, Length, Weight for length (weight-for-length
  under 24 months, weight-for-height from 24 months, charted by length or height
  in cm), Head and BMI, as chips that wrap on small phones. Latest measurement
  shows BAZ and HCZ. DawaMom: a Head chart appears only once the clinic has
  measured head circumference; the history lists it as "head 41.6 cm".
- **Data.** `child_growth_measurements.head_circumference_cm` (20 to 60 cm,
  optional) in both projects. Clinician `record_child_growth_measurement` gains
  a trailing `p_head_circumference_cm` (the old 7-argument signature is
  replaced); growth sync events carry the value; the DawaMom receiver and its
  Edge Function sanitizer accept it. Additive: existing rows keep null.
- **Deploy order.** Apply both `202612010002` (QR) and `202612060001`
  migrations, and redeploy `receive-dawa-clinician-child-health`, **before**
  shipping either app build from this branch: the apps now select
  `head_circumference_cm`.
- **Screenshots.** Clinician `docs/qa/growth-charts/` (before and after);
  DawaMom `docs/growth-charts-captures/`.
