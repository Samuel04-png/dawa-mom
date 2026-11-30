import '/localization/dawa_localized_material.dart';
import 'package:go_router/go_router.dart';

import '/design_system/dawa_components.dart';
import '/design_system/dawa_design_tokens.dart';
import '/features/child_health/data/child_health_repository.dart';
import '/features/child_health/domain/child_age.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/child_vaccine_card.dart';
import '/features/child_health/presentation/dawa_child_growth_section.dart';
import '/features/child_health/presentation/dawa_record_birth_sheet.dart';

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
        _BabySummaryCard(child: child, card: card, today: _today),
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
        DawaChildGrowthSection(
          child: child,
          measurements: snapshot.measurementsFor(child),
          today: _today,
        ),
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
  });

  final ChildProfile child;
  final ChildVaccineCard card;
  final DateTime today;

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
          ? 'Vaccines due today'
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
  const _VaccineCardList({required this.card});

  final ChildVaccineCard card;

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
      key: const ValueKey('baby-vaccine-card'),
      children: [
        for (final group in card.groups) ...[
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
                  _DoseRow(dose: group.doses[i]),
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
  const _DoseRow({required this.dose});

  final VaccineDoseView dose;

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
          'Due today',
        ),
      VaccineDoseStatus.upcoming => (
          Icons.radio_button_unchecked_rounded,
          DawaColors.muted,
          'Upcoming',
        ),
    };
    final detail = record != null
        ? [
            localizations.formatMediumDate(record.dateGiven),
            if (record.facilityName != null) record.facilityName!,
          ].join(' · ')
        : dose.status == VaccineDoseStatus.overdue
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
