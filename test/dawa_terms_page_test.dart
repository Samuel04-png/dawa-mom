import 'package:dawa_mom/features/terms/dawa_terms.dart';
import 'package:dawa_mom/features/terms/dawa_terms_page.dart';
import 'package:dawa_mom/localization/dawa_localized_material.dart' as dawa;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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

  testWidgets('terms controls follow Shona while legal text stays English',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('sn', 'ZW'),
        supportedLocales: dawa.DawaLanguages.locales,
        localizationsDelegates: const [
          dawa.DawaMaterialLocalizationsDelegate(),
          dawa.DawaCupertinoLocalizationsDelegate(),
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) =>
            DawaTermsPage.agreement(onAgree: (_) async {}),
        home: const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mitemo nemamiriro'), findsOneWidget);
    expect(
      find.text('Matemu emutemo ari pasi apa ari muChirungu.'),
      findsOneWidget,
    );
    expect(find.text(DawaTerms.introduction), findsOneWidget);
    expect(find.text('Bvumirana uye uenderere mberi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
