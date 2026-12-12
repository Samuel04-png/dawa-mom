import 'package:dawa_mom/design_system/dawa_design_tokens.dart';
import 'package:dawa_mom/features/child_health/domain/baby_month_guide.dart';
import 'package:dawa_mom/features/child_health/domain/child_records.dart';
import 'package:dawa_mom/features/child_health/domain/motor_milestones.dart';
import 'package:dawa_mom/features/child_health/presentation/dawa_baby_month_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('every day from birth to 5 years has exactly one stage', () {
    for (var day = 0; day <= 1826; day++) {
      final matches = BabyMonthGuide.stages
          .where((s) => day >= s.fromDays && day < s.toDays)
          .length;
      expect(matches, 1, reason: 'day $day');
    }
    expect(BabyMonthGuide.forAge(3)!.title, 'First month');
    expect(BabyMonthGuide.forAge(200)!.title, '6 to 9 months');
    expect(BabyMonthGuide.forAge(-1), isNull);
  });

  test('a milestone is raised only after its WHO window, and never for crawling', () {
    final sit = MotorMilestones.all.firstWhere((m) => m.id == 'sit');
    final crawl = MotorMilestones.all.firstWhere((m) => m.id == 'crawl');
    MilestoneStatus at(MotorMilestone m, double months, {bool done = false}) =>
        MotorMilestones.statusOf(m, ageDays: (months * 30.4375).round(), done: done);
    expect(at(sit, 3), MilestoneStatus.notYet);
    expect(at(sit, 6), MilestoneStatus.now);
    expect(at(sit, 10), MilestoneStatus.askClinic);
    expect(at(sit, 10, done: true), MilestoneStatus.done);
    expect(at(crawl, 16), MilestoneStatus.now);
    expect(sit.window, 'Most babies: 3 to 10 months');
  });

  testWidgets('a 10-month-old: stage, ticking a milestone, and what to ask about', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final today = DateTime(2026, 12, 12);
    final child = ChildProfile(
      id: 'c1', name: 'Chanda', sex: ChildSex.male,
      dateOfBirth: DateTime(2026, 2, 1), // ~10.3 months
    );
    await tester.pumpWidget(MaterialApp(
      theme: DawaTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(child: DawaBabyMonthGuide(child: child, today: today)),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Growing and learning'), findsOneWidget);
    expect(find.byKey(const ValueKey('baby-stage-m9')), findsOneWidget);
    // Past 9.2 months and not ticked: shown to the health worker.
    expect(find.byKey(const ValueKey('baby-milestones-ask')), findsOneWidget);
    expect(find.textContaining('Sits without support.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('milestone-sit')));
    await tester.tap(find.byKey(const ValueKey('milestone-sit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('baby-milestones-ask')), findsNothing);
    expect(await const MilestoneStore().load('c1'), {'sit': today});
  });
}
