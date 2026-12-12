import '/localization/dawa_localized_material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '/components/booking_bottom_sheet/booking_bottom_sheet_widget.dart';
import '/design_system/dawa_components.dart';
import '/features/appointments/domain/appointment.dart';
import '/features/appointments/presentation/dawa_booking_success_dialog.dart';
import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_page_scaffold.dart';
import '/features/child_health/data/child_health_repository.dart';
import '/features/child_health/domain/catch_up_plan.dart';
import '/features/child_health/domain/child_age.dart';
import '/features/child_health/domain/child_health_id.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/child_vaccine_card.dart';
import '/features/child_health/presentation/child_health_card_pdf.dart';
import '/features/child_health/presentation/dawa_child_growth_section.dart';
import '/features/child_health/presentation/dawa_record_birth_sheet.dart';
import '/features/learning/presentation/dawa_baby_care_pages.dart';
import 'baby_dates.dart';
import 'dawa_baby_month_guide.dart';

/// Track's read-only baby view: the vaccination card and growth chart recorded
/// by the clinic. The mother can only add or correct birth details here.
class DawaBabyOverview extends StatefulWidget {
  const DawaBabyOverview({
    super.key,
    required this.snapshot,
    this.repository,
    this.initialChildId,
    this.today,
  });

  final ChildHealthSnapshot snapshot;
  final ChildHealthRepository? repository;
  final String? initialChildId;

  /// Injected in tests so due/overdue copy is deterministic.
  final DateTime? today;

  @override
  State<DawaBabyOverview> createState() => _DawaBabyOverviewState();
}

class _DawaBabyOverviewState extends State<DawaBabyOverview> {
  String? _selectedId;

  DateTime get _today {
    final now = widget.today ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _addChild() async {
    await showDawaRecordBirthSheet(context, repository: widget.repository);
  }

  /// Books a clinic visit for the next doses through the existing booking
  /// sheet, then links the appointment to this child.
  Future<void> _bookVisit(
    ChildProfile child,
    ChildVaccineCard vaccines,
    ChildVaccineCard supplements,
  ) async {
    final next = vaccines.next ?? supplements.next;
    final doses = [
      for (final dose in vaccines.nextVisit) dose.entry.doseLabel,
      for (final dose in supplements.nextVisit)
        if (next != null && !dose.dueDate.isAfter(next.dueDate.add(const Duration(days: 30))))
          dose.entry.doseLabel,
    ];
    final reason = doses.isEmpty
        ? 'Child health visit for ${child.name}'
        : 'Child health visit for ${child.name}: ${doses.join(', ')}';
    final result = await showModalBottomSheet<AppointmentBookingResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BookingBottomSheetWidget(
        appointmentType: 'child_immunization',
        initialReason: reason,
      ),
    );
    if (result == null || !mounted) return;
    try {
      await (widget.repository ?? ChildHealthRepository()).linkVisit(
        appointmentId: result.appointment.id,
        childId: child.id,
      );
    } catch (_) {
      // The visit is booked either way; only the baby-card link is missing.
    }
    if (!mounted) return;
    await showDawaBookingSuccessDialog(context, result.appointment, result: result);
  }

  Future<void> _shareCard(ChildHealthSnapshot snapshot, ChildProfile child) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = context.tr('The card could not be prepared. Please try again.');
    try {
      final bytes = await buildChildHealthCardPdf(
        ChildHealthCardPdfData(
          childName: child.name,
          sex: child.sex,
          dateOfBirth: child.dateOfBirth,
          childHealthId: child.childHealthId,
          birthWeightKg: child.birthWeightKg,
          birthLengthCm: child.birthLengthCm,
          placeOfBirth: child.placeOfBirth,
          card: ChildVaccineCard.build(
            child: child,
            schedule: snapshot.schedule,
            records: snapshot.immunizations,
            today: _today,
            categories: ChildScheduleCategory.values.toSet(),
            overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays,
          ),
          measurements: [
            for (final m in snapshot.measurementsFor(child))
              (on: m.measuredOn, weightKg: m.weightKg, lengthCm: m.lengthHeightCm, muacCm: m.muacCm),
          ],
          generatedOn: _today,
          generatedFrom: 'DawaMom',
        ),
        ChildHealthCardFonts(
          regular: await rootBundle.load('assets/fonts/Poppins-Regular.ttf'),
          bold: await rootBundle.load('assets/fonts/Poppins-SemiBold.ttf'),
        ),
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'child-health-card-${child.name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-')}.pdf',
      );
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _editChild(ChildProfile child) async {
    await showDawaRecordBirthSheet(
      context,
      repository: widget.repository,
      editing: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    if (!snapshot.hasChildren) return _BabyEmptyState(onAdd: _addChild);

    // Active children first (youngest first), then any older than five whose
    // records stay readable.
    final children = [...snapshot.children]..sort((a, b) {
        final active = (b.isActiveOn(_today) ? 1 : 0)
            .compareTo(a.isActiveOn(_today) ? 1 : 0);
        return active != 0 ? active : b.dateOfBirth.compareTo(a.dateOfBirth);
      });
    final child = snapshot.byId(_selectedId ?? widget.initialChildId) ??
        children.first;
    final card = snapshot.vaccineCardFor(child, _today);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your baby', style: context.dawaTitle),
        const SizedBox(height: DawaSpacing.xxs),
        Text(
          'Vaccines and growth recorded by your clinic.',
          style: context.dawaBody,
        ),
        if (snapshot.cachedAt != null) ...[
          const SizedBox(height: DawaSpacing.sm),
          _NoticeRow(
            key: const ValueKey('baby-offline-copy'),
            icon: Icons.cloud_off_rounded,
            color: DawaColors.muted,
            title: 'Saved on this phone',
            message:
                '${context.tr('Updated')} ${_ago(context, snapshot.cachedAt!)}. ${context.tr('Connect to the internet to see new records from your clinic.')}',
          ),
        ],
        if (children.length > 1) ...[
          const SizedBox(height: DawaSpacing.sm),
          _ChildSwitcher(
            children: children,
            selectedId: child.id,
            onSelected: (id) => setState(() => _selectedId = id),
          ),
        ],
        const SizedBox(height: DawaSpacing.md),
        _BabySummaryCard(
          child: child,
          card: card,
          today: _today,
          upcomingVisit: snapshot.upcomingVisitFor(child, _today),
          missedVisit: snapshot.missedVisitFor(child, _today),
          onBookVisit: () => _bookVisit(
            child,
            card,
            snapshot.supplementCardFor(child, _today),
          ),
        ),
        if (ChildHealthId.isValid(child.childHealthId)) ...[
          const SizedBox(height: DawaSpacing.sm),
          _ChildHealthIdCard(id: child.childHealthId!, name: child.name),
        ],
        const SizedBox(height: DawaSpacing.lg),
        DawaSectionHeader(
          title: 'Vaccination card',
          subtitle: card.isComplete
              ? 'All routine vaccines recorded'
              : '${card.givenCount} of ${card.doses.length} recorded by your clinic',
        ),
        const SizedBox(height: DawaSpacing.sm),
        _VaccineCardList(card: card),
        const SizedBox(height: DawaSpacing.lg),
        _SupplementSection(
          card: snapshot.supplementCardFor(child, _today),
          ageDays: _today.difference(child.dateOfBirth).inDays,
        ),
        const SizedBox(height: DawaSpacing.lg),
        DawaChildGrowthSection(
          child: child,
          measurements: snapshot.measurementsFor(child),
          today: _today,
        ),
        const SizedBox(height: DawaSpacing.lg),
        DawaBabyMonthGuide(child: child, today: _today),
        const SizedBox(height: DawaSpacing.lg),
        const DawaSectionHeader(
          title: 'Caring for your baby',
          subtitle: 'Short guides you can read any time',
        ),
        const SizedBox(height: DawaSpacing.sm),
        const DawaBabyCareGuideList(),
        const SizedBox(height: DawaSpacing.lg),
        DawaCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (child.enteredByMother)
                DawaActionRow(
                  key: const ValueKey('baby-edit-birth'),
                  icon: Icons.edit_note_rounded,
                  color: DawaColors.orange,
                  title: 'Birth details',
                  subtitle: 'Correct the name, date or birth weight you entered',
                  onTap: () => _editChild(child),
                ),
              if (child.enteredByMother) Divider(height: 1, color: DawaColors.line),
              DawaActionRow(
                key: const ValueKey('baby-share-card'),
                icon: Icons.picture_as_pdf_outlined,
                color: DawaColors.greenDark,
                title: 'Share health card',
                subtitle: 'A PDF of vaccines and growth to print or send',
                onTap: () => _shareCard(snapshot, child),
              ),
              Divider(height: 1, color: DawaColors.line),
              DawaActionRow(
                key: const ValueKey('baby-add-child'),
                icon: Icons.person_add_alt_1_rounded,
                color: DawaColors.orange,
                title: 'Add another child',
                subtitle: 'Follow each child under five on one card',
                onTap: _addChild,
              ),
              Divider(height: 1, color: DawaColors.line),
              DawaActionRow(
                icon: Icons.calendar_month_rounded,
                color: DawaColors.greenDark,
                title: 'Book a clinic visit',
                subtitle: 'Vaccines and growth checks are recorded at the clinic',
                onTap: () => context.go('/care'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChildSwitcher extends StatelessWidget {
  const _ChildSwitcher({
    required this.children,
    required this.selectedId,
    required this.onSelected,
  });

  final List<ChildProfile> children;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView.separated(
          key: const ValueKey('baby-child-switcher'),
          scrollDirection: Axis.horizontal,
          itemCount: children.length,
          separatorBuilder: (_, __) => const SizedBox(width: DawaSpacing.xs),
          itemBuilder: (context, index) {
            final child = children[index];
            return ChoiceChip(
              key: ValueKey('baby-child-${child.id}'),
              avatar: Icon(
                Icons.child_care_rounded,
                size: 18,
                color: child.id == selectedId
                    ? DawaColors.orange
                    : DawaColors.muted,
              ),
              label: Text(child.name),
              selected: child.id == selectedId,
              onSelected: (_) => onSelected(child.id),
            );
          },
        ),
      );
}

class _BabySummaryCard extends StatelessWidget {
  const _BabySummaryCard({
    required this.child,
    required this.card,
    required this.today,
    required this.onBookVisit,
    this.upcomingVisit,
    this.missedVisit,
  });

  final ChildProfile child;
  final ChildVaccineCard card;
  final DateTime today;
  final VoidCallback onBookVisit;
  final ChildVisit? upcomingVisit;
  final ChildVisit? missedVisit;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final active = child.isActiveOn(today);
    final born = localizations.babyDate(child.dateOfBirth);
    final weight = child.birthWeightKg == null
        ? null
        : '${child.birthWeightKg!.toStringAsFixed(1)} kg';
    return DawaCard(
      key: const ValueKey('baby-summary-card'),
      featured: true,
      showPattern: true,
      color: DawaColors.softOrange,
      borderColor: DawaColors.orange.withValues(alpha: .22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name.toUpperCase(),
                      style: context.dawaCaption.copyWith(
                        color: DawaColors.orange,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .4,
                      ),
                    ),
                    const SizedBox(height: DawaSpacing.xxs),
                    Text(
                      active
                          ? '${ChildAge.label(child.dateOfBirth, today)} old'
                          : 'Five years and older',
                      style: context.dawaTitle,
                    ),
                    const SizedBox(height: DawaSpacing.xxs),
                    Text(
                      weight == null ? 'Born $born' : 'Born $born · $weight',
                      style: context.dawaCaption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DawaSpacing.xs),
              ExcludeSemantics(
                child: Image.asset(
                  DawaArtwork.motherBabyLine,
                  width: 92,
                  height: 82,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => DawaIconBadge(
                    icon: Icons.child_care_rounded,
                    color: DawaColors.orange,
                    size: 56,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: DawaSpacing.md),
          _NextDoseBlock(card: card),
          if (active) ...[
            const SizedBox(height: DawaSpacing.sm),
            if (upcomingVisit != null)
              _NoticeRow(
                key: const ValueKey('baby-visit-booked'),
                icon: Icons.event_available_rounded,
                color: DawaColors.greenDark,
                title: 'Clinic visit booked',
                message: localizations.babyDate(upcomingVisit!.date),
              )
            else ...[
              if (missedVisit != null) ...[
                _NoticeRow(
                  key: const ValueKey('baby-visit-missed'),
                  icon: Icons.event_busy_rounded,
                  color: DawaColors.warning,
                  title: 'Visit not recorded',
                  message:
                      '${context.tr('Your visit on')} ${localizations.babyDate(missedVisit!.date)} ${context.tr('was missed. You can book again.')}',
                ),
                const SizedBox(height: DawaSpacing.xs),
              ],
              DawaCompactButton(
                key: const ValueKey('baby-book-visit'),
                label: missedVisit != null ? 'Book again' : 'Book a clinic visit',
                icon: Icons.calendar_month_rounded,
                filled: true,
                onPressed: onBookVisit,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _NextDoseBlock extends StatelessWidget {
  const _NextDoseBlock({required this.card});

  final ChildVaccineCard card;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    if (card.isEmpty) {
      return _NoticeRow(
        icon: Icons.vaccines_outlined,
        color: DawaColors.muted,
        title: 'Vaccine schedule unavailable',
        message: 'Pull down to refresh, or ask your clinic for the card.',
      );
    }
    if (card.isComplete) {
      return _NoticeRow(
        key: const ValueKey('baby-schedule-complete'),
        icon: Icons.verified_rounded,
        color: DawaColors.healthGreen,
        title: 'Schedule complete',
        message:
            'All routine vaccines are recorded. Keep going to growth checks at your clinic.',
      );
    }
    final plan = CatchUpPlan.of(card);
    String names(List<VaccineDoseView> doses) =>
        doses.map((dose) => dose.entry.doseLabel).join(', ');
    if (plan.standing == ImmunisationStanding.catchingUp) {
      return _NoticeRow(
        key: const ValueKey('baby-overdue-notice'),
        icon: Icons.update_rounded,
        color: DawaColors.warning,
        title: 'Time for a catch-up visit',
        message: [
          '${context.tr('It is not too late. At one visit your baby can get')} ${names(plan.giveToday)}.',
          context.tr('Take your baby’s card to the clinic.'),
        ].join(' '),
      );
    }
    final next = card.next!;
    final dueNow = next.status == VaccineDoseStatus.dueToday ||
        next.status == VaccineDoseStatus.overdue;
    final visit = card.nextVisit;
    final days = next.dueDate.difference(card.today).inDays;
    final when = days == 1
        ? context.tr('tomorrow')
        : '${context.tr('in')} $days ${context.tr('days')}';
    final count = visit.length == 1
        ? context.tr('1 vaccine')
        : '${visit.length} ${context.tr('vaccines')}';
    return _NoticeRow(
      key: const ValueKey('baby-next-visit'),
      icon: Icons.vaccines_rounded,
      color: DawaColors.primary,
      title: dueNow
          ? (next.dueDate == card.today
              ? 'Vaccines due today'
              : 'Vaccines due now')
          : '${context.tr('Next clinic visit')}: ${context.tr(vaccineVisitLabel(next.entry.ageInDays))} · $count · $when',
      message: dueNow
          ? names(visit)
          : '${localizations.babyDate(next.dueDate)} · ${names(visit)}',
    );
  }
}

/// "2 hours ago", "yesterday", "3 days ago".
String _ago(BuildContext context, DateTime at) {
  final diff = DateTime.now().difference(at);
  if (diff.inMinutes < 2) return context.tr('just now');
  if (diff.inHours < 1) return '${diff.inMinutes} ${context.tr('minutes ago')}';
  if (diff.inHours < 24) {
    return diff.inHours == 1
        ? context.tr('1 hour ago')
        : '${diff.inHours} ${context.tr('hours ago')}';
  }
  if (diff.inDays == 1) return context.tr('yesterday');
  return '${diff.inDays} ${context.tr('days ago')}';
}

/// What each vaccine protects against, in plain words.
String? vaccineProtects(String code) => switch (code.toUpperCase()) {
      'BCG' => 'Protects against TB',
      'OPV' || 'IPV' => 'Protects against polio',
      'PENTA' || 'DPT' =>
        'Protects against whooping cough, tetanus, diphtheria, hepatitis B and Hib',
      'PCV' => 'Protects against pneumonia and meningitis',
      'ROTA' => 'Protects against severe diarrhoea',
      'MR' || 'MEASLES' => 'Protects against measles and rubella',
      'HPV' => 'Protects against cervical cancer',
      'YF' => 'Protects against yellow fever',
      'TCV' || 'TYPHOID' => 'Protects against typhoid',
      'MALARIA' || 'RTSS' || 'R21' => 'Helps protect against malaria',
      _ => null,
    };

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(DawaSpacing.sm),
        decoration: BoxDecoration(
          color: DawaColors.surface,
          borderRadius: BorderRadius.circular(DawaRadii.small),
          border: Border.all(color: color.withValues(alpha: .25)),
        ),
        child: Row(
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
                  Text(message, style: context.dawaCaption),
                ],
              ),
            ),
          ],
        ),
      );
}

class _VaccineCardList extends StatelessWidget {
  const _VaccineCardList({required this.card, this.groups, this.listKey});

  final ChildVaccineCard card;

  /// A subset of [ChildVaccineCard.groups] to show; all groups when null.
  final List<VaccineAgeGroup>? groups;
  final Key? listKey;

  @override
  Widget build(BuildContext context) {
    if (card.isEmpty) {
      return const DawaEmptyState(
        icon: Icons.vaccines_outlined,
        title: 'No vaccine schedule yet',
        message: 'Check your connection, then pull down to refresh.',
      );
    }
    final localizations = MaterialLocalizations.of(context);
    // Only the next visit to come is opened dose by dose; finished, late and
    // later visits stay on one line so the card is short on a phone.
    final all = groups ?? card.groups;
    final open = all.where((g) => !_settled(g) && !_late(g)).firstOrNull;
    String labels(VaccineAgeGroup g, VaccineDoseStatus status) => g.doses
        .where((d) => d.status == status)
        .map((d) => d.entry.doseLabel)
        .join(' · ');
    // One folded line: what is still to catch up, and (calmly) any dose that
    // is no longer given at this age, so it never reads as "not done yet".
    String folded(VaccineAgeGroup g) {
      final late = labels(g, VaccineDoseStatus.overdue);
      final closed = labels(g, VaccineDoseStatus.windowPassed);
      if (late.isEmpty && closed.isEmpty) {
        return g.doses.map((d) => d.entry.doseLabel).join(' · ');
      }
      return [
        if (late.isNotEmpty) '${context.tr('Not recorded yet')}: $late',
        if (late.isEmpty && labels(g, VaccineDoseStatus.given).isNotEmpty)
          '${context.tr('Given')}: ${labels(g, VaccineDoseStatus.given)}',
        if (closed.isNotEmpty)
          '$closed: ${context.tr('no longer given at this age')}',
      ].join('\n');
    }
    return Column(
      key: listKey ?? const ValueKey('baby-vaccine-card'),
      children: [
        for (final group in all) ...[
          DawaCard(
            padding: const EdgeInsets.fromLTRB(
              DawaSpacing.md,
              DawaSpacing.sm,
              DawaSpacing.md,
              DawaSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _VisitHeader(group: group, localizations: localizations),
                const SizedBox(height: DawaSpacing.xxs),
                if (!group.allGiven && !identical(group, open))
                  Padding(
                    padding: const EdgeInsets.only(bottom: DawaSpacing.xs),
                    child: Text(
                      folded(group),
                      style: context.dawaCaption.copyWith(
                        color: _late(group) ? DawaColors.warning : null,
                      ),
                    ),
                  )
                else if (group.allGiven)
                  Padding(
                    padding: const EdgeInsets.only(bottom: DawaSpacing.xs),
                    child: Text(
                      group.doses.map((d) => d.entry.doseLabel).join(' · '),
                      style: context.dawaCaption,
                    ),
                  )
                else
                  for (var i = 0; i < group.doses.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: DawaColors.line),
                    _DoseRow(dose: group.doses[i], today: card.today),
                  ],
              ],
            ),
          ),
          const SizedBox(height: DawaSpacing.xs),
        ],
      ],
    );
  }
}

/// A visit with a dose that can still be caught up. A dose whose window has
/// closed is not late: it is no longer given, so it never asks for action.
bool _late(VaccineAgeGroup group) =>
    group.doses.any((d) => d.status == VaccineDoseStatus.overdue);

/// Every dose given or no longer given at this age.
bool _settled(VaccineAgeGroup group) => group.doses.every((d) =>
    d.status == VaccineDoseStatus.given ||
    d.status == VaccineDoseStatus.windowPassed);

class _DoseRow extends StatelessWidget {
  const _DoseRow({required this.dose, required this.today});

  final VaccineDoseView dose;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final record = dose.record;
    final (IconData icon, Color color, String status) = switch (dose.status) {
      VaccineDoseStatus.given => (
          Icons.check_circle_rounded,
          DawaColors.healthGreen,
          'Given',
        ),
      VaccineDoseStatus.overdue => (
          Icons.update_rounded,
          DawaColors.warning,
          'Catch up',
        ),
      VaccineDoseStatus.dueToday => (
          Icons.today_rounded,
          DawaColors.primary,
          dose.dueDate == today ? 'Due today' : 'Due',
        ),
      VaccineDoseStatus.upcoming => (
          Icons.radio_button_unchecked_rounded,
          DawaColors.muted,
          'Upcoming',
        ),
      VaccineDoseStatus.missed => (
          Icons.remove_circle_outline_rounded,
          DawaColors.muted,
          'Not recorded',
        ),
      VaccineDoseStatus.windowPassed => (
          Icons.help_outline_rounded,
          DawaColors.muted,
          'Ask your clinic',
        ),
    };
    final detail = record != null
        ? [
            localizations.babyDate(record.dateGiven),
            if (record.facilityName != null) record.facilityName!,
          ].join(' · ')
        : dose.status == VaccineDoseStatus.windowPassed
            ? context.tr(dose.entry.ageInDays == 0 && dose.entry.vaccineCode != 'BCG'
                ? 'Birth dose window passed. Ask your clinic.'
                : 'Usual age has passed. Ask your clinic.')
            : dose.status == VaccineDoseStatus.overdue ||
                dose.status == VaccineDoseStatus.missed
            ? '${context.tr('Was due')} ${localizations.babyDate(dose.dueDate)}'
            : context.tr(vaccineProtects(dose.entry.vaccineCode) ?? dose.entry.vaccineName);
    return Semantics(
      container: true,
      label: '${dose.entry.doseLabel}. $status. $detail',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: DawaSpacing.xs),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: DawaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dose.entry.doseLabel,
                    style: context.dawaBody.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(detail, style: context.dawaCaption),
                ],
              ),
            ),
            const SizedBox(width: DawaSpacing.xs),
            DawaStatusPill(label: status, icon: icon, color: color),
          ],
        ),
      ),
    );
  }
}

class _BabyEmptyState extends StatelessWidget {
  const _BabyEmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => DawaCard(
        key: const ValueKey('baby-empty-state'),
        featured: true,
        showPattern: true,
        color: DawaColors.softOrange,
        borderColor: DawaColors.orange.withValues(alpha: .2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'YOUR BABY',
                    style: context.dawaCaption.copyWith(
                      color: DawaColors.orange,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: DawaSpacing.xxs),
                  Text('Has your baby arrived?', style: context.dawaTitle),
                  const SizedBox(height: DawaSpacing.xs),
                  Text(
                    'Add your baby’s birth details to start the vaccination card and growth chart.',
                    style: context.dawaCaption,
                  ),
                  const SizedBox(height: DawaSpacing.sm),
                  DawaCompactButton(
                    key: const ValueKey('baby-add-first-child'),
                    label: 'Add baby’s details',
                    icon: Icons.arrow_forward_rounded,
                    filled: true,
                    onPressed: onAdd,
                  ),
                ],
              ),
            ),
            const SizedBox(width: DawaSpacing.xs),
            ExcludeSemantics(
              child: Image.asset(
                DawaArtwork.motherBabyLine,
                width: 100,
                height: 110,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => DawaIconBadge(
                  icon: Icons.child_care_rounded,
                  color: DawaColors.orange,
                  size: 56,
                ),
              ),
            ),
          ],
        ),
      );
}

/// Vitamin A and deworming rounds. Only past rounds and the next one are
/// listed, so a newborn's card does not fill with rounds years away.
class _SupplementSection extends StatelessWidget {
  const _SupplementSection({required this.card, required this.ageDays});

  final ChildVaccineCard card;
  final int ageDays;

  @override
  Widget build(BuildContext context) {
    if (card.isEmpty) return const SizedBox.shrink();
    final groups = card.groups;
    final shown = <VaccineAgeGroup>[];
    for (final group in groups) {
      shown.add(group);
      if (group.ageInDays > ageDays) break;
    }
    final next = card.next;
    final localizations = MaterialLocalizations.of(context);
    return Column(
      key: const ValueKey('baby-supplements'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DawaSectionHeader(
          title: 'Vitamin A and deworming',
          subtitle: next == null
              ? 'Every 6 months until age 5'
              : 'Next round ${localizations.babyDate(next.dueDate)}',
        ),
        const SizedBox(height: DawaSpacing.sm),
        _VaccineCardList(
          card: card,
          groups: shown,
          listKey: const ValueKey('baby-supplement-card'),
        ),
      ],
    );
  }
}

/// The child's QR code. It encodes only the opaque Child Health ID, so a
/// health worker can open the right card without typing names or dates.
class _ChildHealthIdCard extends StatelessWidget {
  const _ChildHealthIdCard({required this.id, required this.name});

  final String id;
  final String name;

  Future<void> _enlarge(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (_) => DawaBottomSheetFrame(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: context.dawaTitle),
              const SizedBox(height: DawaSpacing.xxs),
              Text('Show this to your health worker', style: context.dawaCaption),
              const SizedBox(height: DawaSpacing.md),
              Container(
                padding: const EdgeInsets.all(DawaSpacing.sm),
                color: Colors.white,
                child: QrImageView(
                  data: ChildHealthId.qrPayload(id),
                  size: 240,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: DawaSpacing.sm),
              SelectableText(id, style: context.dawaTitle.copyWith(letterSpacing: 1.5)),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => DawaCard(
        key: const ValueKey('baby-child-health-id'),
        onTap: () => _enlarge(context),
        semanticLabel: 'Child Health ID $id. Tap to show the QR code larger.',
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(DawaRadii.small),
              ),
              child: QrImageView(
                data: ChildHealthId.qrPayload(id),
                size: 76,
                padding: EdgeInsets.zero,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(width: DawaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Child Health ID', style: context.dawaCaption),
                  const SizedBox(height: 2),
                  Text(id, style: context.dawaSectionTitle.copyWith(letterSpacing: 1.2)),
                  const SizedBox(height: 2),
                  Text(
                    'Show this at the clinic so your health worker opens the right card.',
                    style: context.dawaCaption,
                  ),
                ],
              ),
            ),
            Icon(Icons.zoom_out_map_rounded, color: DawaColors.muted, size: 20),
          ],
        ),
      );
}

/// A visit on the passport. A finished visit gets a stamp.
class _VisitHeader extends StatelessWidget {
  const _VisitHeader({required this.group, required this.localizations});

  final VaccineAgeGroup group;
  final MaterialLocalizations localizations;

  @override
  Widget build(BuildContext context) {
    final given = [
      for (final dose in group.doses)
        if (dose.record != null) dose.record!.dateGiven,
    ]..sort();
    final done = group.allGiven;
    return Row(
      children: [
        if (done) ...[
          Container(
            key: ValueKey('baby-visit-stamp-${group.ageInDays}'),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: DawaColors.healthGreen.withValues(alpha: .12),
              border: Border.all(color: DawaColors.healthGreen, width: 2),
            ),
            child: Icon(Icons.check_rounded, color: DawaColors.healthGreen),
          ),
          const SizedBox(width: DawaSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vaccineVisitLabel(group.ageInDays), style: context.dawaSectionTitle),
              if (done && given.isNotEmpty)
                Text(
                  '${context.tr('Done')} ${localizations.babyDate(given.last)}',
                  style: context.dawaCaption.copyWith(color: DawaColors.healthGreen),
                ),
            ],
          ),
        ),
        if (!done)
          Text(
            localizations.babyDate(group.doses.first.dueDate),
            style: context.dawaCaption,
          ),
      ],
    );
  }
}
