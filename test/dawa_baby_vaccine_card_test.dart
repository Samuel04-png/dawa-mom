import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/domain/child_vaccine_card.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_vaccine_card.dart';
import 'package:dawa_mom/features/feedback/dawa_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'child_vaccine_card_test.dart' show given, seededSchedule;

ChildProfile _child(DateTime dob) => ChildProfile(
      id: 'child-1',
      name: 'Mwila',
      sex: ChildSex.male,
      dateOfBirth: dob,
    );

ChildVaccineCard _card(DateTime dob, DateTime today, List<ImmunizationRecord> records) =>
    ChildVaccineCard.build(
      child: _child(dob),
      schedule: seededSchedule(),
      records: records,
      today: today,
      overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DawaFeedback.debugSink = (_, __) {};
  });
  tearDown(() => DawaFeedback.debugSink = null);

  test('a newborn: birth doses are due now, everything else is upcoming', () {
    final dob = DateTime(2026, 10, 1);
    final s = VaccineSections.of(_card(dob, dob, const []));
    expect(s.dueNow.map((g) => g.ageInDays), [0]);
    expect(s.done, isEmpty);
    expect(s.upcoming.first.ageInDays, greaterThan(0));
    expect(s.given, 0);
    expect(s.complete, isFalse);
  });

  test('given birth doses move to Done, and grouping covers every visit once', () {
    final dob = DateTime(2026, 10, 1);
    final card = _card(dob, dob.add(const Duration(days: 10)), [
      given('BCG', 1, dob),
      given('OPV', 0, dob),
    ]);
    final s = VaccineSections.of(card);
    expect(s.done.map((g) => g.ageInDays), [0]);
    expect(s.dueNow, isEmpty);
    expect(s.given, 2);
    final all = [...s.dueNow, ...s.upcoming, ...s.done].map((g) => g.ageInDays).toList();
    expect(all.toSet().length, all.length);
    expect(all.toSet(), card.groups.map((g) => g.ageInDays).toSet());
  });

  testWidgets('the card shows the progress ring, sections and a book button', (tester) async {
    final dob = DateTime(2026, 10, 1);
    var booked = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: BabyVaccineCard(
            card: _card(dob, dob, const []),
            childId: 'child-1',
            childName: 'Mwila',
            onBook: () => booked = true,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-vaccine-card')), findsOneWidget);
    expect(find.text('Due now'), findsWidgets);
    expect(find.text('Coming up'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('baby-vaccine-book')));
    expect(booked, isTrue);
    expect(tester.takeException(), isNull);
  });
}
