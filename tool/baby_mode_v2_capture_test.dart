// Review captures for the v2 Baby tab (synthetic data only), at 360 px.
//   flutter test --update-goldens tool/baby_mode_v2_capture_test.dart
// Output: docs/qa/baby-mode-v2/*.png
import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/child_vaccine_card_test.dart' show given, seededSchedule;

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

void main() {
  setUpAll(() async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final poppins = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'));
    await poppins.load();
  });

  Future<void> capture(WidgetTester tester, String name,
      ChildHealthSnapshot snapshot, double height) async {
    tester.view.physicalSize = Size(360 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: DawaTheme.light(),
      home: Scaffold(
        backgroundColor: DawaColors.canvas,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: DawaBabyOverview(snapshot: snapshot, today: _today()),
        ),
      ),
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('../docs/qa/baby-mode-v2/$name.png'));
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('late, offline copy', (tester) async {
    final dob = DateTime(_today().year - 1, _today().month, _today().day);
    await capture(
      tester,
      'mom-baby-late-offline-360',
      ChildHealthSnapshot(
        children: [
          ChildProfile(
              id: 'child-1',
              name: 'Child 1',
              sex: ChildSex.female,
              dateOfBirth: dob,
              birthWeightKg: 3.1)
        ],
        schedule: seededSchedule(),
        immunizations: const [],
        measurements: const [],
        cachedAt: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      2400,
    );
  });

  testWidgets('on track', (tester) async {
    final dob = _today().subtract(const Duration(days: 85));
    DateTime on(int day) => dob.add(Duration(days: day));
    await capture(
      tester,
      'mom-baby-on-track-360',
      ChildHealthSnapshot(
        children: [
          ChildProfile(
              id: 'child-1',
              name: 'Amara',
              sex: ChildSex.female,
              dateOfBirth: dob,
              birthWeightKg: 3.2)
        ],
        schedule: seededSchedule(),
        immunizations: [
          given('BCG', 1, on(0)),
          given('OPV', 0, on(0)),
          for (final c in ['OPV', 'PENTA', 'PCV', 'ROTA']) given(c, 1, on(43)),
          for (final c in ['OPV', 'PENTA', 'PCV', 'ROTA']) given(c, 2, on(72)),
        ],
        measurements: const [],
      ),
      2400,
    );
  });
}
