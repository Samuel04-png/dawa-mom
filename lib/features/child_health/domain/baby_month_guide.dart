import 'package:flutter/foundation.dart';

/// What to expect at the baby's current age: what many babies do, feeding,
/// care and the signs to act on. Short sentences for reading aloud.
///
/// Content follows WHO and UNICEF infant and young child feeding guidance and
/// IMCI danger signs. It is general guidance, not a diagnosis.
@immutable
class BabyMonthStage {
  const BabyMonthStage({
    required this.id,
    required this.title,
    required this.fromDays,
    required this.toDays,
    required this.canDo,
    required this.feeding,
    required this.care,
    required this.watchFor,
  });

  final String id;

  /// e.g. "Month 2" or "6 to 9 months".
  final String title;
  final int fromDays;

  /// Exclusive upper bound.
  final int toDays;
  final List<String> canDo;
  final String feeding;
  final String care;
  final String watchFor;
}

abstract final class BabyMonthGuide {
  static const _month = 30.4375;
  static int _d(num months) => (months * _month).round();

  static final stages = <BabyMonthStage>[
    BabyMonthStage(
      id: 'm0',
      title: 'First month',
      fromDays: 0,
      toDays: _d(1),
      canDo: const [
        'Looks at your face when close',
        'Turns to your voice',
        'Moves arms and legs',
      ],
      feeding:
          'Breast milk only, day and night, 8 or more times. No water, no other drinks.',
      care:
          'Keep baby warm, skin to skin. Keep the cord clean and dry. Sleep under a treated net.',
      watchFor:
          'Go to the clinic now if baby does not feed, has fits, breathes fast, is very hot or cold, or has yellow palms or soles.',
    ),
    BabyMonthStage(
      id: 'm1',
      title: 'Month 2',
      fromDays: _d(1),
      toDays: _d(2),
      canDo: const [
        'Smiles back at you',
        'Lifts head a little when on the tummy',
        'Makes soft sounds',
      ],
      feeding: 'Breast milk only, as often as baby wants.',
      care:
          'Give baby a little tummy time each day while awake. Talk and sing to baby.',
      watchFor:
          'Go to the clinic if baby feeds poorly, has a fever, fast breathing or diarrhoea.',
    ),
    BabyMonthStage(
      id: 'm2',
      title: 'Months 3 and 4',
      fromDays: _d(2),
      toDays: _d(4),
      canDo: const [
        'Holds head up steady',
        'Laughs and reaches for things',
        'Brings hands to the mouth',
      ],
      feeding:
          'Breast milk only. Baby does not need water or porridge yet, even in hot weather.',
      care:
          'Give toys that are safe to put in the mouth. Keep small things out of reach.',
      watchFor:
          'Talk to your health worker if baby does not hold the head up or does not smile at you.',
    ),
    BabyMonthStage(
      id: 'm4',
      title: 'Months 5 and 6',
      fromDays: _d(4),
      toDays: _d(6),
      canDo: const [
        'Rolls over',
        'Sits with support',
        'Takes toys from your hand',
      ],
      feeding:
          'Breast milk only until 6 months. At 6 months, start soft, thick foods and keep breastfeeding.',
      care:
          'Never leave baby alone on a bed or table: rolling babies fall.',
      watchFor:
          'Diarrhoea: give ORS and zinc and keep feeding. Go to the clinic if baby cannot drink.',
    ),
    BabyMonthStage(
      id: 'm6',
      title: '6 to 9 months',
      fromDays: _d(6),
      toDays: _d(9),
      canDo: const [
        'Sits without support',
        'Passes toys from hand to hand',
        'Says “ba-ba” or “ma-ma”',
      ],
      feeding:
          'Keep breastfeeding. Give thick porridge and mashed foods 2 or 3 times a day, with beans, egg, fish or meat, and fruit or vegetables.',
      care:
          'Wash your hands and baby’s hands before eating. Vitamin A starts at 6 months.',
      watchFor:
          'Talk to your health worker if baby cannot sit with support or does not turn to sounds.',
    ),
    BabyMonthStage(
      id: 'm9',
      title: '9 to 12 months',
      fromDays: _d(9),
      toDays: _d(12),
      canDo: const [
        'Crawls or moves around',
        'Pulls up to stand',
        'Picks up small things with finger and thumb',
      ],
      feeding:
          'Keep breastfeeding. Give 3 or 4 meals a day of family food cut small, and 1 or 2 snacks.',
      care:
          'Keep fire, hot water, medicines and paraffin out of reach. Measles vaccine is due at 9 months.',
      watchFor:
          'Go to the clinic if baby has a fever, cough with fast breathing, or does not eat.',
    ),
    BabyMonthStage(
      id: 'm12',
      title: '12 to 18 months',
      fromDays: _d(12),
      toDays: _d(18),
      canDo: const [
        'Walks holding on, then alone',
        'Says a few words',
        'Points to show you things',
      ],
      feeding:
          'Keep breastfeeding. Give 3 or 4 meals a day and 1 or 2 snacks. Give baby their own plate.',
      care:
          'Play and talk together every day. Read or tell stories, naming the things you see.',
      watchFor:
          'Talk to your health worker if your child is not walking by 18 months.',
    ),
    BabyMonthStage(
      id: 'm18',
      title: '18 months to 2 years',
      fromDays: _d(18),
      toDays: _d(24),
      canDo: const [
        'Walks well and starts to run',
        'Uses many words',
        'Copies what you do',
      ],
      feeding:
          'Breastfeeding can continue to 2 years and beyond. Family food at every meal.',
      care:
          'Teach washing hands with soap. Deworming every 6 months from age 1.',
      watchFor:
          'Talk to your health worker if your child does not use any words.',
    ),
    BabyMonthStage(
      id: 'y2',
      title: '2 to 3 years',
      fromDays: _d(24),
      toDays: _d(36),
      canDo: const [
        'Runs and climbs',
        'Puts 2 or 3 words together',
        'Plays next to other children',
      ],
      feeding: 'Family food, 3 meals and 2 snacks a day. Avoid sweets and sugary drinks.',
      care: 'Vitamin A and deworming every 6 months until age 5.',
      watchFor:
          'Go to the clinic if your child has fever, fast breathing, blood in the stool or is very sleepy.',
    ),
    BabyMonthStage(
      id: 'y3',
      title: '3 to 5 years',
      fromDays: _d(36),
      toDays: _d(60) + 1,
      canDo: const [
        'Speaks in sentences',
        'Hops and kicks a ball',
        'Draws lines and circles',
      ],
      feeding: 'Family food, 3 meals and 2 snacks a day.',
      care: 'Keep up growth checks, Vitamin A and deworming until age 5.',
      watchFor:
          'Talk to your health worker if your child stops doing things they could do before.',
    ),
  ];

  /// The stage for a child of [ageDays], or null outside 0–5 years.
  static BabyMonthStage? forAge(int ageDays) {
    for (final stage in stages) {
      if (ageDays >= stage.fromDays && ageDays < stage.toDays) return stage;
    }
    return null;
  }
}
