import 'package:dawa_mom/features/terms/dawa_terms.dart';
import 'package:dawa_mom/features/terms/dawa_terms_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('terms page displays the source terms and version',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: DawaTermsPage.view()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Terms and conditions'), findsOneWidget);
    expect(find.text(DawaTerms.introduction), findsOneWidget);
    expect(find.text(DawaTerms.sections.first.heading), findsOneWidget);
    expect(find.text('Agree and continue'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
