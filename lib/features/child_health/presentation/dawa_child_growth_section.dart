import '/localization/dawa_localized_material.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/features/child_health/domain/child_records.dart';

/// Growth measurements recorded by the clinic. The chart is added with the
/// WHO reference data; until then the history is listed.
class DawaChildGrowthSection extends StatelessWidget {
  const DawaChildGrowthSection({
    super.key,
    required this.child,
    required this.measurements,
    required this.today,
  });

  final ChildProfile child;
  final List<GrowthMeasurement> measurements;
  final DateTime today;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DawaSectionHeader(
            title: 'Growth',
            subtitle: 'Weight and length from clinic visits',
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
            DawaGrowthHistory(measurements: measurements),
        ],
      );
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
                      localizations.formatMediumDate(newestFirst[i].measuredOn),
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

  static String _values(GrowthMeasurement m) => [
        if (m.weightKg != null) '${m.weightKg!.toStringAsFixed(2)} kg',
        if (m.lengthHeightCm != null) '${m.lengthHeightCm!.toStringAsFixed(1)} cm',
        if (m.muacCm != null) 'MUAC ${m.muacCm!.toStringAsFixed(1)} cm',
      ].join(' · ');
}
