import 'package:flutter/material.dart';

import '/design_system/dawa_components.dart';

/// Baby-care guides for baby mode.
///
/// ORIGINAL COPY, PENDING CLINICAL REVIEW: written for DawaMom from the
/// WHO/UNICEF Integrated Management of Childhood Illness (IMCI) key family
/// practices and related WHO guidance (sources in
/// docs/baby-care-learning.md). Translations are pending native-speaker review.
/// Keep wording calm, plain and short; never give medicine doses here.
@immutable
class DawaBabyCareGuide {
  const DawaBabyCareGuide({
    required this.id,
    required this.title,
    required this.summary,
    required this.icon,
    required this.artwork,
    required this.minutes,
    required this.introduction,
    required this.sections,
    required this.goToClinic,
    this.fromAgeMonths = 0,
  });

  final String id;
  final String title;
  final String summary;
  final IconData icon;
  final String artwork;
  final int minutes;
  final String introduction;
  final List<DawaBabyCareSection> sections;

  /// Signs that mean the family should go to a clinic now.
  final List<String> goToClinic;

  /// Age from which the guide is most relevant, used to order the list.
  final int fromAgeMonths;

  String get route => '/learn/baby-care/$id';
}

@immutable
class DawaBabyCareSection {
  const DawaBabyCareSection(this.heading, this.points, {this.warning = false});

  final String heading;
  final List<String> points;

  /// The points are warning signs, not advice to follow.
  final bool warning;
}

abstract final class DawaBabyCareGuides {
  static const all = <DawaBabyCareGuide>[
    DawaBabyCareGuide(
      id: 'danger-signs',
      title: 'Danger signs: when to go to the clinic',
      summary: 'The signs that mean your baby needs a health worker today.',
      icon: Icons.local_hospital_outlined,
      artwork: DawaArtwork.clinicianNurse,
      minutes: 3,
      introduction:
          'Most days a baby who feeds, sleeps and wakes is doing well. Some signs mean a baby is very ill and must be seen the same day. Learn them now so you can act quickly.',
      sections: [
        DawaBabyCareSection(warning: true, 'In a newborn (first 2 months)', [
          'Not feeding well, or too weak to suck.',
          'Fits (convulsions).',
          'Fast breathing, or the chest pulls in with each breath.',
          'Feels hot with fever, or feels cold to touch.',
          'Moves only when touched, or does not move at all.',
          'Yellow palms or soles.',
          'Redness, pus or a bad smell around the cord.',
        ]),
        DawaBabyCareSection(warning: true, 'In an older baby or young child', [
          'Cannot drink or breastfeed.',
          'Vomits everything they eat or drink.',
          'Has had fits (convulsions).',
          'Is very sleepy and hard to wake.',
          'Breathes fast or with difficulty.',
          'Has blood in the stool.',
        ]),
        DawaBabyCareSection('While you go', [
          'Keep breastfeeding or giving fluids if your baby can drink.',
          'Keep your baby warm, skin to skin if small.',
          'Take the baby’s health card and any medicines you were given.',
        ]),
      ],
      goToClinic: [
        'Any one of these signs is enough. Do not wait to see if it passes.',
      ],
    ),
    DawaBabyCareGuide(
      id: 'breastfeeding',
      title: 'Breastfeeding in the first 6 months',
      summary: 'Breast milk alone gives your baby all the food and water they need.',
      icon: Icons.favorite_outline_rounded,
      artwork: DawaArtwork.motherBabyLine,
      minutes: 4,
      introduction:
          'For the first 6 months, breast milk is the only food and drink your baby needs, even in hot weather. It protects against diarrhoea and chest infections.',
      sections: [
        DawaBabyCareSection('Getting started', [
          'Put your baby to the breast within the first hour after birth.',
          'The first yellow milk (colostrum) is precious. Give it all to your baby.',
          'Give no water, tea, gripe water or other foods before 6 months.',
        ]),
        DawaBabyCareSection('Feeding well', [
          'Feed whenever your baby wants, day and night, at least 8 times in 24 hours.',
          'Let your baby finish one breast before offering the other.',
          'Good attachment: the mouth is wide open, the lower lip turned out, and more of the dark skin is seen above the mouth than below.',
          'A baby who has enough milk passes urine 6 or more times a day.',
        ]),
        DawaBabyCareSection('Caring for yourself', [
          'Eat an extra meal each day and drink when you feel thirsty.',
          'Rest when the baby sleeps, and ask family to help with other work.',
          'Painful or cracked nipples usually mean the attachment needs help. A health worker can show you.',
        ]),
      ],
      goToClinic: [
        'Your baby is not feeding well or is too weak to suck.',
        'Your baby passes very little urine or seems dry.',
        'You have a hot, painful, red area on your breast with fever.',
      ],
    ),
    DawaBabyCareGuide(
      id: 'first-foods',
      title: 'First foods from 6 months',
      summary: 'Keep breastfeeding and add soft, thick, varied foods.',
      icon: Icons.restaurant_outlined,
      artwork: DawaArtwork.motherLearning,
      minutes: 4,
      fromAgeMonths: 6,
      introduction:
          'From 6 months your baby needs more than breast milk. Keep breastfeeding until 2 years or longer, and add other foods little by little.',
      sections: [
        DawaBabyCareSection('What to give', [
          'Start with thick porridge, thick enough to stay on the spoon.',
          'Add foods with energy and goodness: pounded groundnuts, mashed beans, eggs, kapenta or other fish, and meat when you can.',
          'Add mashed vegetables and fruit: pumpkin, pumpkin leaves, sweet potato, mango, banana.',
          'Each day, try to give foods from several of these groups.',
        ]),
        DawaBabyCareSection('How often', [
          '6 to 8 months: 2 to 3 small meals a day, plus breastfeeding.',
          '9 to 23 months: 3 to 4 meals a day, plus 1 or 2 snacks such as fruit.',
          'Give a little more food as your child grows.',
        ]),
        DawaBabyCareSection('Feeding with care', [
          'Wash your hands and your child’s hands before eating.',
          'Use a clean cup and bowl. Avoid feeding bottles, which are hard to keep clean.',
          'Feed slowly and patiently, and encourage your child to eat. Do not force.',
          'Keep feeding during and after illness, and give extra food afterwards.',
        ]),
      ],
      goToClinic: [
        'Your child refuses food for more than a day, or cannot drink.',
        'Your health worker says your child is below the expected growth range.',
      ],
    ),
    DawaBabyCareGuide(
      id: 'diarrhoea-ors-zinc',
      title: 'Diarrhoea: ORS and zinc',
      summary: 'Replace lost water with ORS, keep feeding, and give zinc as advised.',
      icon: Icons.water_drop_outlined,
      artwork: DawaArtwork.motherListening,
      minutes: 3,
      introduction:
          'Diarrhoea is three or more watery stools in a day. The danger is losing too much water. ORS and zinc, given early, help a child recover safely.',
      sections: [
        DawaBabyCareSection('Start at home straight away', [
          'Give ORS (oral rehydration salts) mixed exactly as the packet says, with clean water.',
          'Give small sips from a cup after each loose stool. If your child vomits, wait 10 minutes, then give more slowly.',
          'Keep breastfeeding, and keep giving food to older children.',
          'Get zinc from the clinic or pharmacy and give it every day for as many days as the health worker says, even after the diarrhoea stops.',
        ]),
        DawaBabyCareSection('Prevent the next time', [
          'Wash hands with soap after the toilet, after changing nappies and before preparing food.',
          'Use safe water: boiled, or treated with chlorine.',
          'Use a latrine and keep it clean.',
        ]),
      ],
      goToClinic: [
        'Blood in the stool.',
        'Your child cannot drink, drinks poorly, or vomits everything.',
        'Your child is very sleepy or hard to wake.',
        'Sunken eyes, or the skin goes back slowly when pinched.',
        'The diarrhoea lasts more than 14 days.',
      ],
    ),
    DawaBabyCareGuide(
      id: 'mosquito-nets',
      title: 'Sleeping under a treated net',
      summary: 'A treated net every night is the best protection from malaria.',
      icon: Icons.bedtime_outlined,
      artwork: DawaArtwork.banaReassure,
      minutes: 2,
      introduction:
          'Malaria is spread by mosquitoes that bite at night. Young children and pregnant women are at highest risk. A net treated with insecticide protects while you sleep.',
      sections: [
        DawaBabyCareSection('Using the net', [
          'Your baby sleeps under the net every night, all year, not only in the rainy season.',
          'Tuck the edges under the mattress or mat so mosquitoes cannot get in.',
          'Hang the net before dark, and keep it down until morning.',
        ]),
        DawaBabyCareSection('Caring for the net', [
          'Repair holes quickly with a needle and thread.',
          'Wash it gently with mild soap, no more than a few times a year, and dry it in the shade.',
          'Ask your clinic about getting a new net when yours is old or torn.',
        ]),
      ],
      goToClinic: [
        'Your child has a fever. Every fever in a young child should be tested for malaria the same day.',
      ],
    ),
    DawaBabyCareGuide(
      id: 'why-vaccines',
      title: 'Why vaccines matter',
      summary: 'Each visit protects your child from a serious illness.',
      icon: Icons.vaccines_outlined,
      artwork: DawaArtwork.clinicianMidwife,
      minutes: 3,
      introduction:
          'Vaccines teach your child’s body to fight illnesses such as measles, polio, pneumonia, severe diarrhoea and malaria before they meet them. They are free at government clinics.',
      sections: [
        DawaBabyCareSection('Making each visit count', [
          'Take the baby’s health card to every visit, and keep it safe at home.',
          'Your baby needs several visits in the first 18 months. The Baby tab shows the next one.',
          'If a visit is missed, go as soon as you can. It is not too late, and the clinic will help your child catch up.',
        ]),
        DawaBabyCareSection('After a vaccine', [
          'A little soreness, crying or a mild fever for a day is common and passes.',
          'Keep breastfeeding and comfort your baby.',
          'Ask the nurse what was given and when to come back.',
        ]),
      ],
      goToClinic: [
        'High fever, fits, or your baby is very sleepy or will not feed after a vaccine.',
        'Swelling at the injection site that keeps growing after 2 days.',
      ],
    ),
  ];

  static DawaBabyCareGuide? byId(String id) {
    for (final guide in all) {
      if (guide.id == id) return guide;
    }
    return null;
  }

  /// Guides in the order most useful for a child of this age.
  static List<DawaBabyCareGuide> forAgeMonths(int? months) {
    final list = [...all];
    if (months == null || months >= 6) return list;
    list.sort((a, b) => a.fromAgeMonths.compareTo(b.fromAgeMonths));
    return list;
  }
}
