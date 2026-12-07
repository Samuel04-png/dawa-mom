// Review captures for baby-care learning (synthetic data only).
//   flutter test --update-goldens tool/baby_care_capture_test.dart
// Output: docs/baby-care-captures/*.png, beside an existing visual topic guide.
import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/learning/presentation/dawa_baby_care_pages.dart';
import 'package:dawa_mom/features/learning/presentation/dawa_visual_topic_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('Poppins')
          ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf')))
        .load();
  });

  Future<void> capture(WidgetTester tester, String name, Widget page, {double height = 1900}) async {
    tester.view.physicalSize = Size(360 * 2, height * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: DawaTheme.light(), home: page));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../docs/baby-care-captures/$name.png'));
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('existing: postpartum visual guide', (tester) async {
    await capture(tester, '01_existing_postpartum_guide',
        const DawaVisualTopicGuidePage(topicId: 'postpartum-recovery'));
  });
  testWidgets('new: danger signs guide', (tester) async {
    await capture(tester, '02_new_danger_signs', const DawaBabyCareGuidePage(guideId: 'danger-signs'), height: 2200);
  });
  testWidgets('new: diarrhoea guide', (tester) async {
    await capture(tester, '03_new_diarrhoea', const DawaBabyCareGuidePage(guideId: 'diarrhoea-ors-zinc'));
  });
}
