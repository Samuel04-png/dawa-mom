import '/localization/dawa_localized_material.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/who_growth.dart';
import '/features/child_health/presentation/growth_chart.dart';
import 'baby_dates.dart';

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

  GrowthChartPalette get _palette => GrowthChartPalette(
        median: DawaColors.greenDark,
        reference: DawaColors.warning,
        severe: DawaColors.danger,
        band: DawaColors.softGreen,
        point: DawaColors.orange,
        grid: DawaColors.line,
        label: DawaColors.muted,
        surface: DawaColors.surface,
      );

  @override
  Widget build(BuildContext context) {
    final measurements = widget.measurements;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DawaSectionHeader(
          title: 'Growth',
          subtitle: 'Measurements from clinic visits',
        ),
        const SizedBox(height: DawaSpacing.sm),
        if (measurements.isEmpty)
          const DawaEmptyState(
            icon: Icons.straighten_rounded,
            title: 'No measurements yet',
            message:
                'Your clinic records weight and length at each visit. They will appear here.',
          )
        else
          FutureBuilder<WhoGrowthReference>(
            future: _reference,
            builder: (context, snapshot) {
              final reference = snapshot.data;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (reference != null) ...[
                    _GrowthStatusCard(
                      assessment: GrowthAssessment.of(
                        child: widget.child,
                        measurement: measurements.last,
                        reference: reference,
                      ),
                    ),
                    const SizedBox(height: DawaSpacing.sm),
                    _chartCard(context, reference),
                    const SizedBox(height: DawaSpacing.sm),
                  ] else if (snapshot.hasError) ...[
                    Text(
                      'The growth chart could not be shown. Your measurements are listed below.',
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
    final points = [
      for (final m in widget.measurements)
        growthChartPoint(
          indicator,
          m,
          GrowthAssessment.of(child: widget.child, measurement: m, reference: reference),
        ),
    ].whereType<(double, double)>().toList();
    return DawaCard(
      key: const ValueKey('baby-growth-chart-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DawaSegmentedControl(
            keyPrefix: 'baby-growth-mode',
            selectedIndex: charts.indexOf(indicator),
            onSelected: (index) => setState(() => _chart = charts[index]),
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
                    ? 'No length recorded yet.'
                    : 'No weight recorded yet.',
                textAlign: TextAlign.center,
                style: context.dawaCaption,
              ),
            )
          else
            GrowthChart(
              key: ValueKey('baby-growth-chart-${indicator.name}'),
              reference: reference,
              sex: widget.child.sex,
              indicator: indicator,
              points: points,
              palette: _palette,
              height: 210,
              semanticLabel: context.tr(switch (indicator) {
                GrowthIndicator.lengthHeightForAge =>
                  'Length chart compared with the WHO growth reference.',
                GrowthIndicator.headCircumferenceForAge =>
                  'Head size chart compared with the WHO growth reference.',
                _ => 'Weight chart compared with the WHO growth reference.',
              }),
            ),
          const SizedBox(height: DawaSpacing.xs),
          GrowthChartLegend(palette: _palette, style: context.dawaCaption),
          const SizedBox(height: DawaSpacing.xs),
          Text(
            'The green band is the expected range for ${widget.child.sex == ChildSex.female ? 'girls' : 'boys'} (WHO Child Growth Standards).',
            style: context.dawaCaption,
          ),
        ],
      ),
    );
  }
}

class _GrowthStatusCard extends StatelessWidget {
  const _GrowthStatusCard({required this.assessment});

  final GrowthAssessment assessment;

  @override
  Widget build(BuildContext context) {
    final status = motherGrowthStatus(assessment);
    final (IconData icon, Color color, String title, String message) = switch (status) {
      MotherGrowthStatus.growingWell => (
          Icons.eco_rounded,
          DawaColors.healthGreen,
          'Growing well',
          'The last check is within the expected range. Keep going to growth checks.',
        ),
      MotherGrowthStatus.belowRange => (
          Icons.info_outline_rounded,
          DawaColors.warning,
          'Below the expected range',
          'Talk to your health worker at your next visit about feeding and growth.',
        ),
      MotherGrowthStatus.wellBelowRange => (
          Icons.info_outline_rounded,
          DawaColors.warning,
          'Well below the expected range',
          'Please visit your health worker soon so they can check your baby’s growth with you.',
        ),
      MotherGrowthStatus.notEnoughData => (
          Icons.straighten_rounded,
          DawaColors.muted,
          'Growth recorded',
          'Your clinic will compare weight and length at the next visit.',
        ),
    };
    return DawaCard(
      key: ValueKey('baby-growth-status-${status.name}'),
      color: DawaColors.warmSurface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DawaIconBadge(icon: icon, color: color),
          const SizedBox(width: DawaSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.dawaSectionTitle),
                const SizedBox(height: 3),
                Text(message, style: context.dawaCaption),
              ],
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
    return DawaCard(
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
