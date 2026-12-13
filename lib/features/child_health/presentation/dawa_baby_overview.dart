import '/localization/dawa_localized_material.dart';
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
import '/design_system/dawa_interactions.dart';
import '/features/feedback/dawa_feedback.dart';
import 'baby_dates.dart';
import 'baby_theme.dart';
import 'dawa_baby_health_book.dart';
import 'dawa_card_scanner_page.dart';
import 'dawa_baby_vaccine_card.dart';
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
    this.scanCard,
  });

  final ChildHealthSnapshot snapshot;

  /// Opens the card scanner. Injected in tests (no camera there).
  final Future<CardScanResult?> Function(BuildContext context)? scanCard;
  final ChildHealthRepository? repository;
  final String? initialChildId;

  /// Injected in tests so due/overdue copy is deterministic.
  final DateTime? today;

  @override
  State<DawaBabyOverview> createState() => _DawaBabyOverviewState();
}

class _DawaBabyOverviewState extends State<DawaBabyOverview> {
  String? _selectedId;

  void _openBook(ChildHealthSnapshot snapshot, ChildProfile child) {
    DawaBabyHealthBookPage.open(
      context,
      DawaBabyHealthBookPage(
        child: child,
        vaccines: snapshot.vaccineCardFor(child, _today),
        supplements: snapshot.supplementCardFor(child, _today),
        measurements: snapshot.measurementsFor(child),
        today: _today,
      ),
    );
  }

  /// The mother scans (or types) the Child Health ID on her card. Only her own
  /// children (already on this phone) can match; nothing is looked up.
  Future<void> _findByCard(ChildHealthSnapshot snapshot) async {
    final scan = widget.scanCard ?? DawaCardScannerPage.open;
    final result = await scan(context);
    if (result == null || !mounted) return;
    final String? id = switch (result) {
      CardScanFound(:final childHealthId) => childHealthId,
      CardScanTypeInstead() => await showDialog<String>(
          context: context,
          builder: (context) => const _CardIdDialog(),
        ),
    };
    if (id == null || !mounted) return;
    await _openCardId(snapshot, id);
  }

  Future<void> _openCardId(ChildHealthSnapshot snapshot, String id) async {
    final match = snapshot.children.where((c) => c.childHealthId == id).firstOrNull;
    if (match == null) {
      DawaFeedback.warn();
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          key: const ValueKey('baby-card-not-linked'),
          title: Text(context.tr('This card isn’t on your phone yet')),
          content: Text(context.tr(
              'Only your own children show in DawaMom. Show this card at the clinic and ask the nurse to link it to your phone number.')),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('OK'))),
          ],
        ),
      );
      return;
    }
    DawaFeedback.success();
    setState(() => _selectedId = match.id);
    _openBook(snapshot, match);
  }

  DateTime get _today {
    final now = widget.today ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _addChild() async {
    final id = await showDawaRecordBirthSheet(context, repository: widget.repository);
    if (id != null && mounted) setState(() => _selectedId = id);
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

    final supplements = snapshot.supplementCardFor(child, _today);
    void book() => _bookVisit(child, card, supplements);
    return BabyTheme(
      child: Column(
        key: const ValueKey('baby-mode'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (snapshot.cachedAt != null) ...[
            _NoticeRow(
              key: const ValueKey('baby-offline-copy'),
              icon: Icons.cloud_off_rounded,
              color: DawaColors.muted,
              title: 'Saved on this phone',
              message:
                  '${context.tr('Updated')} ${_ago(context, snapshot.cachedAt!)}. ${context.tr('Connect to the internet to see new records from your clinic.')}',
            ),
            const SizedBox(height: DawaSpacing.sm),
          ],
          _ChildSwitcher(
            children: children,
            selectedId: child.id,
            today: _today,
            onSelected: (id) {
              DawaFeedback.select();
              setState(() => _selectedId = id);
            },
            onAdd: _addChild,
          ),
          const SizedBox(height: DawaSpacing.sm),
          AnimatedSwitcher(
            duration: DawaMotion.resolve(context, DawaMotion.standard),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (w, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(a),
                child: w,
              ),
            ),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous.map((w) => IgnorePointer(child: w)), if (current != null) current],
            ),
            child: Column(
              key: ValueKey('baby-page-${child.id}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BabySummaryCard(
                  child: child,
                  card: card,
                  today: _today,
                  upcomingVisit: snapshot.upcomingVisitFor(child, _today),
                  missedVisit: snapshot.missedVisitFor(child, _today),
                  onBookVisit: book,
                ),
                const SizedBox(height: DawaSpacing.sm),
                _ManageRow(
                  child: child,
                  onOpenBook: () => _openBook(snapshot, child),
                  onFindCard: () => _findByCard(snapshot),
                  onEdit: child.enteredByMother ? () => _editChild(child) : null,
                  onShare: () => _shareCard(snapshot, child),
                  onShowId: ChildHealthId.isValid(child.childHealthId)
                      ? () => _ChildHealthIdCard.enlarge(context, child.childHealthId!, child.name)
                      : null,
                ),
                if (ChildHealthId.isValid(child.childHealthId)) ...[
                  const SizedBox(height: DawaSpacing.sm),
                  _ChildHealthIdCard(id: child.childHealthId!, name: child.name),
                ],
                const SizedBox(height: DawaSpacing.lg),
                BabyVaccineCard(
                  card: card,
                  childId: child.id,
                  childName: child.name,
                  onBook: child.isActiveOn(_today) ? book : null,
                ),
                const SizedBox(height: DawaSpacing.lg),
                _SupplementSection(
                  card: supplements,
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
                const BabySectionTitle(
                  title: 'Caring for your baby',
                  subtitle: 'Short guides you can read any time',
                ),
                const SizedBox(height: DawaSpacing.sm),
                const DawaBabyCareGuideList(),
                const SizedBox(height: DawaSpacing.lg),
                BabyCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      DawaActionRow(
                        key: const ValueKey('baby-add-child'),
                        icon: Icons.person_add_alt_1_rounded,
                        color: BabyPalette.current.apricot,
                        title: 'Add another child',
                        subtitle: 'Follow each child under five on one card',
                        onTap: _addChild,
                      ),
                      Divider(height: 1, color: BabyPalette.current.line),
                      DawaActionRow(
                        icon: Icons.calendar_month_rounded,
                        color: BabyPalette.current.leaf,
                        title: 'Book a clinic visit',
                        subtitle: 'Vaccines and growth checks are recorded at the clinic',
                        onTap: book,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks a subtree as baby mode. Visual only; it carries no data.
class BabyTheme extends StatelessWidget {
  const BabyTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(primary: p.apricot, secondary: p.leaf),
        checkboxTheme: CheckboxThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          fillColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.leaf : null,
          ),
        ),
      ),
      child: child,
    );
  }
}

/// Quick actions under the header so they are never buried at the bottom.
class _ManageRow extends StatelessWidget {
  const _ManageRow({
    required this.child,
    required this.onShare,
    required this.onOpenBook,
    required this.onFindCard,
    this.onEdit,
    this.onShowId,
  });

  final ChildProfile child;
  final VoidCallback onShare;
  final VoidCallback onOpenBook;
  final VoidCallback onFindCard;
  final VoidCallback? onEdit;
  final VoidCallback? onShowId;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    Widget chip(Key key, IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: DawaSpacing.xs),
          child: ActionChip(
            key: key,
            avatar: Icon(icon, size: 18, color: p.apricot),
            label: Text(context.tr(label)),
            labelStyle: context.dawaCaption.copyWith(color: p.ink, fontWeight: FontWeight.w600),
            backgroundColor: p.card,
            side: BorderSide(color: p.line),
            shape: const StadiumBorder(),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onPressed: () {
              DawaFeedback.tap();
              onTap();
            },
          ),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(const ValueKey('baby-open-book'), Icons.menu_book_rounded, 'Health book', onOpenBook),
          if (onShowId != null) chip(const ValueKey('baby-show-qr'), Icons.qr_code_2_rounded, 'Show card QR', onShowId!),
          chip(const ValueKey('baby-find-card'), Icons.qr_code_scanner_rounded, 'Scan my card', onFindCard),
          chip(const ValueKey('baby-share-card'), Icons.picture_as_pdf_outlined, 'Share health card', onShare),
          if (onEdit != null) chip(const ValueKey('baby-edit-birth'), Icons.edit_note_rounded, 'Birth details', onEdit!),
        ],
      ),
    );
  }
}

class _ChildSwitcher extends StatelessWidget {
  const _ChildSwitcher({
    required this.children,
    required this.selectedId,
    required this.today,
    required this.onSelected,
    required this.onAdd,
  });

  final List<ChildProfile> children;
  final String selectedId;
  final DateTime today;
  final ValueChanged<String> onSelected;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final tones = [p.apricot, p.leaf, p.sun, const Color(0xFF8751B8)];
    return SizedBox(
      height: 112,
      child: ListView.separated(
        key: const ValueKey('baby-child-switcher'),
        scrollDirection: Axis.horizontal,
        itemCount: children.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: DawaSpacing.sm),
        itemBuilder: (context, index) {
          if (index == children.length) {
            return _AvatarTile(
              key: const ValueKey('baby-child-add'),
              label: context.tr('Add'),
              caption: null,
              selected: false,
              color: p.slate,
              onTap: onAdd,
              semantic: context.tr('Add another child'),
              child: Icon(Icons.add_rounded, color: p.slate, size: 30),
            );
          }
          final child = children[index];
          final color = tones[index % tones.length];
          final selected = child.id == selectedId;
          return _AvatarTile(
            key: ValueKey('baby-child-${child.id}'),
            label: child.name,
            caption: child.enteredByMother
                ? ChildAge.label(child.dateOfBirth, today)
                : context.tr('Added by clinic'),
            selected: selected,
            color: color,
            onTap: () => onSelected(child.id),
            semantic:
                '${child.name}, ${ChildAge.label(child.dateOfBirth, today)}${selected ? ', ${context.tr('selected')}' : ''}',
            child: Text(
              child.name.isEmpty ? '?' : child.name.characters.first.toUpperCase(),
              style: context.dawaTitle.copyWith(color: Colors.white, fontSize: 24),
            ),
          );
        },
      ),
    );
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    super.key,
    required this.label,
    required this.caption,
    required this.selected,
    required this.color,
    required this.onTap,
    required this.semantic,
    required this.child,
  });

  final String label;
  final String? caption;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final String semantic;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final d = DawaMotion.resolve(context, DawaMotion.standard);
    final isAdd = caption == null;
    return Semantics(
      button: true,
      selected: selected,
      label: semantic,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: d,
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: d,
                  width: 60,
                  height: 60,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? color : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isAdd ? p.card : color,
                      border: isAdd ? Border.all(color: p.line, width: 1.5) : null,
                      boxShadow: selected ? BabyShadows.soft : null,
                    ),
                    child: child,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.dawaCaption.copyWith(
                  color: p.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (caption != null)
                Text(
                  caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.dawaCaption.copyWith(color: p.inkSoft, fontSize: 11),
                ),
            ],
          ),
        ),
      ),
    );
  }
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

  /// One warm line that changes with what is happening.
  String _warmLine(BuildContext context) {
    if (!child.isActiveOn(today)) return context.tr('The card stays here to read any time.');
    if (card.isComplete) return context.tr('Every vaccine is done. You are doing great.');
    final due = card.overdue.isNotEmpty || card.dueToday.isNotEmpty;
    if (upcomingVisit != null) return context.tr('Your visit is booked. See you at the clinic.');
    if (due) return '${child.name}${context.tr('’s vaccines are ready. You are doing great.')}';
    return context.tr('All caught up for now. You are doing great.');
  }

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final localizations = MaterialLocalizations.of(context);
    final active = child.isActiveOn(today);
    final born = localizations.babyDate(child.dateOfBirth);
    final weight = child.birthWeightKg == null ? null : '${child.birthWeightKg!.toStringAsFixed(1)} kg';
    return BabyWovenBackdrop(
      key: const ValueKey('baby-summary-card'),
      child: Padding(
        padding: const EdgeInsets.all(DawaSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.name.toUpperCase(),
                        style: context.dawaCaption.copyWith(
                          color: p.apricot,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        active ? '${ChildAge.label(child.dateOfBirth, today)} old' : 'Five years and older',
                        style: context.dawaTitle.copyWith(color: p.ink, fontSize: 26, height: 1.1),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        weight == null ? 'Born $born' : 'Born $born · $weight',
                        style: context.dawaCaption.copyWith(color: p.inkSoft),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _warmLine(context),
                        key: const ValueKey('baby-warm-line'),
                        style: context.dawaCaption.copyWith(color: p.ink, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DawaSpacing.xs),
                const BabyFaceSun(size: 96),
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
                  color: p.leaf,
                  title: 'Clinic visit booked',
                  message: localizations.babyDate(upcomingVisit!.date),
                )
              else ...[
                if (missedVisit != null) ...[
                  _NoticeRow(
                    key: const ValueKey('baby-visit-missed'),
                    icon: Icons.event_busy_rounded,
                    color: p.apricot,
                    title: 'Visit not recorded',
                    message:
                        '${context.tr('Your visit on')} ${localizations.babyDate(missedVisit!.date)} ${context.tr('was missed. You can book again.')}',
                  ),
                  const SizedBox(height: DawaSpacing.xs),
                ],
                if (!card.isComplete)
                  FilledButton.icon(
                    key: const ValueKey('baby-book-visit'),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.ink == BabyPalette.dark.ink ? p.apricot : DawaColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(48, 48),
                      shape: const StadiumBorder(),
                      textStyle: context.dawaSectionTitle.copyWith(fontSize: 15),
                    ),
                    onPressed: () {
                      DawaFeedback.tap();
                      onBookVisit();
                    },
                    icon: const Icon(Icons.calendar_month_rounded, size: 20),
                    label: Text(context.tr(missedVisit != null ? 'Book again' : 'Book a clinic visit')),
                  ),
              ],
            ],
          ],
        ),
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
          color: BabyPalette.current.card.withValues(alpha: .92),
          borderRadius: BorderRadius.circular(18),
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
          BabyCard(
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
            const BabyFaceSun(size: 92),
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
        BabySectionTitle(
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

  Future<void> _enlarge(BuildContext context) => enlarge(context, id, name);

  static Future<void> enlarge(BuildContext context, String id, String name) => showModalBottomSheet<void>(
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
  Widget build(BuildContext context) => BabyCard(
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


class _CardIdDialog extends StatefulWidget {
  const _CardIdDialog();

  @override
  State<_CardIdDialog> createState() => _CardIdDialogState();
}

class _CardIdDialogState extends State<_CardIdDialog> {
  final _input = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final id = ChildHealthId.normalize(_input.text);
    if (id == null) {
      setState(() => _error = context.tr('Type the ID under the QR code, like DWC-7KQM-X3PA.'));
      return;
    }
    Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.tr('Open by card ID')),
        content: TextField(
          key: const ValueKey('baby-card-id-input'),
          controller: _input,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: 'DWC-7KQM-X3PA',
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('Cancel'))),
          FilledButton(
            key: const ValueKey('baby-card-id-open'),
            onPressed: _submit,
            child: Text(context.tr('Open health book')),
          ),
        ],
      );
}
