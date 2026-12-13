import '/localization/dawa_localized_material.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/who_growth.dart';
import '/features/child_health/presentation/growth_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/design_system/dawa_interactions.dart';
import '/features/feedback/dawa_feedback.dart';
import 'baby_dates.dart';
import 'baby_theme.dart';

/// Growth recorded by the clinic, against the WHO Child Growth Standards.
/// The wording is calm and never a diagnosis; flags are for health workers.
class DawaChildGrowthSection extends StatefulWidget {
  const DawaChildGrowthSection({
    super.key,
    required this.child,
    required this.measurements,
    required this.today,
    this.reference,
  });

  final ChildProfile child;
  final List<GrowthMeasurement> measurements;
  final DateTime today;

  /// Injected in tests; otherwise loaded once from the bundled WHO tables.
  final WhoGrowthReference? reference;

  @override
  State<DawaChildGrowthSection> createState() => _DawaChildGrowthSectionState();
}

class _DawaChildGrowthSectionState extends State<DawaChildGrowthSection> {
  late final Future<WhoGrowthReference> _reference = widget.reference == null
      ? WhoGrowthReference.load()
      : Future.value(widget.reference);
  GrowthIndicator _chart = GrowthIndicator.weightForAge;
  int? _selected;

  GrowthChartPalette get _palette {
    final p = BabyPalette.current;
    return GrowthChartPalette(
      median: p.leaf,
      reference: DawaColors.warning,
      severe: DawaColors.danger,
      band: p.leafSoft,
      point: p.apricot,
      grid: p.line,
      label: p.inkSoft,
      surface: p.card,
    );
  }

  @override
  void didUpdateWidget(DawaChildGrowthSection old) {
    super.didUpdateWidget(old);
    if (old.child.id != widget.child.id) _selected = null;
  }

  String get _he => widget.child.sex == ChildSex.female ? 'her' : 'his';

  @override
  Widget build(BuildContext context) {
    final measurements = widget.measurements;
    return Column(
      key: const ValueKey('baby-growth'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BabySectionTitle(
          title: 'Growth',
          subtitle: measurements.isEmpty
              ? 'Weight and length from clinic visits'
              : '${measurements.length} ${measurements.length == 1 ? 'check' : 'checks'} from your clinic',
        ),
        const SizedBox(height: DawaSpacing.sm),
        if (measurements.isEmpty)
          BabyCard(
            key: const ValueKey('baby-growth-empty'),
            child: Row(
              children: [
                const SproutGrow(size: 52),
                const SizedBox(width: DawaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No growth check yet', style: context.dawaSectionTitle),
                      const SizedBox(height: 2),
                      Text(
                        'At the next visit, ask the nurse to weigh ${widget.child.name}. The chart starts here.',
                        style: context.dawaCaption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          FutureBuilder<WhoGrowthReference>(
            future: _reference,
            builder: (context, snapshot) {
              final reference = snapshot.data;
              if (reference == null && !snapshot.hasError) {
                return const DawaLoadingSkeleton();
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (reference != null) ...[
                    _GrowthStatusCard(
                      name: widget.child.name,
                      pronoun: _he,
                      assessment: GrowthAssessment.of(
                        child: widget.child,
                        measurement: measurements.last,
                        reference: reference,
                      ),
                      previous: measurements.length < 2
                          ? null
                          : GrowthAssessment.of(
                              child: widget.child,
                              measurement: measurements[measurements.length - 2],
                              reference: reference,
                            ),
                      milestoneKey: '${widget.child.id}:${measurements.last.measuredOn.toIso8601String()}',
                    ),
                    const SizedBox(height: DawaSpacing.sm),
                    _chartCard(context, reference),
                    const SizedBox(height: DawaSpacing.sm),
                  ] else ...[
                    Text(
                      'The chart could not open just now. Your measurements are listed below.',
                      style: context.dawaCaption,
                    ),
                    const SizedBox(height: DawaSpacing.sm),
                  ],
                  DawaGrowthHistory(measurements: measurements),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _chartCard(BuildContext context, WhoGrowthReference reference) {
    // Head size appears only once the clinic has measured it.
    final charts = [
      GrowthIndicator.weightForAge,
      GrowthIndicator.lengthHeightForAge,
      if (widget.measurements.any((m) => m.headCircumferenceCm != null))
        GrowthIndicator.headCircumferenceForAge,
    ];
    final indicator = charts.contains(_chart) ? _chart : charts.first;
    final measured = <(GrowthMeasurement, GrowthAssessment, (double, double))>[
      for (final m in widget.measurements)
        if (GrowthAssessment.of(child: widget.child, measurement: m, reference: reference)
            case final a)
          if (growthChartPoint(indicator, m, a) case final point?) (m, a, point),
    ];
    final points = [for (final m in measured) m.$3];
    final selected = _selected != null && _selected! < measured.length ? _selected : null;
    final still = babyReducedMotion(context);
    return BabyCard(
      key: const ValueKey('baby-growth-chart-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DawaSegmentedControl(
            keyPrefix: 'baby-growth-mode',
            selectedIndex: charts.indexOf(indicator),
            onSelected: (index) {
              DawaFeedback.select();
              setState(() {
                _chart = charts[index];
                _selected = null;
              });
            },
            items: [
              const DawaSegmentedItem(label: 'Weight', icon: Icons.monitor_weight_outlined),
              const DawaSegmentedItem(label: 'Length', icon: Icons.straighten_rounded),
              if (charts.length > 2)
                const DawaSegmentedItem(label: 'Head', icon: Icons.face_outlined),
            ],
          ),
          const SizedBox(height: DawaSpacing.sm),
          if (points.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: DawaSpacing.lg),
              child: Text(
                indicator == GrowthIndicator.lengthHeightForAge
                    ? 'No length recorded yet. Ask the nurse to measure at the next visit.'
                    : 'No weight recorded yet. Ask the nurse to weigh your baby at the next visit.',
                textAlign: TextAlign.center,
                style: context.dawaCaption,
              ),
            )
          else
            TweenAnimationBuilder<double>(
              key: ValueKey('baby-growth-draw-${indicator.name}-${widget.child.id}'),
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: still ? Duration.zero : const Duration(milliseconds: 1100),
              curve: Curves.easeInOutCubic,
              builder: (context, progress, _) => GrowthChart(
                key: ValueKey('baby-growth-chart-${indicator.name}'),
                reference: reference,
                sex: widget.child.sex,
                indicator: indicator,
                points: points,
                palette: _palette,
                height: 210,
                progress: progress,
                selectedIndex: selected,
                onPointTap: (i) {
                  if (i != null) DawaFeedback.select();
                  setState(() => _selected = i == _selected ? null : i);
                },
                semanticLabel: context.tr(switch (indicator) {
                  GrowthIndicator.lengthHeightForAge =>
                    'Length chart compared with the WHO growth reference. Tap a dot to read it.',
                  GrowthIndicator.headCircumferenceForAge =>
                    'Head size chart compared with the WHO growth reference. Tap a dot to read it.',
                  _ => 'Weight chart compared with the WHO growth reference. Tap a dot to read it.',
                }),
              ),
            ),
          AnimatedSwitcher(
            duration: DawaMotion.resolve(context, DawaMotion.standard),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: child),
            ),
            child: selected == null
                ? Padding(
                    key: const ValueKey('baby-growth-hint'),
                    padding: const EdgeInsets.only(top: DawaSpacing.xs),
                    child: Text(
                      'Tap a dot to see that check.',
                      style: context.dawaCaption.copyWith(color: BabyPalette.current.inkSoft),
                    ),
                  )
                : _PointBubble(
                    key: ValueKey('baby-growth-point-$selected'),
                    name: widget.child.name,
                    pronoun: _he,
                    indicator: indicator,
                    measurement: measured[selected].$1,
                    assessment: measured[selected].$2,
                  ),
          ),
          const SizedBox(height: DawaSpacing.xs),
          GrowthChartLegend(palette: _palette, style: context.dawaCaption),
          const SizedBox(height: DawaSpacing.xs),
          Text(
            'The green band is where most healthy ${widget.child.sex == ChildSex.female ? 'girls' : 'boys'} grow (WHO).',
            style: context.dawaCaption,
          ),
        ],
      ),
    );
  }
}

/// Plain words for a growth status, for the mother. Never a diagnosis.
({String title, String message}) motherGrowthWords(
  MotherGrowthStatus status,
  String name,
  String pronoun,
) =>
    switch (status) {
      MotherGrowthStatus.growingWell => (
          title: '$name is growing well',
          message: 'The last check is in the healthy range. Keep going to growth checks.',
        ),
      MotherGrowthStatus.belowRange => (
          title: '$name is a little small for $pronoun age',
          message: 'Show this to the nurse at your next visit. They can help with feeding.',
        ),
      MotherGrowthStatus.wellBelowRange => (
          title: '$name needs a growth check soon',
          message: 'Please visit your clinic soon so the nurse can check $pronoun growth with you.',
        ),
      MotherGrowthStatus.notEnoughData => (
          title: 'Growth recorded',
          message: 'Your clinic will compare weight and length at the next visit.',
        ),
    };

class _GrowthStatusCard extends StatefulWidget {
  const _GrowthStatusCard({
    required this.name,
    required this.pronoun,
    required this.assessment,
    required this.milestoneKey,
    this.previous,
  });

  final String name;
  final String pronoun;
  final GrowthAssessment assessment;
  final GrowthAssessment? previous;
  final String milestoneKey;

  @override
  State<_GrowthStatusCard> createState() => _GrowthStatusCardState();
}

class _GrowthStatusCardState extends State<_GrowthStatusCard> {
  bool get _backInRange {
    final now = motherGrowthStatus(widget.assessment);
    final before = motherGrowthStatus(widget.previous);
    return now == MotherGrowthStatus.growingWell &&
        (before == MotherGrowthStatus.belowRange || before == MotherGrowthStatus.wellBelowRange);
  }

  @override
  void initState() {
    super.initState();
    if (_backInRange) _celebrateOnce();
  }

  Future<void> _celebrateOnce() async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'dawa_baby_back_in_range:${widget.milestoneKey}';
    if (prefs.getBool(key) == true) return;
    await prefs.setBool(key, true);
    await DawaFeedback.milestone();
  }

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final status = motherGrowthStatus(widget.assessment);
    final words = motherGrowthWords(status, widget.name, widget.pronoun);
    final back = _backInRange;
    final (Color color, Color soft) = switch (status) {
      MotherGrowthStatus.growingWell => (p.leaf, p.leafSoft),
      MotherGrowthStatus.belowRange || MotherGrowthStatus.wellBelowRange => (p.apricot, p.apricotSoft),
      MotherGrowthStatus.notEnoughData => (p.slate, p.slateSoft),
    };
    return BabyCard(
      key: ValueKey('baby-growth-status-${status.name}'),
      color: soft,
      borderColor: color.withValues(alpha: .25),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (status == MotherGrowthStatus.growingWell)
            SproutGrow(key: ValueKey('baby-sprout-${back ? 'back' : 'well'}'), size: 48)
          else
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: p.card, shape: BoxShape.circle),
              child: Icon(
                status == MotherGrowthStatus.notEnoughData
                    ? Icons.straighten_rounded
                    : Icons.volunteer_activism_rounded,
                color: color,
              ),
            ),
          const SizedBox(width: DawaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (back) ...[
                  Container(
                    key: const ValueKey('baby-growth-back-in-range'),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(BabyRadii.chip),
                    ),
                    child: Text(
                      'Back in the healthy range',
                      style: context.dawaCaption.copyWith(color: p.leaf, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(words.title, style: context.dawaSectionTitle.copyWith(color: p.ink)),
                const SizedBox(height: 3),
                Text(words.message, style: context.dawaCaption.copyWith(color: p.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the mother reads after tapping a dot on the chart.
class _PointBubble extends StatelessWidget {
  const _PointBubble({
    super.key,
    required this.name,
    required this.pronoun,
    required this.indicator,
    required this.measurement,
    required this.assessment,
  });

  final String name;
  final String pronoun;
  final GrowthIndicator indicator;
  final GrowthMeasurement measurement;
  final GrowthAssessment assessment;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final value = switch (indicator) {
      GrowthIndicator.lengthHeightForAge => measurement.lengthHeightCm == null
          ? null
          : '${measurement.lengthHeightCm!.toStringAsFixed(1)} cm long',
      GrowthIndicator.headCircumferenceForAge => measurement.headCircumferenceCm == null
          ? null
          : 'head ${measurement.headCircumferenceCm!.toStringAsFixed(1)} cm',
      _ => measurement.weightKg == null ? null : '${measurement.weightKg!.toStringAsFixed(1)} kg',
    };
    final status = motherGrowthStatus(assessment);
    final plain = switch (status) {
      MotherGrowthStatus.growingWell => 'in the healthy range',
      MotherGrowthStatus.belowRange => 'a little small for $pronoun age',
      MotherGrowthStatus.wellBelowRange => 'small for $pronoun age. The nurse can help',
      MotherGrowthStatus.notEnoughData => 'recorded by your clinic',
    };
    final date = MaterialLocalizations.of(context).babyDate(measurement.measuredOn);
    return Container(
      margin: const EdgeInsets.only(top: DawaSpacing.xs),
      padding: const EdgeInsets.symmetric(horizontal: DawaSpacing.sm, vertical: DawaSpacing.xs),
      decoration: BoxDecoration(
        color: p.apricotSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, size: 10, color: p.apricot),
          const SizedBox(width: DawaSpacing.xs),
          Expanded(
            child: Text(
              '$date${value == null ? '' : ' · $value'}\n$name was $plain.',
              style: context.dawaCaption.copyWith(color: p.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class DawaGrowthHistory extends StatelessWidget {
  const DawaGrowthHistory({super.key, required this.measurements});

  final List<GrowthMeasurement> measurements;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final newestFirst = measurements.reversed.toList();
    return BabyCard(
      key: const ValueKey('baby-growth-history'),
      padding: const EdgeInsets.symmetric(
        horizontal: DawaSpacing.md,
        vertical: DawaSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < newestFirst.length; i++) ...[
            if (i > 0) Divider(height: 1, color: DawaColors.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: DawaSpacing.xs),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      localizations.babyDate(newestFirst[i].measuredOn),
                      style: context.dawaBody.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      _values(newestFirst[i]),
                      textAlign: TextAlign.end,
                      style: context.dawaCaption,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// MUAC is shown as a plain value; zones are for health workers only until
  /// thresholds are confirmed against Zambia IMAM guidance.
  static String _values(GrowthMeasurement m) => [
        if (m.weightKg != null) '${m.weightKg!.toStringAsFixed(2)} kg',
        if (m.lengthHeightCm != null) '${m.lengthHeightCm!.toStringAsFixed(1)} cm',
        if (m.headCircumferenceCm != null)
          'head ${m.headCircumferenceCm!.toStringAsFixed(1)} cm',
        if (m.muacCm != null) 'MUAC ${m.muacCm!.toStringAsFixed(1)} cm',
      ].join(' · ');
}
