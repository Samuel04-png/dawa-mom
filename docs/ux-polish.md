# DawaMom: Phase 2 UX polish

Branch `feature/ux-polish-mom` (local commits only, not pushed or deployed).
UI and UX changes only. No change to vaccine schedules, z-score or MUAC thresholds,
sync, RLS or data models. No packages added.

## What changed

### Baby mode (P1)
- **Morning-sun palette** (`lib/features/child_health/presentation/baby_theme.dart`):
  sun, apricot, leaf, sky, ink. Every colour has a dark value (`BabyPalette.dark`).
  Card radius 26, hero 30, soft shadows, and a woven backdrop that reuses `DawaWovenPatternPainter`.
- **Child switcher**: large avatars with name and age. The selected child is scaled up with a ring.
  "Added by clinic" shows for children the clinic registered. "+ Add" is always last.
- **Hero**: "MWILA / 1 week old", birth details, a warm line, and the next step ("Vaccines due now")
  with Book a clinic visit. A blinking baby face with a rising sun plays three calm loops and then rests.
  It stays still under reduced motion.
- **Vaccine card** (`dawa_baby_vaccine_card.dart`):
  - progress ring
  - **Due now** (apricot), with "Book a visit for these". If several visits are late, the others fold
    into one card.
  - **Coming up**, showing the next visit and "Show n later visits"
  - **Done**, as stamps with a gold star for completed age groups
  - ticks draw themselves
  - a success or milestone haptic plays only for visits newly finished since the last view
- **Growth**: the chart draws in. Tapping a dot shows a plain-words bubble. Status copy:
  - "Chanda is growing well"
  - "…is a little small for her age. Show this to the nurse…"
  - "…needs a growth check soon"

  When a child is back in the healthy range, a sprout grows, a "Back in the healthy range" chip
  shows and a milestone haptic plays, once per child per measurement. No jargon. The footnote
  explains the green band.
- **Milestones**: a star twinkles on tick. "Ask your health worker" in red became
  "Worth asking the nurse" in apricot.
- **Record birth**: the button becomes a drawn check, the sheet slides down, then
  "Welcome, Mwila! 🎉" plays full screen with confetti (once per child, stored on the phone) and fades
  into baby mode with the new child selected.

### One next step (P0)
- `child_next_steps.dart` lists every child under five, most urgent first. Home, Care and
  Notifications all use it.
- Home leads with the child who needs a visit and adds "1 more child needs a visit".
- Care → Upcoming and Notifications show a **For your baby / For your children** card. "No visits yet"
  and "You're all caught up" no longer contradict a due vaccine.
- Profile shows **Baby mode · 2 children** instead of "Pregnancy: Not recorded".

### Transitions, nav and readability (P2/P3, added 12 Dec)
- Page transitions: fade-forward on Android and web, the native slide on iOS (`dawa_design_tokens.dart`).
- Bottom nav: a soft pill glides to the selected tab (280 ms, ease-out). Under reduced motion it jumps.
- Sunlight contrast (light theme only; dark values already passed):

  | Colour | Before | After |
  |---|---|---|
  | apricot text | 3.3:1 | 5.5:1 |
  | leaf text | 4.3:1 | 5.4:1 |
  | muted text on canvas | 4.6:1 | 5.4:1 |

- Text size: `test/dawa_text_scale_test.dart` renders baby mode at 1.3x text on 320 px and 360 px phones and
  switches child, with no overflow.

### Health book (added 12 Dec)
- **Health book** chip in baby mode opens `DawaBabyHealthBookPage` with a soft rising fade. It is the same record
  the clinic keeps, in friendly words:
  - a cover with name, age, a "vaccines due now" chip and the **Child Health ID QR**
  - "When Mwila was born"
  - vaccines with drawn checks, given date and where
  - vitamin A and deworming
  - weight and height
- **Open by card ID**: the mother types the ID printed under the QR on her card. Only her **own** children on the
  phone can match, and nothing is looked up on the server. Any other ID explains that the clinic links cards to
  her phone number.
- **Scan my card** (added 12 Dec, `mobile_scanner` approved by Samuel). The chip opens a full-screen camera
  with a frame (`dawa_card_scanner_page.dart`). It reads the `dawa-child:` QR, or a printed ID, and ignores
  other QR codes. The ID then goes through the same own-children matching as typing, so nothing is looked up
  on the server.
  - "Type the ID instead" is always on screen.
  - If the camera is denied or missing, the scanner shows a "Type the ID" button instead.
  - On web it goes straight to typing.
  - Permissions: iOS `NSCameraUsageDescription`; Android `CAMERA`, with the camera marked as not required.

### Feel (P2)
- `DawaFeedback` (`lib/features/feedback/dawa_feedback.dart`) is one entry point for haptics and sound.
  **Sound is on by default (Samuel, 12 Dec), and the App preferences › Sound effects switch turns it off. Haptics are on.** It is throttled (haptics 120 ms, sound 600 ms).
  Sound uses only bundled assets.
- Selection haptics on the bottom nav, cycle calendar days, the Track mode switch and check-in chips.
- The Rudo launcher has a 44 px touch target.

## Before / after
Captured with the same Playwright scripts against the local stack (synthetic accounts):
`Dawa_work/phase2_before/mom-*.png` and `Dawa_work/phase2_after/mom-*.png`.
Side by side (old left, new right) in `Dawa_work/phase2_compare/`:
- `mom-track-baby.png`, `mom-baby-chanda.png`, `mom-vaccines.png`
- `mom-home.png`, `mom-care.png`, `mom-notifs.png`, `mom-profile.png`, `mom-learn.png`

## Assets
| Asset | Used for | Source | Licence |
|---|---|---|---|
| assets/lotties/Confetti.json | Baby welcome celebration | Already in repo (origin not recorded) | Approved for use by Samuel, 2026-12-12 |
| assets/lotties/Success.json | Existing feedback animation | Already in repo | Approved for use by Samuel, 2026-12-12 |
| assets/lotties/Book.json | Existing | Already in repo | Approved for use by Samuel, 2026-12-12 |
| assets/lotties/Trophy.json | Existing | Already in repo | Approved for use by Samuel, 2026-12-12 |
| assets/audios/sounds/notification_03.mp3 | Success sound (only if user turns sound on) | Already in repo | Approved for use by Samuel, 2026-12-12 |
| assets/audios/sounds/notification_05.mp3 | Milestone sound (opt-in) | Already in repo | Approved for use by Samuel, 2026-12-12 |
| assets/audios/sounds/error_notification.mp3 | Error sound (opt-in) | Already in repo | Approved for use by Samuel, 2026-12-12 |
| Baby face, sun, sprout, stars, checks | All animations | Drawn in code (CustomPainter) | Ours |

## Tests
- `flutter test`: 367 pass, 2 fail. The 2 failures are in `test/demo_capture_proof_test.dart`. They fail because their golden images
  (`demo_assets/raw/...png`) are missing from the repo. They
  fail the same way on the base commit, so these changes did not cause them, but they still fail.
- New tests:
  - `test/dawa_feedback_test.dart`: default off, mapping, throttling
  - `test/dawa_baby_vaccine_card_test.dart`: Due now / Upcoming / Done grouping, card actions
- Updated test: `test/dawa_baby_mode_test.dart` now checks the new growth wording.

## Needs human review
- Haptics, sound and the celebration on a real Android and iOS phone (checked on web only).
- Whether "Worth asking the nurse" fits the clinical team's tone.
- Tablet layouts of baby mode (checked at 390 px and 320 px only).
- No pregnant test account exists locally, so the pregnancy → record birth → celebration path was
  covered by widget code and tests, not by a recorded screenshot.
