// Review captures for the extra growth charts (synthetic data only).
//   flutter test --update-goldens tool/growth_charts_capture_test.dart
// Output: docs/growth-charts-captures/*.png. "before" has no head
// circumference (Weight and Length only); "after" adds the Head chart.
import 'dart:convert';
import 'dart:io';

import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/domain/who_growth.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_child_growth_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late WhoGrowthReference reference;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final poppins = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
    await poppins.load();
    reference = WhoGrowthReference.fromJson(
      jsonDecode(File('assets/who_growth/who_growth_lms.json').readAsStringSync())
          as Map<String, dynamic>,
    );
  });

  final dob = DateTime(2026, 3, 2);
  final child = ChildProfile(id: 'c', name: 'Mwila', sex: ChildSex.female, dateOfBirth: dob);
  List<GrowthMeasurement> measurements({required bool head}) => [
        for (final (days, weight, length, hc) in const [
          (0, 3.1, 49.0, 34.0),
          (43, 4.6, 55.0, 37.2),
          (103, 5.9, 60.5, 39.6),
          (200, 7.2, 66.0, 41.9),
        ])
          GrowthMeasurement(
            id: 'm$days',
            childId: 'c',
            measuredOn: dob.add(Duration(days: days)),
            weightKg: weight,
            lengthHeightCm: length,
            position: MeasurementPosition.lying,
            headCircumferenceCm: head ? hc : null,
          ),
      ];

  Future<void> capture(WidgetTester tester, String name, {required bool head}) async {
    tester.view.physicalSize = const Size(360 * 2, 1100 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DawaTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: DawaChildGrowthSection(
            child: child,
            today: DateTime(2026, 11, 30),
            reference: reference,
            measurements: measurements(head: head),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    if (head) {
      await tester.tap(find.text('Head'));
      await tester.pumpAndSettle();
    }
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../docs/growth-charts-captures/$name.png'));
  }

  testWidgets('before: weight and length only', (tester) async {
    await capture(tester, '01_before_growth', head: false);
  });
  testWidgets('after: head circumference chart', (tester) async {
    await capture(tester, '02_after_head_chart', head: true);
  });
}
