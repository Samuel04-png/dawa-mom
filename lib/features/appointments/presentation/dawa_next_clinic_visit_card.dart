import '/localization/dawa_localized_material.dart';
import 'package:intl/intl.dart';

import '/design_system/dawa_design_tokens.dart';
import '../domain/clinic_visit.dart';

/// "Next clinic visit: Tue 5 Jan at Kanyama Clinic". Booked by the clinic,
/// so there is nothing to confirm or cancel here.
class DawaNextClinicVisitCard extends StatelessWidget {
  const DawaNextClinicVisitCard({super.key, required this.visit, required this.today});

  final ClinicVisit visit;
  final DateTime today;

  String _when(BuildContext context) {
    final day = DateTime(today.year, today.month, today.day);
    final days = visit.date.difference(day).inDays;
    final date = days == 0
        ? context.tr('Today')
        : days == 1
            ? context.tr('Tomorrow')
            : DateFormat('EEE d MMM').format(visit.date);
    final time = visit.startTime;
    if (time == null) return date;
    final parts = time.split(':');
    final at = DateTime(2000, 1, 1, int.tryParse(parts[0]) ?? 0, int.tryParse(parts[1]) ?? 0);
    return '$date, ${DateFormat('h:mm a').format(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final clinic = visit.clinicName ?? context.tr('your clinic');
    final what = visit.kind == ClinicVisitKind.childImmunization
        ? context.tr('Baby’s clinic visit')
        : context.tr('Next clinic visit');
    final when = _when(context);
    return Semantics(
      container: true,
      label: '$what: $when at $clinic',
      child: ExcludeSemantics(
        child: Container(
          key: const ValueKey('home-next-clinic-visit'),
          padding: const EdgeInsets.all(DawaSpacing.sm),
          decoration: BoxDecoration(
            color: DawaColors.surface,
            borderRadius: BorderRadius.circular(DawaRadii.large),
            border: Border.all(color: DawaColors.softGreen, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: DawaColors.softGreen,
                  borderRadius: BorderRadius.circular(DawaRadii.medium),
                ),
                child: Icon(
                  visit.kind == ClinicVisitKind.childImmunization
                      ? Icons.child_care_rounded
                      : Icons.local_hospital_outlined,
                  color: DawaColors.greenDark,
                ),
              ),
              const SizedBox(width: DawaSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(what,
                        style: context.dawaCaption.copyWith(
                            color: DawaColors.greenDark, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(when, style: context.dawaSectionTitle.copyWith(fontSize: 16)),
                    const SizedBox(height: 2),
                    Text('${context.tr('at')} $clinic',
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: context.dawaCaption),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
