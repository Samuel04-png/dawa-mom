import 'package:intl/intl.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_interactions.dart';
import '/features/confidential_followup/data/confidential_followup_repository.dart';
import '/features/confidential_followup/domain/confidential_followup.dart';
import '/localization/dawa_localized_material.dart';

/// Care tab card for a mother in follow-up, or whose baby is. Neutral words
/// only ("Your follow-up care", "Baby's 6-week test visit"), safe for a
/// shared phone. Renders nothing at all otherwise, and makes no request
/// while the feature is off.
class DawaConfidentialFollowupCard extends StatefulWidget {
  const DawaConfidentialFollowupCard({
    super.key,
    this.repository,
    this.initial,
    this.today,
    this.padding = const EdgeInsets.only(bottom: DawaSpacing.md),
  });

  final ConfidentialFollowupRepository? repository;

  /// Injected in tests.
  final ConfidentialFollowup? initial;
  final DateTime? today;
  final EdgeInsets padding;

  @override
  State<DawaConfidentialFollowupCard> createState() =>
      _DawaConfidentialFollowupCardState();
}

class _DawaConfidentialFollowupCardState
    extends State<DawaConfidentialFollowupCard> {
  late Future<ConfidentialFollowup> _load = _read();
  bool _showTips = false;

  @override
  void initState() {
    super.initState();
    ConfidentialFollowupRepository.changes.addListener(_reload);
  }

  @override
  void dispose() {
    ConfidentialFollowupRepository.changes.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted || widget.initial != null) return;
    setState(() {
      _load = _read();
    });
  }

  Future<ConfidentialFollowup> _read() async {
    if (widget.initial != null) return widget.initial!;
    try {
      return await (widget.repository ?? ConfidentialFollowupRepository())
          .load();
    } catch (_) {
      return ConfidentialFollowup.none;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ConfidentialFollowup>(
        future: _load,
        builder: (context, snap) {
          final state = snap.data;
          if (state == null || !state.showsFollowup) {
            return const SizedBox.shrink();
          }
          final now = widget.today ?? DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final visits = [
            for (final c in state.activeChildren)
              if (c.nextVisitOn != null) c,
          ]..sort((a, b) => a.nextVisitOn!.compareTo(b.nextVisitOn!));
          return Padding(
            padding: widget.padding,
            child: DawaCard(
              key: const ValueKey('confidential-followup-card'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('Your follow-up care'),
                      style: context.dawaSectionTitle),
                  const SizedBox(height: DawaSpacing.xxs),
                  for (final c in visits) _VisitRow(child: c, today: today),
                  if (visits.isEmpty)
                    Text(
                      context.tr(
                          'Your clinic will tell you the date of your next visit.'),
                      style: context.dawaBody,
                    ),
                  const SizedBox(height: DawaSpacing.xxs),
                  Semantics(
                    expanded: _showTips,
                    child: DawaTextButton(
                      key: const ValueKey('confidential-followup-tips'),
                      label: _showTips ? 'Hide tips' : 'Helpful reminders',
                      icon: _showTips
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      compact: true,
                      onPressed: () async =>
                          setState(() => _showTips = !_showTips),
                    ),
                  ),
                  // The list grows and shrinks rather than jumping.
                  AnimatedSize(
                    duration:
                        DawaMotion.resolve(context, DawaMotion.standard),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: !_showTips
                        ? const SizedBox(width: double.infinity)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final tip in followupGuidance)
                                Padding(
                                  padding: const EdgeInsets.only(
                                      bottom: DawaSpacing.xxs),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 9),
                                        child: Icon(Icons.circle,
                                            size: 6, color: DawaColors.primary),
                                      ),
                                      const SizedBox(width: DawaSpacing.xs),
                                      Expanded(
                                        child: Text(context.tr(tip),
                                            style: context.dawaBody),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}

class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.child, required this.today});

  final ChildFollowup child;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final date = child.nextVisitOn!;
    final overdue = date.isBefore(today);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: DawaSpacing.xxs),
      child: Row(
        children: [
          DawaIconBadge(
            icon: Icons.event_available_outlined,
            color: overdue ? DawaColors.warning : DawaColors.primary,
          ),
          const SizedBox(width: DawaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(child.nextVisitLabel,
                    style:
                        context.dawaBody.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  overdue
                      ? '${context.tr('Was due')} ${DateFormat('d MMM').format(date)}. ${context.tr('Please visit your clinic.')}'
                      : DateFormat('EEE d MMM').format(date),
                  style: context.dawaCaption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
