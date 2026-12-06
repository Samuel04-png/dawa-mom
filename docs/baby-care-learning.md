# Baby-care learning (feature/baby-care-learning)

Six short guides for baby mode. They're listed under "Caring for your baby" on the Track → Baby tab and in Learn, and each one opens at `/learn/baby-care/<id>`. The content is in `lib/features/learning/domain/dawa_baby_care_guides.dart`.

| Guide | id |
| --- | --- |
| Danger signs: when to go to the clinic | `danger-signs` |
| Breastfeeding in the first 6 months | `breastfeeding` |
| First foods from 6 months | `first-foods` |
| Diarrhoea: ORS and zinc | `diarrhoea-ors-zinc` |
| Sleeping under a treated net | `mosquito-nets` |
| Why vaccines matter | `why-vaccines` |

## Clinical review required

The copy is original, written for DawaMom in plain language. It's based on the sources below, but it is not a quotation of them, and a clinician must review it before release.

The guides deliberately give no medicine doses: zinc and ORS amounts are left to the health worker. A test enforces this.

## Sources

- WHO/UNICEF, *Integrated Management of Childhood Illness (IMCI)*, Chart Booklet, 2014: general danger signs, young-infant signs, and diarrhoea with dehydration signs.
- WHO/UNICEF, *Key family practices* within the community IMCI component (C-IMCI): breastfeeding, complementary feeding, ORS and zinc, nets, vaccination, and care-seeking.
- WHO, *Infant and young child feeding* fact sheet: exclusive breastfeeding to 6 months, then complementary feeding with continued breastfeeding to 2 years or beyond, and meal frequency by age.
- WHO/UNICEF, *Joint statement on the clinical management of acute diarrhoea* (2004): low-osmolarity ORS and a 10–14 day zinc course.
- WHO, *Guidelines for malaria*: sleeping every night under an insecticide-treated net, and testing every fever in a young child.

## Design notes

- The pages use Dawa's existing character artwork, tokens and components (`DawaAppHeader`, `DawaActionRow`, `DawaCard`).
- There are no new illustrations, so no images were invented.
- Warning signs use a red alert marker; advice uses a green check.
- The red "Go to the clinic today" panel links to Care.
- The layout is tested at 320 px width with 140% text.
- Review captures are in `docs/baby-care-captures/`, next to the existing postpartum visual guide.

## Translations

The new strings are listed in `docs/postnatal-translation-review.md`. They're shown in English until a native speaker reviews them.
