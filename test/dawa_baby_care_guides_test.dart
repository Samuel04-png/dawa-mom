import 'package:dawa_mom/features/learning/domain/dawa_baby_care_guides.dart';
import 'package:dawa_mom/features/learning/presentation/dawa_baby_care_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('six guides with unique ids, sections and clinic advice', () {
    final guides = DawaBabyCareGuides.all;
    expect(guides.map((g) => g.id).toSet(), {
      'danger-signs', 'breastfeeding', 'first-foods', 'diarrhoea-ors-zinc', 'mosquito-nets', 'why-vaccines',
    });
    for (final g in guides) {
      expect(g.sections, isNotEmpty, reason: g.id);
      expect(g.goToClinic, isNotEmpty, reason: g.id);
      expect(g.route, '/learn/baby-care/${g.id}');
    }
    expect(DawaBabyCareGuides.byId('nope'), isNull);
  });

  test('copy never gives medicine doses (left to the health worker)', () {
    final text = DawaBabyCareGuides.all
        .expand((g) => [g.introduction, ...g.goToClinic, ...g.sections.expand((s) => s.points)])
        .join(' ');
    expect(RegExp(r'\b\d+\s?mg\b', caseSensitive: false).hasMatch(text), isFalse);
  });

  testWidgets('a guide renders on a 320px phone with large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: Size(320, 900), textScaler: TextScaler.linear(1.4)),
        child: DawaBabyCareGuidePage(guideId: 'danger-signs'),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-care-clinic-panel')), findsOneWidget);
    expect(find.byIcon(Icons.error_outline_rounded), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
