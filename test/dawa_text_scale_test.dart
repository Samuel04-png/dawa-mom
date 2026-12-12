import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'child_vaccine_card_test.dart' show given, seededSchedule;

/// Phase 2 readability check: baby mode must lay out without overflow when
/// the phone's text size is 1.3x, on a small 360 px phone.
void main() {
  for (final width in [320.0, 360.0]) {
    testWidgets('baby mode at 1.3x text on a ${width.toInt()} px phone',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      final today = DateTime(2026, 11, 30);
      final snapshot = ChildHealthSnapshot(
        children: [
          ChildProfile(
            id: 'older',
            name: 'Chipo Mwansa',
            sex: ChildSex.female,
            dateOfBirth: DateTime(2025, 1, 10),
          ),
          ChildProfile(
            id: 'newborn',
            name: 'Mwila',
            sex: ChildSex.male,
            dateOfBirth: today.subtract(const Duration(days: 9)),
            birthWeightKg: 3.1,
          ),
        ],
        schedule: seededSchedule(),
        immunizations: [
          given('BCG', 1, DateTime(2025, 1, 10), child: 'older'),
        ],
        measurements: const [],
      );

      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: DawaBabyOverview(snapshot: snapshot, today: today),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('baby-child-older')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
