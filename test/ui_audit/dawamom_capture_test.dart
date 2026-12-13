// UI audit captures (not a golden test). Writes PNGs to
// ../ui_audit_compare/<phase>/ when run with
//   flutter test test/ui_audit --dart-define=UI_AUDIT_PHASE=before
// Without the define it renders the screens and writes nothing.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/appointments/domain/clinic_visit.dart';
import 'package:dawa_mom/features/appointments/presentation/dawa_care_page.dart';
import 'package:dawa_mom/features/appointments/presentation/dawa_next_clinic_visit_card.dart';
import 'package:dawa_mom/features/care_plan/domain/dawa_care_item.dart';
import 'package:dawa_mom/features/child_health/data/child_health_repository.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_overview.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_card_scanner_page.dart';
import 'package:dawa_mom/features/confidential_followup/data/confidential_followup_repository.dart';
import 'package:dawa_mom/features/confidential_followup/domain/confidential_followup.dart';
import 'package:dawa_mom/features/confidential_followup/presentation/confidential_followup_card.dart';
import 'package:dawa_mom/features/confidential_followup/presentation/private_health_details_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../child_vaccine_card_test.dart' show given, seededSchedule;

const _phase = String.fromEnvironment('UI_AUDIT_PHASE');

class _Repo extends ConfidentialFollowupRepository {
  _Repo(this.state) : super(buildFlag: true);
  ConfidentialFollowup state;
  @override
  Future<bool> enabled() async => true;
  @override
  Future<ConfidentialFollowup> load() async => state;
  @override
  Future<void> saveSelfStatus(String status) async =>
      state = ConfidentialFollowup(selfStatus: status);
  @override
  Future<void> removeSelfStatus() async => state = ConfidentialFollowup.none;
}

final _sizes = {'phone': const Size(390, 844), 'tablet': const Size(820, 1180)};

Future<void> _shot(WidgetTester tester, String name) async {
  if (_phase.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('ui-audit-root')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('../ui_audit_compare/$_phase/dawamom_$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

Future<void> _pump(WidgetTester tester, Widget home, Size size, Brightness b) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  DawaColors.brightness = b;
  await tester.pumpWidget(RepaintBoundary(
    key: const ValueKey('ui-audit-root'),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: b == Brightness.dark ? DawaTheme.dark() : DawaTheme.light(),
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

Widget _careHost(ConfidentialFollowup state) => Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: DawaConfidentialFollowupCard(
            initial: state,
            today: DateTime(2026, 12, 13),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('Poppins')
          ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Poppins-Medium.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Poppins-SemiBold.ttf')))
        .load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => DawaColors.brightness = Brightness.light);

  final babies = ConfidentialFollowup(children: [
    ChildFollowup(childId: 'a', name: 'Mwila', active: true, nextStepKey: 'pcr_6w', nextVisitOn: DateTime(2026, 12, 20)),
    ChildFollowup(childId: 'b', name: 'Chanda', active: true, nextStepKey: 'ctx_start', nextVisitOn: DateTime(2026, 12, 9)),
  ]);

  for (final size in _sizes.entries) {
    for (final b in Brightness.values) {
      final tag = '${size.key}_${b.name}';
      testWidgets('private page empty $tag', (tester) async {
        await _pump(tester, PrivateHealthDetailsPage(repository: _Repo(ConfidentialFollowup.none)), size.value, b);
        await _shot(tester, 'private_empty_$tag');
      });
      testWidgets('private page saved $tag', (tester) async {
        await _pump(tester, PrivateHealthDetailsPage(repository: _Repo(const ConfidentialFollowup(selfStatus: 'positive'))), size.value, b);
        await _shot(tester, 'private_saved_$tag');
      });
      testWidgets('care card $tag', (tester) async {
        await _pump(tester, _careHost(babies), size.value, b);
        await _shot(tester, 'care_card_$tag');
        await tester.tap(find.byKey(const ValueKey('confidential-followup-tips')));
        await tester.pumpAndSettle();
        await _shot(tester, 'care_card_tips_$tag');
      });

      testWidgets('care plan $tag', (tester) async {
        final now = DateTime.now();
        DawaCareItem item(String id, String title, int days,
                {DawaCareItemPriority p = DawaCareItemPriority.routine,
                DawaCareItemStatus st = DawaCareItemStatus.scheduled}) =>
            DawaCareItem(id: id, motherId: 'm', patientId: 'p', type: 'anc_visit', title: title,
                status: st, priority: p, dueAt: DateTime(now.year, now.month, now.day + days),
                source: 'clinician', createdAt: now, updatedAt: now);
        await _pump(tester, DawaCarePage(initialAppointments: const [], initialClinics: const [], initialCareItems: [
          item('c1', 'Blood pressure check', 1, p: DawaCareItemPriority.high, st: DawaCareItemStatus.due),
          item('c2', 'Second ANC visit', 10),
          item('c3', 'Ultrasound scan', 20),
          item('c4', 'Iron tablets review', 30),
          item('c5', 'Birth plan talk', 40),
        ]), size.value, b);
        await _shot(tester, 'care_plan_$tag');
        await tester.ensureVisible(find.byKey(const ValueKey('care-plan-show-all')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('care-plan-show-all')));
        await tester.pumpAndSettle();
        await _shot(tester, 'care_plan_all_$tag');
      });
      testWidgets('next clinic visit $tag', (tester) async {
        await _pump(tester, Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
          DawaNextClinicVisitCard(visit: ClinicVisit(id: 'v1', date: DateTime(2027, 1, 5), startTime: '09:30', clinicName: 'Kanyama Clinic'), today: DateTime(2027, 1, 4)),
          const SizedBox(height: 16),
          DawaNextClinicVisitCard(visit: ClinicVisit(id: 'v2', date: DateTime(2027, 1, 12), kind: ClinicVisitKind.childImmunization), today: DateTime(2027, 1, 4)),
        ])))), size.value, b);
        await _shot(tester, 'next_clinic_visit_$tag');
      });
      testWidgets('health book $tag', (tester) async {
        final snap = ChildHealthSnapshot(children: [
          ChildProfile(id: 'mwila', name: 'Mwila', sex: ChildSex.male, dateOfBirth: DateTime(2026, 9, 1), birthWeightKg: 3.1, childHealthId: 'DWC-7KQM-X3PA'),
        ], schedule: seededSchedule(), immunizations: [given('BCG', 1, DateTime(2026, 9, 1), child: 'mwila')], measurements: const []);
        await _pump(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(child: DawaBabyOverview(
            snapshot: snap, today: DateTime(2026, 11, 30), initialChildId: 'mwila', scanCard: (_) async => const CardScanTypeInstead())))), size.value, b);
        await _shot(tester, 'baby_overview_$tag');
        await tester.ensureVisible(find.byKey(const ValueKey('baby-open-book')));
        await tester.tap(find.byKey(const ValueKey('baby-open-book')));
        await tester.pumpAndSettle();
        await _shot(tester, 'health_book_$tag');
      });
      testWidgets('card scanner $tag', (tester) async {
        for (final denied in [false, true]) {
          await tester.pumpWidget(const SizedBox());
          await _pump(tester, Builder(builder: (context) => Scaffold(body: Center(child: TextButton(
              onPressed: () => DawaCardScannerPage.open(context, cameraBuilder: (c, _, unavailable) =>
                  denied ? unavailable(c) : const ColoredBox(color: Color(0xFF2B2B2B))),
              child: const Text('go'))))), size.value, b);
          await tester.tap(find.text('go'));
          await tester.pumpAndSettle();
          await _shot(tester, denied ? 'scanner_denied_$tag' : 'scanner_$tag');
        }
      });
      testWidgets('care card mother only $tag', (tester) async {
        await _pump(tester, _careHost(const ConfidentialFollowup(selfStatus: 'positive')), size.value, b);
        await _shot(tester, 'care_card_mother_only_$tag');
      });
    }
  }
}
