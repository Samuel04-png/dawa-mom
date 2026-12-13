import '/localization/dawa_localized_material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '/design_system/dawa_design_tokens.dart';
import '/features/child_health/domain/child_age.dart';
import '/features/child_health/domain/child_health_id.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/child_vaccine_card.dart';
import 'baby_theme.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _d(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
String _n(double? v, String unit) => v == null ? 'Not recorded' : '${v.toStringAsFixed(v % 1 == 0 ? 0 : 1)} $unit';

/// The mother's view of her child's health book: the same record the clinic
/// keeps, in friendly words. Read only; the clinic updates it.
class DawaBabyHealthBookPage extends StatelessWidget {
  const DawaBabyHealthBookPage({
    super.key,
    required this.child,
    required this.vaccines,
    required this.supplements,
    required this.measurements,
    required this.today,
  });

  final ChildProfile child;
  final ChildVaccineCard vaccines;
  final ChildVaccineCard supplements;
  final List<GrowthMeasurement> measurements;
  final DateTime today;

  /// Opens with a rising fade; instant when animations are reduced.
  static Future<void> open(BuildContext context, DawaBabyHealthBookPage page) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: still ? Duration.zero : const Duration(milliseconds: 380),
      reverseTransitionDuration: still ? Duration.zero : const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, c) {
        final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(curved),
            child: c,
          ),
        );
      },
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final grown = measurements.where((m) => !m.isVoided).toList()
      ..sort((a, b) => b.measuredOn.compareTo(a.measuredOn));
    return Scaffold(
      key: const ValueKey('baby-health-book'),
      backgroundColor: p.sky,
      appBar: AppBar(
        backgroundColor: p.sky,
        foregroundColor: p.ink,
        elevation: 0,
        title: Text(context.tr('Health book')),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _Cover(child: child, today: today, vaccines: vaccines),
            const SizedBox(height: 16),
            _Page(
              icon: Icons.child_friendly_rounded,
              title: 'When ${child.name} was born',
              child: Column(children: [
                _Line('Date of birth', _d(child.dateOfBirth)),
                _Line('Birth weight', _n(child.birthWeightKg, 'kg')),
                _Line('Birth length', _n(child.birthLengthCm, 'cm')),
                if (child.placeOfBirth?.trim().isNotEmpty == true) _Line('Born at', child.placeOfBirth!),
              ]),
            ),
            const SizedBox(height: 16),
            _Page(
              icon: Icons.vaccines_rounded,
              title: 'Vaccines',
              subtitle: '${vaccines.givenCount} of ${vaccines.doses.length} given',
              child: _Doses(card: vaccines),
            ),
            if (!supplements.isEmpty) ...[
              const SizedBox(height: 16),
              _Page(
                icon: Icons.medication_liquid_rounded,
                title: 'Vitamin A and deworming',
                child: _Doses(card: supplements),
              ),
            ],
            const SizedBox(height: 16),
            _Page(
              icon: Icons.monitor_weight_rounded,
              title: 'Weight and height',
              child: grown.isEmpty
                  ? Text(context.tr('The nurse will weigh and measure your baby at the next visit.'),
                      style: context.dawaBody.copyWith(color: p.inkSoft))
                  : Column(children: [
                      for (final m in grown.take(8))
                        _Line(_d(m.measuredOn), [
                          if (m.weightKg != null) _n(m.weightKg, 'kg'),
                          if (m.lengthHeightCm != null) _n(m.lengthHeightCm, 'cm'),
                          if (m.muacCm != null) 'arm ${_n(m.muacCm, 'cm')}',
                        ].join(' · ')),
                    ]),
            ),
            const SizedBox(height: 16),
            Text(
              context.tr('The clinic keeps this book up to date. Bring your printed card or this phone to every visit.'),
              textAlign: TextAlign.center,
              style: context.dawaCaption.copyWith(color: p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.child, required this.today, required this.vaccines});
  final ChildProfile child;
  final DateTime today;
  final ChildVaccineCard vaccines;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final id = child.childHealthId;
    final due = vaccines.overdue.length + vaccines.dueToday.length;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(BabyRadii.hero),
        gradient: LinearGradient(colors: [p.sunSoft, p.apricotSoft], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: BabyShadows.soft,
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('HEALTH BOOK'),
                style: context.dawaCaption.copyWith(color: p.apricot, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(child.name,
                key: const ValueKey('book-child-name'),
                style: context.dawaTitle.copyWith(color: p.ink, fontSize: 26, height: 1.1)),
            const SizedBox(height: 4),
            Text(ChildAge.label(child.dateOfBirth, today), style: context.dawaBody.copyWith(color: p.inkSoft)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(999)),
              child: Text(
                due > 0
                    ? context.tr(due == 1 ? '1 vaccine due now' : '$due vaccines due now')
                    : context.tr(vaccines.isComplete ? 'All vaccines done' : 'Up to date'),
                style: context.dawaCaption.copyWith(color: due > 0 ? p.apricot : p.leaf, fontWeight: FontWeight.w700),
              ),
            ),
          ]),
        ),
        if (ChildHealthId.isValid(id)) ...[
          const SizedBox(width: 12),
          Container(
            key: const ValueKey('book-qr'),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              QrImageView(data: ChildHealthId.qrPayload(id!), size: 88, padding: EdgeInsets.zero),
              const SizedBox(height: 4),
              // The tile stays white in dark mode (so the QR scans), so its ink must too.
              Text(id, style: context.dawaCaption.copyWith(fontWeight: FontWeight.w700, color: BabyPalette.light.ink, fontSize: 11)),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.icon, required this.title, required this.child, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return BabyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(icon, color: p.apricot),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(context.tr(title), style: context.dawaSectionTitle.copyWith(color: p.ink)),
            ),
          ),
          if (subtitle != null) Text(context.tr(subtitle!), style: context.dawaCaption.copyWith(color: p.inkSoft)),
        ]),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(context.tr(label), style: context.dawaBody.copyWith(color: p.inkSoft))),
        const SizedBox(width: 12),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.end, style: context.dawaBody.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

class _Doses extends StatelessWidget {
  const _Doses({required this.card});
  final ChildVaccineCard card;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final group in card.groups) ...[
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(context.tr(vaccineVisitLabel(group.ageInDays)),
              style: context.dawaCaption.copyWith(color: p.apricot, fontWeight: FontWeight.w700)),
        ),
        for (final dose in group.doses)
          Padding(
            key: ValueKey('book-dose-${dose.entry.vaccineCode}-${dose.entry.doseNumber}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              dose.status == VaccineDoseStatus.given
                  ? DrawnCheck(size: 22, color: p.leaf)
                  : Icon(
                      dose.status == VaccineDoseStatus.overdue || dose.status == VaccineDoseStatus.dueToday
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 22,
                      color: dose.status == VaccineDoseStatus.upcoming ? p.inkSoft : p.apricot,
                    ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(dose.entry.doseLabel.isEmpty ? dose.entry.vaccineName : dose.entry.doseLabel,
                      style: context.dawaBody.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
                  Text(
                    dose.record != null
                        ? [
                            '${context.tr('Given')} ${_d(dose.record!.dateGiven)}',
                            if (dose.record!.facilityName?.trim().isNotEmpty == true) dose.record!.facilityName!,
                          ].join(' · ')
                        : dose.status == VaccineDoseStatus.windowPassed
                        ? context.tr(windowPassedLabel(dose.entry))
                        : '${context.tr(switch (dose.status) {
                            VaccineDoseStatus.overdue => 'Late, was due',
                            VaccineDoseStatus.dueToday => 'Due now, from',
                            VaccineDoseStatus.missed => 'Missed round,',
                            VaccineDoseStatus.windowPassed => 'Ask the clinic, was due',
                            _ => 'Due',
                          })} ${_d(dose.dueDate)}',
                    style: context.dawaCaption.copyWith(color: p.inkSoft),
                  ),
                ]),
              ),
            ]),
          ),
      ],
    ]);
  }
}
