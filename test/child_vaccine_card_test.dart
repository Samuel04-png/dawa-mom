import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_age.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/domain/child_vaccine_card.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Phase 1 seed (active rows only). Inactive rows never reach the app.
List<VaccineScheduleEntry> seededSchedule() {
  var order = 0;
  VaccineScheduleEntry dose(String code, int n, String label, int age) =>
      VaccineScheduleEntry(
        vaccineCode: code,
        vaccineName: code,
        doseNumber: n,
        doseLabel: label,
        ageInDays: age,
        displayOrder: order += 10,
      );
  return [
    dose('BCG', 1, 'BCG', 0),
    dose('OPV', 0, 'OPV 0', 0),
    dose('OPV', 1, 'OPV 1', 42),
    dose('PENTA', 1, 'Penta 1', 42),
    dose('PCV', 1, 'PCV 1', 42),
    dose('ROTA', 1, 'Rota 1', 42),
    dose('OPV', 2, 'OPV 2', 70),
    dose('PENTA', 2, 'Penta 2', 70),
    dose('PCV', 2, 'PCV 2', 70),
    dose('ROTA', 2, 'Rota 2', 70),
    dose('OPV', 3, 'OPV 3', 98),
    dose('PENTA', 3, 'Penta 3', 98),
    dose('PCV', 3, 'PCV 3', 98),
    dose('ROTA', 3, 'Rota 3', 98),
    dose('IPV', 1, 'IPV 1', 98),
    dose('MR', 1, 'MR 1', 274),
    dose('MR', 2, 'MR 2', 548),
  ];
}

ChildProfile baby(DateTime dob, {String id = 'child-1'}) => ChildProfile(
      id: id,
      name: 'Synthetic Baby',
      sex: ChildSex.female,
      dateOfBirth: dob,
      birthWeightKg: 3.1,
    );

ImmunizationRecord given(String code, int dose, DateTime date,
        {String child = 'child-1', DateTime? voidedAt}) =>
    ImmunizationRecord(
      id: '$code-$dose-$date',
      childId: child,
      vaccineCode: code,
      doseNumber: dose,
      dateGiven: date,
      facilityName: 'Synthetic Health Post',
      voidedAt: voidedAt,
    );

void main() {
  final dob = DateTime(2026, 10, 1);

  test('a newborn has BCG and OPV 0 due on the day of birth', () {
    final card = ChildVaccineCard.build(
      child: baby(dob),
      schedule: seededSchedule(),
      records: const [],
      today: dob,
    );
    expect(card.dueToday.map((d) => d.entry.doseLabel), ['BCG', 'OPV 0']);
    expect(card.overdue, isEmpty);
    expect(card.nextVisit.map((d) => d.entry.doseLabel), ['BCG', 'OPV 0']);
    expect(card.isComplete, isFalse);
  });

  test('a past-due dose is overdue the day after its due date', () {
    final card = ChildVaccineCard.build(
      child: baby(dob),
      schedule: seededSchedule(),
      records: [given('BCG', 1, dob), given('OPV', 0, dob)],
      today: dob.add(const Duration(days: 43)),
    );
    expect(card.overdue.map((d) => d.entry.doseLabel),
        ['OPV 1', 'Penta 1', 'PCV 1', 'Rota 1']);
    expect(card.next!.entry.doseLabel, 'OPV 1');
    expect(card.givenCount, 2);
  });

  test('recorded doses are given; voided doses do not count', () {
    final card = ChildVaccineCard.build(
      child: baby(dob),
      schedule: seededSchedule(),
      records: [
        given('BCG', 1, dob.add(const Duration(days: 2))),
        given('OPV', 0, dob, voidedAt: DateTime(2026, 10, 3)),
        given('BCG', 1, dob, child: 'another-child'),
      ],
      today: dob.add(const Duration(days: 3)),
    );
    final bcg = card.doses.firstWhere((d) => d.entry.vaccineCode == 'BCG');
    final opv0 = card.doses
        .firstWhere((d) => d.entry.vaccineCode == 'OPV' && d.entry.doseNumber == 0);
    expect(bcg.status, VaccineDoseStatus.given);
    expect(bcg.record!.facilityName, 'Synthetic Health Post');
    // Voided, so not given; birth doses stay "due" for 14 days, not late.
    expect(opv0.status, VaccineDoseStatus.dueToday);
  });

  test('birth doses become overdue only after the 14-day birth window', () {
    VaccineDoseStatus bcgAt(int day) => ChildVaccineCard.build(
          child: baby(dob),
          schedule: seededSchedule(),
          records: const [],
          today: dob.add(Duration(days: day)),
          overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays,
        ).doses.firstWhere((d) => d.entry.vaccineCode == 'BCG').status;
    expect(bcgAt(3), VaccineDoseStatus.dueToday);
    expect(bcgAt(14), VaccineDoseStatus.dueToday);
    expect(bcgAt(15), VaccineDoseStatus.overdue);
  });

  test('future doses are upcoming and grouped by visit age', () {
    final card = ChildVaccineCard.build(
      child: baby(dob),
      schedule: seededSchedule(),
      records: const [],
      today: dob,
    );
    expect(card.groups.map((g) => vaccineVisitLabel(g.ageInDays)),
        ['At birth', '6 weeks', '10 weeks', '14 weeks', '9 months', '18 months']);
    final sixWeeks = card.groups[1];
    expect(sixWeeks.doses.every((d) => d.status == VaccineDoseStatus.upcoming),
        isTrue);
    expect(sixWeeks.doses.first.dueDate, DateTime(2026, 11, 12));
  });

  test('schedule is complete after the last active dose', () {
    final schedule = seededSchedule();
    final card = ChildVaccineCard.build(
      child: baby(dob),
      schedule: schedule,
      records: [
        for (final entry in schedule)
          given(entry.vaccineCode, entry.doseNumber,
              dob.add(Duration(days: entry.ageInDays))),
      ],
      today: dob.add(const Duration(days: 600)),
    );
    expect(card.isComplete, isTrue);
    expect(card.next, isNull);
  });

  test('an inactive row never becomes a due dose', () {
    final entry = VaccineScheduleEntry.fromMap({
      'vaccine_code': 'MALARIA',
      'dose_number': 1,
      'age_in_days': 183,
      'active': false,
    });
    final noAge = VaccineScheduleEntry.fromMap({
      'vaccine_code': 'OPV',
      'dose_number': 4,
      'age_in_days': null,
      'active': true,
    });
    expect(entry, isNull);
    expect(noAge, isNull);
  });

  group('age labels', () {
    final birth = DateTime(2026, 1, 15);
    test('days, weeks, months, then years and months', () {
      expect(ChildAge.label(birth, birth), '0 days');
      expect(ChildAge.label(birth, DateTime(2026, 1, 20)), '5 days');
      expect(ChildAge.label(birth, DateTime(2026, 2, 26)), '6 weeks');
      expect(ChildAge.label(birth, DateTime(2026, 4, 15)), '3 months');
      expect(ChildAge.label(birth, DateTime(2027, 9, 1)), '19 months');
      expect(ChildAge.label(birth, DateTime(2028, 1, 15)), '2 years');
      expect(ChildAge.label(birth, DateTime(2028, 4, 20)), '2 years 3 months');
    });

    test('baby mode stays active until the fifth birthday', () {
      final child = baby(birth);
      expect(child.isActiveOn(DateTime(2031, 1, 14)), isTrue);
      expect(child.isActiveOn(DateTime(2031, 1, 15)), isFalse);
    });
  });

  group('birth details validation', () {
    final now = DateTime(2026, 11, 30, 10);
    ChildBirthDetails details({
      String name = 'Synthetic Baby',
      ChildSex? sex = ChildSex.male,
      DateTime? dob,
      double? weight = 3.2,
      double? length,
    }) =>
        ChildBirthDetails(
          name: name,
          sex: sex,
          dateOfBirth: dob ?? DateTime(2026, 11, 30),
          birthWeightKg: weight,
          birthLengthCm: length,
        );

    test('accepts a typical birth record', () {
      expect(details().validate(now), isNull);
      expect(details(length: 49.5).validate(now), isNull);
    });

    test('rejects missing and implausible values', () {
      expect(details(name: ' ').validate(now), isNotNull);
      expect(details(sex: null).validate(now), isNotNull);
      expect(details(dob: DateTime(2026, 12, 1)).validate(now), isNotNull);
      expect(details(dob: DateTime(2021, 11, 30)).validate(now), isNotNull);
      expect(details(weight: 0.2).validate(now), isNotNull);
      expect(details(weight: 8).validate(now), isNotNull);
      expect(details(length: 70).validate(now), isNotNull);
    });
  });

  group('vitamin A and deworming', () {
    List<VaccineScheduleEntry> supplements() => [
          for (final (n, age) in const [(1, 183), (2, 365), (3, 548)])
            VaccineScheduleEntry(
              vaccineCode: 'VITA', vaccineName: 'Vitamin A', doseNumber: n,
              doseLabel: 'Vitamin A $n', ageInDays: age, displayOrder: 300 + n,
              category: ChildScheduleCategory.vitaminA),
          for (final (n, age) in const [(1, 365), (2, 548)])
            VaccineScheduleEntry(
              vaccineCode: 'DEWORM', vaccineName: 'Albendazole', doseNumber: n,
              doseLabel: 'Deworming $n', ageInDays: age, displayOrder: 400 + n,
              category: ChildScheduleCategory.deworming),
        ];
    const both = {ChildScheduleCategory.vitaminA, ChildScheduleCategory.deworming};

    test('supplements stay out of the vaccine card', () {
      final card = ChildVaccineCard.build(
        child: baby(dob), schedule: [...seededSchedule(), ...supplements()],
        records: const [], today: dob);
      expect(card.doses.any((d) => d.entry.isSupplement), isFalse);
    });

    test('a skipped round is missed once the next round is due', () {
      final card = ChildVaccineCard.build(
        child: baby(dob), schedule: supplements(), records: const [],
        today: dob.add(const Duration(days: 370)), categories: both);
      final byLabel = {for (final d in card.doses) d.entry.doseLabel: d.status};
      expect(byLabel['Vitamin A 1'], VaccineDoseStatus.missed);
      expect(byLabel['Vitamin A 2'], VaccineDoseStatus.overdue);
      expect(byLabel['Deworming 1'], VaccineDoseStatus.overdue);
      expect(card.next!.entry.doseLabel, 'Vitamin A 2');
      expect(card.nextVisit.map((d) => d.entry.doseLabel),
          ['Vitamin A 2', 'Deworming 1']);
    });

    test('given rounds and missed history count as complete', () {
      final card = ChildVaccineCard.build(
        child: baby(dob), schedule: supplements(),
        records: [given('VITA', 3, dob.add(const Duration(days: 550))),
                  given('DEWORM', 2, dob.add(const Duration(days: 550)))],
        today: dob.add(const Duration(days: 560)), categories: both);
      expect(card.isComplete, isTrue);
    });
  });

  group('clinical defaults (2026-12-01)', () {
    List<VaccineScheduleEntry> birth() => const [
          VaccineScheduleEntry(vaccineCode: 'BCG', vaccineName: 'BCG', doseNumber: 1, doseLabel: 'BCG',
              ageInDays: 0, displayOrder: 10, maxAgeInDays: 365),
          VaccineScheduleEntry(vaccineCode: 'OPV', vaccineName: 'Polio (OPV)', doseNumber: 0, doseLabel: 'OPV 0',
              ageInDays: 0, displayOrder: 20, maxAgeInDays: 14),
          VaccineScheduleEntry(vaccineCode: 'PENTA', vaccineName: 'Pentavalent', doseNumber: 1, doseLabel: 'Penta 1',
              ageInDays: 42, displayOrder: 40),
        ];

    test('mothers see Due for 14 days after the due date, clinicians see Overdue', () {
      final on = dob.add(const Duration(days: 50)); // Penta 1 due 8 days ago
      final mother = ChildVaccineCard.build(child: baby(dob), schedule: birth(),
          records: [given('BCG', 1, dob), given('OPV', 0, dob)], today: on,
          overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays);
      final clinician = ChildVaccineCard.build(child: baby(dob), schedule: birth(),
          records: [given('BCG', 1, dob), given('OPV', 0, dob)], today: on);
      expect(mother.overdue, isEmpty);
      expect(mother.next!.status, VaccineDoseStatus.dueToday);
      expect(clinician.overdue.map((d) => d.entry.doseLabel), ['Penta 1']);
      final later = ChildVaccineCard.build(child: baby(dob), schedule: birth(),
          records: [given('BCG', 1, dob), given('OPV', 0, dob)],
          today: dob.add(const Duration(days: 57)),
          overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays);
      expect(later.overdue.map((d) => d.entry.doseLabel), ['Penta 1']);
    });

    test('OPV 0 window passes after 14 days; BCG stays a catch-up to 12 months', () {
      final card = ChildVaccineCard.build(child: baby(dob), schedule: birth(), records: const [],
          today: dob.add(const Duration(days: 20)));
      final byLabel = {for (final d in card.doses) d.entry.doseLabel: d.status};
      expect(byLabel['OPV 0'], VaccineDoseStatus.windowPassed);
      expect(byLabel['BCG'], VaccineDoseStatus.overdue);
      expect(card.overdue.map((d) => d.entry.doseLabel), ['BCG']);
      final yearOld = ChildVaccineCard.build(child: baby(dob), schedule: birth(), records: const [],
          today: dob.add(const Duration(days: 400)));
      expect(yearOld.doses.first.status, VaccineDoseStatus.windowPassed);
    });
  });
}
