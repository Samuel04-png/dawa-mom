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
import '/features/child_health/domain/child_age.dart';
import '/features/child_health/domain/child_health_id.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/child_vaccine_card.dart';
import '/features/child_health/presentation/child_health_card_pdf.dart';
import '/features/child_health/presentation/dawa_child_growth_section.dart';
import '/features/child_health/presentation/dawa_record_birth_sheet.dart';
import '/features/learning/presentation/dawa_baby_care_pages.dart';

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
    final born = localizations.formatMediumDate(child.dateOfBirth);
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
                message: localizations.formatMediumDate(upcomingVisit!.date),
              )
            else ...[
              if (missedVisit != null) ...[
                _NoticeRow(
                  key: const ValueKey('baby-visit-missed'),
                  icon: Icons.event_busy_rounded,
                  color: DawaColors.warning,
                  title: 'Visit not recorded',
                  message:
                      '${context.tr('Your visit on')} ${localizations.formatMediumDate(missedVisit!.date)} ${context.tr('was missed. You can book again.')}',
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
    final overdue = card.overdue;
    if (overdue.isNotEmpty) {
      return _NoticeRow(
        key: const ValueKey('baby-overdue-notice'),
        icon: Icons.event_busy_rounded,
        color: DawaColors.warning,
        title: overdue.length == 1
            ? '1 vaccine is past its date'
            : '${overdue.length} vaccines are past their date',
        message:
            'It is not too late. Visit your clinic when you can and take your baby’s card.',
      );
    }
    final visit = card.nextVisit;
    final next = card.next!;
    final dueToday = next.status == VaccineDoseStatus.dueToday;
    return _NoticeRow(
      key: const ValueKey('baby-next-visit'),
      icon: Icons.vaccines_rounded,
      color: DawaColors.primary,
      title: dueToday
          ? (next.dueDate == card.today
              ? 'Vaccines due today'
              : 'Vaccines due now')
          : 'Next vaccines · ${localizations.formatMediumDate(next.dueDate)}',
      message: visit.map((dose) => dose.entry.doseLabel).join(', '),
    );
  }
}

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
    return Column(
      key: listKey ?? const ValueKey('baby-vaccine-card'),
      children: [
        for (final group in groups ?? card.groups) ...[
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        vaccineVisitLabel(group.ageInDays),
                        style: context.dawaSectionTitle,
                      ),
                    ),
                    Text(
                      localizations.formatMediumDate(group.doses.first.dueDate),
                      style: context.dawaCaption,
                    ),
                  ],
                ),
                const SizedBox(height: DawaSpacing.xxs),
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
          Icons.error_outline_rounded,
          DawaColors.warning,
          'Overdue',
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
            localizations.formatMediumDate(record.dateGiven),
            if (record.facilityName != null) record.facilityName!,
          ].join(' · ')
        : dose.status == VaccineDoseStatus.windowPassed
            ? context.tr(dose.entry.ageInDays == 0 && dose.entry.vaccineCode != 'BCG'
                ? 'Birth dose window passed. Ask your clinic.'
                : 'Usual age has passed. Ask your clinic.')
            : dose.status == VaccineDoseStatus.overdue ||
                dose.status == VaccineDoseStatus.missed
            ? '${context.tr('Was due')} ${localizations.formatMediumDate(dose.dueDate)}'
            : dose.entry.vaccineName;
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
              : 'Next round ${localizations.formatMediumDate(next.dueDate)}',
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
