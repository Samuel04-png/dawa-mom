import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_overview.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_card_scanner_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'child_vaccine_card_test.dart' show given, seededSchedule;

void main() {
  final today = DateTime(2026, 11, 30);
  ChildHealthSnapshot snapshot() => ChildHealthSnapshot(
        children: [
          ChildProfile(
            id: 'mwila',
            name: 'Mwila',
            sex: ChildSex.male,
            dateOfBirth: DateTime(2026, 9, 1),
            birthWeightKg: 3.1,
            childHealthId: 'DWC-7KQM-X3PA',
          ),
          ChildProfile(
            id: 'chipo',
            name: 'Chipo',
            sex: ChildSex.female,
            dateOfBirth: DateTime(2025, 1, 10),
          ),
        ],
        schedule: seededSchedule(),
        immunizations: [given('BCG', 1, DateTime(2026, 9, 1), child: 'mwila')],
        measurements: const [],
      );

  Future<void> pump(WidgetTester tester, {CardScanResult? scan = const CardScanTypeInstead()}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: DawaBabyOverview(
            snapshot: snapshot(),
            today: today,
            initialChildId: 'chipo',
            scanCard: (_) async => scan,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('the mother opens her child\'s health book', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('baby-open-book')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-health-book')), findsOneWidget);
    expect(find.text('Chipo'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a printed card ID opens only her own child\'s book', (tester) async {
    await pump(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('baby-find-card')));
    await tester.tap(find.byKey(const ValueKey('baby-find-card')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('baby-card-id-input')), 'dwc 7kqm x3pa');
    await tester.tap(find.byKey(const ValueKey('baby-card-id-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-health-book')), findsOneWidget);
    expect(find.byKey(const ValueKey('book-qr')), findsOneWidget);
    expect(find.text('Mwila'), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('baby-find-card')));
    await tester.tap(find.byKey(const ValueKey('baby-find-card')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('baby-card-id-input')), 'DWC-AAAA-BBBB');
    await tester.tap(find.byKey(const ValueKey('baby-card-id-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-card-not-linked')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scanning her card QR opens her own child\'s book', (tester) async {
    await pump(tester, scan: const CardScanFound('DWC-7KQM-X3PA'));
    await tester.ensureVisible(find.byKey(const ValueKey('baby-find-card')));
    await tester.tap(find.byKey(const ValueKey('baby-find-card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-health-book')), findsOneWidget);
    expect(find.text('Mwila'), findsWidgets);
  });

  testWidgets('a scanned card that is not hers explains how to link it', (tester) async {
    await pump(tester, scan: const CardScanFound('DWC-AAAA-BBBB'));
    await tester.ensureVisible(find.byKey(const ValueKey('baby-find-card')));
    await tester.tap(find.byKey(const ValueKey('baby-find-card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-card-not-linked')), findsOneWidget);
    expect(find.byKey(const ValueKey('baby-health-book')), findsNothing);
  });
}
