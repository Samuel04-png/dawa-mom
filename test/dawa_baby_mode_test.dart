import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_overview.dart';
import 'package:dawa_mom/features/home/domain/dawa_home_presentation.dart';
import 'package:dawa_mom/features/period_tracker/domain/period_cycle_summary.dart';
import 'package:dawa_mom/features/profile/data/health_profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'child_vaccine_card_test.dart' show given, seededSchedule;

HealthProfileSnapshot _profile(String status) => HealthProfileSnapshot(
      profile: const {'email': 'synthetic@example.invalid'},
      mother: {'pregnancy_status': status},
      pregnancy: status == 'pregnant'
          ? {
              'estimated_due_date':
                  DateTime.now().add(const Duration(days: 60)).toIso8601String()
            }
          : null,
      periodSettings: null,
    );

const _baby = DawaHomeBabySummary(
  name: 'Amara',
  ageLabel: '6 weeks',
  overdueCount: 0,
  scheduleComplete: false,
  nextDoseLabels: ['OPV 1', 'Penta 1'],
  daysUntilNextDose: 3,
);

void main() {
  final emptyCycle = PeriodCycleSummary.derive(
    now: DateTime(2026, 11, 30),
    settings: null,
    history: const [],
  );

  test('postpartum status is the postnatal life stage', () {
    final profile = _profile('postpartum');
    expect(profile.pregnancyProfileStatus, PregnancyProfileStatus.postnatal);
    expect(profile.isPostnatal, isTrue);
    expect(profile.pregnancyComplete, isTrue);
  });

  test('baby mode leads Home where pregnancy content was', () {
    final presentation = DawaHomePresentationMapper.map(
      profile: _profile('postpartum'),
      cycle: emptyCycle,
      profileAvailable: true,
      baby: _baby,
    );
    expect(presentation.kind, DawaHomeFeaturedKind.baby);
    expect(presentation.action, DawaHomeAction.baby);
    expect(presentation.title, 'Amara, 6 weeks');
    expect(presentation.message, 'Next vaccines in 3 days: OPV 1, Penta 1.');
  });

  test('a new pregnancy leads Home and the baby stays on Track', () {
    final presentation = DawaHomePresentationMapper.map(
      profile: _profile('pregnant'),
      cycle: emptyCycle,
      profileAvailable: true,
      baby: _baby,
    );
    expect(presentation.kind, DawaHomeFeaturedKind.pregnancy);
  });

  test('switching back to the period tracker returns Home to her stage', () {
    final presentation = DawaHomePresentationMapper.map(
      profile: _profile('not_pregnant'),
      cycle: emptyCycle,
      profileAvailable: true,
      baby: _baby,
    );
    expect(presentation.kind, isNot(DawaHomeFeaturedKind.baby));
  });

  test('overdue vaccines are explained calmly on Home', () {
    final presentation = DawaHomePresentationMapper.map(
      profile: _profile('postpartum'),
      cycle: emptyCycle,
      profileAvailable: true,
      baby: const DawaHomeBabySummary(
        name: 'Amara',
        ageLabel: '8 weeks',
        overdueCount: 2,
        scheduleComplete: false,
      ),
    );
    expect(presentation.message,
        '2 vaccines are past their date. Visit your clinic when you can.');
  });

  testWidgets('a mother with two children can switch between them at 320px',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    addTearDown(tester.view.reset);
    final today = DateTime(2026, 11, 30);
    final older = ChildProfile(
      id: 'older',
      name: 'Chipo',
      sex: ChildSex.female,
      dateOfBirth: DateTime(2025, 1, 10),
    );
    final newborn = ChildProfile(
      id: 'newborn',
      name: 'Mwila',
      sex: ChildSex.male,
      dateOfBirth: today,
      birthWeightKg: 3.1,
    );
    final snapshot = ChildHealthSnapshot(
      children: [older, newborn],
      schedule: seededSchedule(),
      immunizations: [given('BCG', 1, DateTime(2025, 1, 10), child: 'older')],
      measurements: const [],
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: DawaBabyOverview(snapshot: snapshot, today: today),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('baby-child-switcher')), findsOneWidget);
    // The youngest child is shown first, with BCG and OPV 0 due at birth.
    expect(find.text('MWILA'), findsOneWidget);
    expect(find.text('Vaccines due today'), findsOneWidget);
    expect(find.text('Due today'), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('baby-child-older')));
    await tester.pumpAndSettle();
    expect(find.text('CHIPO'), findsOneWidget);
    expect(find.byKey(const ValueKey('baby-overdue-notice')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no children shows the birth prompt', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: DawaBabyOverview(snapshot: ChildHealthSnapshot.empty()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-empty-state')), findsOneWidget);
    expect(find.text('Has your baby arrived?'), findsOneWidget);
  });
}
