import 'package:dawa_mom/config/dawa_release_features.dart';
import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/confidential_followup/data/confidential_followup_repository.dart';
import 'package:dawa_mom/features/confidential_followup/domain/confidential_followup.dart';
import 'package:dawa_mom/features/confidential_followup/presentation/confidential_followup_card.dart';
import 'package:dawa_mom/features/confidential_followup/presentation/private_health_details_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _baby = ChildFollowup(
  childId: 'c1',
  name: 'Mwila',
  active: true,
  nextStepKey: 'pcr_6w',
  nextVisitOn: DateTime(2026, 12, 20),
);

class _FakeRepository extends ConfidentialFollowupRepository {
  _FakeRepository({this.available = true}) : super(buildFlag: true);

  final bool available;
  ConfidentialFollowup state = ConfidentialFollowup.none;
  final saved = <String?>[];

  @override
  Future<bool> enabled() async => available;

  @override
  Future<ConfidentialFollowup> load() async => state;

  @override
  Future<void> saveSelfStatus(String status) async {
    saved.add(status);
    state = ConfidentialFollowup(selfStatus: status);
  }

  @override
  Future<void> removeSelfStatus() async {
    saved.add(null);
    state = ConfidentialFollowup.none;
  }
}

Widget _page(Widget child) => MaterialApp(theme: DawaTheme.light(), home: child);

Widget _app(Widget child) => MaterialApp(
      theme: DawaTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  test('switched off by default', () {
    expect(DawaReleaseFeatures.confidentialFollowupEnabled, isFalse);
  });

  test('build flag off: no request is made', () async {
    // No client and no Supabase.instance: any request would throw.
    final repo = ConfidentialFollowupRepository(buildFlag: false);
    expect(await repo.enabled(), isFalse);
    expect((await repo.load()).showsFollowup, isFalse);
  });

  group('who sees anything', () {
    test('nothing for a mother who is not in follow-up', () {
      expect(ConfidentialFollowup.none.showsFollowup, isFalse);
      expect(const ConfidentialFollowup(selfStatus: 'negative').showsFollowup, isFalse);
      expect(
        ConfidentialFollowup(children: [
          ChildFollowup(childId: 'c', name: 'A', active: false),
        ]).showsFollowup,
        isFalse,
      );
    });

    test('her own answer, her clinic, or an exposed baby', () {
      expect(const ConfidentialFollowup(selfStatus: 'positive').showsFollowup, isTrue);
      expect(const ConfidentialFollowup(motherFollowup: true).showsFollowup, isTrue);
      expect(ConfidentialFollowup(children: [_baby]).showsFollowup, isTrue);
    });

    test('labels and tips never name the condition', () {
      final words = [
        ...neutralStepLabels.values,
        ...followupGuidance,
        _baby.nextVisitLabel,
      ].join(' ');
      expect(words.toLowerCase(), isNot(contains('hiv')));
      expect(words.toLowerCase(), isNot(contains('arv')));
      expect(_baby.nextVisitLabel, "Mwila's 6-week test visit");
    });
  });

  testWidgets('Care card renders nothing when not in follow-up', (tester) async {
    await tester.pumpWidget(_app(const DawaConfidentialFollowupCard(
      initial: ConfidentialFollowup(selfStatus: 'negative'),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('confidential-followup-card')), findsNothing);
  });

  testWidgets('Care card shows the neutral visit and tips, no HIV wording',
      (tester) async {
    await tester.pumpWidget(_app(DawaConfidentialFollowupCard(
      initial: ConfidentialFollowup(children: [_baby]),
      today: DateTime(2026, 12, 12),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Your follow-up care'), findsOneWidget);
    expect(find.text("Mwila's 6-week test visit"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confidential-followup-tips')));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('hiv', caseSensitive: false)), findsNothing);
  });

  testWidgets('private page: optional answer can be saved and removed',
      (tester) async {
    final repo = _FakeRepository();
    await tester.pumpWidget(_page(PrivateHealthDetailsPage(repository: repo)));
    await tester.pumpAndSettle();

    final save = find.byKey(const ValueKey('private-health-save'));
    expect(tester.widget<FilledButton>(save).onPressed, isNull,
        reason: 'nothing is chosen for her');
    expect(find.byKey(const ValueKey('private-health-remove')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('private-health-positive')));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repo.saved, ['positive']);

    await tester.ensureVisible(find.byKey(const ValueKey('private-health-remove')));
    await tester.tap(find.byKey(const ValueKey('private-health-remove')));
    await tester.pumpAndSettle();
    expect(repo.saved, ['positive', null]);
    expect(find.byKey(const ValueKey('private-health-remove')), findsNothing);
  });

  testWidgets('private page shows no form while the feature is off',
      (tester) async {
    await tester.pumpWidget(
        _page(PrivateHealthDetailsPage(repository: _FakeRepository(available: false))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('private-health-positive')), findsNothing);
    expect(find.textContaining('HIV'), findsNothing);
  });
}
