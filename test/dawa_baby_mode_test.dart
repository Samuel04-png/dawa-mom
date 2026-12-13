import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_overview.dart';
import 'package:dawa_mom/features/home/domain/dawa_home_presentation.dart';
import 'package:dawa_mom/features/period_tracker/domain/period_cycle_summary.dart';
import 'package:dawa_mom/features/profile/data/health_profile_repository.dart';
import 'dart:convert';
import 'dart:io';

import 'package:dawa_mom/features/child_health/domain/who_growth.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_child_growth_section.dart';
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
        '2 vaccines are past their date. Visit your clinic.');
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
    expect(find.byKey(const ValueKey('baby-share-card'), skipOffstage: false), findsOneWidget);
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

  testWidgets('growth below −2 SD gets a calm message for the mother',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 1000);
    addTearDown(tester.view.reset);
    final reference = WhoGrowthReference.fromJson(
      jsonDecode(File('assets/who_growth/who_growth_lms.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final dob = DateTime(2026, 5, 1);
    final on = DateTime(2026, 11, 1);
    final ageDays = on.difference(dob).inDays.toDouble();
    final child = ChildProfile(
      id: 'c', name: 'Amara', sex: ChildSex.female, dateOfBirth: dob);
    final low = reference.lms(GrowthIndicator.weightForAge, ChildSex.female, ageDays)!
        .valueAt(-2.4);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: DawaChildGrowthSection(
            child: child,
            today: DateTime(2026, 11, 30),
            reference: reference,
            measurements: [
              GrowthMeasurement(id: 'g', childId: 'c', measuredOn: on,
                  weightKg: double.parse(low.toStringAsFixed(2)), muacCm: 11.2),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('a little small for'), findsOneWidget);
    expect(find.byKey(const ValueKey('baby-growth-chart-weightForAge')),
        findsOneWidget);
    // MUAC is a plain value for the mother, never a colour zone.
    expect(find.textContaining('MUAC 11.2 cm'), findsOneWidget);
    expect(find.textContaining('red'), findsNothing);
    // No head circumference yet: no Head chart to choose.
    expect(find.text('Head'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a measured head adds a Head chart at 320px', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 1000);
    addTearDown(tester.view.reset);
    final reference = WhoGrowthReference.fromJson(
      jsonDecode(File('assets/who_growth/who_growth_lms.json').readAsStringSync())
          as Map<String, dynamic>,
    );
    final dob = DateTime(2026, 5, 1);
    final child = ChildProfile(
      id: 'c', name: 'Amara', sex: ChildSex.female, dateOfBirth: dob);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: DawaChildGrowthSection(
            child: child,
            today: DateTime(2026, 11, 30),
            reference: reference,
            measurements: [
              GrowthMeasurement(id: 'g1', childId: 'c', measuredOn: DateTime(2026, 7, 1),
                  weightKg: 5.6, lengthHeightCm: 59, headCircumferenceCm: 39.0),
              GrowthMeasurement(id: 'g2', childId: 'c', measuredOn: DateTime(2026, 10, 1),
                  weightKg: 7.1, lengthHeightCm: 65.5, headCircumferenceCm: 41.6),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('head 41.6 cm'), findsOneWidget);
    await tester.tap(find.text('Head'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-growth-chart-headCircumferenceForAge')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
