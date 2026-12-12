import 'package:dawa_mom/features/appointments/domain/clinic_visit.dart';
import 'package:dawa_mom/features/appointments/presentation/dawa_next_clinic_visit_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads a synced clinic visit row', () {
    final visit = ClinicVisit.fromRow({
      'id': 'v1',
      'visit_date': '2027-01-05',
      'start_time': '09:30:00',
      'clinic_name': ' Synthetic Clinic ',
      'visit_kind': 'child_immunization',
    })!;
    expect(visit.date, DateTime(2027, 1, 5));
    expect(visit.startTime, '09:30');
    expect(visit.clinicName, 'Synthetic Clinic');
    expect(visit.kind, ClinicVisitKind.childImmunization);
    expect(ClinicVisit.fromRow({'id': 'v2', 'visit_date': 'soon'}), isNull);
  });

  Future<void> pump(WidgetTester tester, ClinicVisit visit, {double scale = 1}) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(360, 400), textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: DawaNextClinicVisitCard(visit: visit, today: DateTime(2027, 1, 4)),
          ),
        ),
      ),
    ));
  }

  testWidgets('shows when and where the clinic booked her', (tester) async {
    await pump(
        tester,
        ClinicVisit(
            id: 'v1', date: DateTime(2027, 1, 5), startTime: '09:30', clinicName: 'Synthetic Clinic'));
    expect(find.text('Next clinic visit'), findsOneWidget);
    expect(find.text('Tomorrow, 9:30 AM'), findsOneWidget);
    expect(find.text('at Synthetic Clinic'), findsOneWidget);
    expect(
        find.bySemanticsLabel('Next clinic visit: Tomorrow, 9:30 AM at Synthetic Clinic'), findsOneWidget);
  });

  testWidgets('baby visit without a time or clinic name, at 1.3x text', (tester) async {
    await pump(
        tester,
        ClinicVisit(id: 'v2', date: DateTime(2027, 1, 12), kind: ClinicVisitKind.childImmunization),
        scale: 1.3);
    expect(find.text('Baby’s clinic visit'), findsOneWidget);
    expect(find.text('Tue 12 Jan'), findsOneWidget);
    expect(find.text('at your clinic'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
