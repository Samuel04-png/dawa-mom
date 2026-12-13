import '/localization/dawa_localized_material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/features/feedback/dawa_feedback.dart';
import 'baby_theme.dart';
import '/features/child_health/domain/baby_month_guide.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/motor_milestones.dart';

/// Ticked milestones, kept on this phone per child (id → date ticked).
class MilestoneStore {
  const MilestoneStore();

  static String _key(String childId) => 'dawa_child_milestones_v1:$childId';

  Future<Map<String, DateTime>> load(String childId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key(childId)) ?? const [];
    return {
      for (final entry in raw)
        if (entry.split('|') case [final id, final date]
            when DateTime.tryParse(date) != null)
          id: DateTime.parse(date),
    };
  }

  Future<void> save(String childId, Map<String, DateTime> done) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key(childId), [
      for (final MapEntry(:key, :value) in done.entries)
        '$key|${value.toIso8601String().substring(0, 10)}',
    ]);
  }
}

/// "Growing and learning": what to expect this month and the WHO motor
/// milestones the mother can tick as her baby reaches them.
class DawaBabyMonthGuide extends StatefulWidget {
  const DawaBabyMonthGuide({
    super.key,
    required this.child,
    required this.today,
    this.store = const MilestoneStore(),
  });

  final ChildProfile child;
  final DateTime today;
  final MilestoneStore store;

  @override
  State<DawaBabyMonthGuide> createState() => _DawaBabyMonthGuideState();
}

class _DawaBabyMonthGuideState extends State<DawaBabyMonthGuide> {
  Map<String, DateTime> _done = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(DawaBabyMonthGuide old) {
    super.didUpdateWidget(old);
    if (old.child.id != widget.child.id) _load();
  }

  Future<void> _load() async {
    final id = widget.child.id;
    final done = await widget.store.load(id);
    if (mounted && widget.child.id == id) setState(() => _done = done);
  }

  Future<void> _toggle(MotorMilestone milestone, bool value) async {
    final next = Map<String, DateTime>.of(_done);
    value ? next[milestone.id] = widget.today : next.remove(milestone.id);
    setState(() => _done = next);
    value ? DawaFeedback.select() : DawaFeedback.tap();
    await widget.store.save(widget.child.id, next);
  }

  int get _ageDays => widget.today.difference(widget.child.dateOfBirth).inDays;

  @override
  Widget build(BuildContext context) {
    final stage = BabyMonthGuide.forAge(_ageDays);
    if (stage == null) return const SizedBox.shrink();
    final showMilestones = MotorMilestones.showFor(_ageDays) &&
        _done.length < MotorMilestones.all.length;
    return Column(
      key: const ValueKey('baby-month-guide'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BabySectionTitle(
          title: 'Growing and learning',
          subtitle: '${widget.child.name} · ${context.tr(stage.title)}',
        ),
        const SizedBox(height: DawaSpacing.sm),
        _StageCard(stage: stage),
        if (showMilestones) ...[
          const SizedBox(height: DawaSpacing.sm),
          _MilestoneCard(
            childName: widget.child.name,
            ageDays: _ageDays,
            done: _done,
            onChanged: _toggle,
          ),
        ],
      ],
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.stage});

  final BabyMonthStage stage;

  @override
  Widget build(BuildContext context) => BabyCard(
        key: ValueKey('baby-stage-${stage.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Many babies at this age', style: context.dawaSectionTitle),
            const SizedBox(height: DawaSpacing.xs),
            for (final item in stage.canDo)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 10),
                      child: Icon(Icons.check_circle_outline_rounded,
                          size: 20, color: DawaColors.greenDark),
                    ),
                    Expanded(child: Text(item, style: context.dawaBody)),
                  ],
                ),
              ),
            Divider(height: DawaSpacing.lg, color: DawaColors.line),
            _Tip(
              icon: Icons.restaurant_rounded,
              color: DawaColors.orange,
              title: 'Feeding',
              text: stage.feeding,
            ),
            const SizedBox(height: DawaSpacing.sm),
            _Tip(
              icon: Icons.favorite_border_rounded,
              color: DawaColors.primary,
              title: 'Care',
              text: stage.care,
            ),
            const SizedBox(height: DawaSpacing.sm),
            _Tip(
              key: const ValueKey('baby-stage-watch'),
              icon: Icons.warning_amber_rounded,
              color: BabyPalette.current.apricot,
              title: 'When to act',
              text: stage.watchFor,
            ),
          ],
        ),
      );
}

class _Tip extends StatelessWidget {
  const _Tip({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DawaIconBadge(icon: icon, color: color, size: 36),
          const SizedBox(width: DawaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.dawaSectionTitle),
                const SizedBox(height: 2),
                Text(text, style: context.dawaBody),
              ],
            ),
          ),
        ],
      );
}

class _MilestoneCard extends StatelessWidget {
  const _MilestoneCard({
    required this.childName,
    required this.ageDays,
    required this.done,
    required this.onChanged,
  });

  final String childName;
  final int ageDays;
  final Map<String, DateTime> done;
  final void Function(MotorMilestone, bool) onChanged;

  @override
  Widget build(BuildContext context) {
    final statuses = {
      for (final m in MotorMilestones.all)
        m: MotorMilestones.statusOf(m,
            ageDays: ageDays, done: done.containsKey(m.id)),
    };
    final ask = [
      for (final MapEntry(:key, :value) in statuses.entries)
        if (value == MilestoneStatus.askClinic) key.label,
    ];
    return BabyCard(
      key: const ValueKey('baby-milestones'),
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Moving milestones', style: context.dawaSectionTitle),
                const SizedBox(height: 2),
                Text(
                  'Tick each one when $childName does it. Every baby is different.',
                  style: context.dawaCaption,
                ),
              ],
            ),
          ),
          if (ask.isNotEmpty)
            Container(
              key: const ValueKey('baby-milestones-ask'),
              margin: const EdgeInsets.fromLTRB(0, 12, 8, 4),
              padding: const EdgeInsets.all(DawaSpacing.sm),
              decoration: BoxDecoration(
                color: DawaColors.softOrange,
                borderRadius: BorderRadius.circular(DawaRadii.small),
              ),
              child: Text(
                '${context.tr('Most babies do these by now')}: ${ask.join(', ')}. '
                '${context.tr('If $childName does them, tick them below. If not, show this to your health worker at the next visit.')}',
                style: context.dawaBody,
              ),
            ),
          const SizedBox(height: 4),
          for (final MapEntry(key: milestone, value: status) in statuses.entries)
            CheckboxListTile(
              key: ValueKey('milestone-${milestone.id}'),
              value: status == MilestoneStatus.done,
              onChanged: (value) => onChanged(milestone, value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: BabyPalette.current.leaf,
              secondary: StarTwinkle(
                trigger: '${milestone.id}-$status',
                visible: status == MilestoneStatus.done,
              ),
              title: Text(
                milestone.label,
                style: context.dawaBody.copyWith(
                  fontWeight: status == MilestoneStatus.now
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: status == MilestoneStatus.notYet
                      ? DawaColors.textSecondary
                      : null,
                ),
              ),
              subtitle: Text(
                switch (status) {
                  MilestoneStatus.done => context.tr('Done'),
                  MilestoneStatus.now =>
                    '${context.tr('Around now')} · ${context.tr(milestone.window)}',
                  MilestoneStatus.notYet => context.tr(milestone.window),
                  MilestoneStatus.askClinic =>
                    context.tr('Worth asking the nurse'),
                },
                style: context.dawaCaption.copyWith(
                  color: status == MilestoneStatus.askClinic
                      ? BabyPalette.current.apricot
                      : status == MilestoneStatus.done
                          ? BabyPalette.current.leaf
                          : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
