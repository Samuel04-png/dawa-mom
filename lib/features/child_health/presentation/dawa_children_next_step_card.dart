import 'package:go_router/go_router.dart';

import '/design_system/dawa_design_tokens.dart';
import '/features/child_health/data/child_health_repository.dart';
import '/features/child_health/domain/child_age.dart';
import '/features/child_health/domain/child_next_steps.dart';
import '/features/feedback/dawa_feedback.dart';
import '/localization/dawa_localized_material.dart';
import '/navbar/period_tracker/period_tracker_widget.dart';
import 'baby_theme.dart';

/// "For your children": the same next vaccine step Home shows, so Care and
/// Notifications never say "nothing to do" while a child has a vaccine due.
/// Shows nothing when there are no children under five.
class DawaChildrenNextStepCard extends StatefulWidget {
  const DawaChildrenNextStepCard({
    super.key,
    this.snapshot,
    this.repository,
    this.today,
    this.padding = const EdgeInsets.only(bottom: DawaSpacing.md),
  });

  /// Injected in tests; otherwise read (cache first) from the repository.
  final ChildHealthSnapshot? snapshot;
  final ChildHealthRepository? repository;
  final DateTime? today;
  final EdgeInsets padding;

  @override
  State<DawaChildrenNextStepCard> createState() => _DawaChildrenNextStepCardState();
}

class _DawaChildrenNextStepCardState extends State<DawaChildrenNextStepCard> {
  late Future<ChildHealthSnapshot?> _load;

  @override
  void initState() {
    super.initState();
    _load = _read();
    ChildHealthRepository.changes.addListener(_reload);
  }

  @override
  void dispose() {
    ChildHealthRepository.changes.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted && widget.snapshot == null) setState(() => _load = _read());
  }

  Future<ChildHealthSnapshot?> _read() async {
    if (widget.snapshot != null) return widget.snapshot;
    try {
      return await (widget.repository ?? ChildHealthRepository()).load();
    } catch (_) {
      return null; // The rest of the page still works without this card.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ChildHealthSnapshot?>(
      future: _load,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return const SizedBox.shrink();
        final now = widget.today ?? DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final steps = childNextSteps(data, today);
        if (steps.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: widget.padding,
          child: _Card(steps: steps.take(3).toList(), today: today),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.steps, required this.today});

  final List<ChildNextStep> steps;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final anyDue = steps.any((s) => s.needsAction);
    return BabyCard(
      key: const ValueKey('children-next-step'),
      color: anyDue ? p.apricotSoft : p.card,
      borderColor: anyDue ? p.apricot.withValues(alpha: .25) : null,
      padding: const EdgeInsets.fromLTRB(DawaSpacing.md, DawaSpacing.sm, DawaSpacing.sm, DawaSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr(steps.length == 1 ? 'For your baby' : 'For your children'),
            style: context.dawaCaption.copyWith(
              color: anyDue ? p.apricot : p.inkSoft,
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final step in steps)
            _StepRow(step: step, today: today),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.today});

  final ChildNextStep step;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final color = switch (step.urgency) {
      ChildStepUrgency.pastDate || ChildStepUrgency.dueToday => p.apricot,
      ChildStepUrgency.upcoming => DawaColors.primary,
      ChildStepUrgency.complete => p.leaf,
    };
    return Semantics(
      button: true,
      label: '${step.child.name}. ${context.tr(step.message)}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('children-next-step-${step.child.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          DawaFeedback.tap();
          context.go(PeriodTrackerWidget.routePath);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: DawaSpacing.xs),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: .14),
                  child: Text(
                    step.child.name.isEmpty ? '?' : step.child.name.characters.first.toUpperCase(),
                    style: context.dawaSectionTitle.copyWith(color: color),
                  ),
                ),
                const SizedBox(width: DawaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${step.child.name} · ${ChildAge.label(step.child.dateOfBirth, today)}',
                        style: context.dawaSectionTitle.copyWith(color: p.ink, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(step.message, style: context.dawaCaption.copyWith(color: p.inkSoft)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: p.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
