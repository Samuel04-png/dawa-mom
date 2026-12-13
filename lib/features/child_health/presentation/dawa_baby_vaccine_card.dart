import '/localization/dawa_localized_material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '/design_system/dawa_design_tokens.dart';
import '/design_system/dawa_interactions.dart';
import '/features/child_health/domain/child_vaccine_card.dart';
import '/features/feedback/dawa_feedback.dart';
import 'baby_dates.dart';
import 'baby_theme.dart';

/// The vaccination card split the way a mother thinks about it: what is due
/// now, what comes next, and what is already done. Pure, so it is tested.
class VaccineSections {
  const VaccineSections._({
    required this.dueNow,
    required this.upcoming,
    required this.done,
    required this.given,
    required this.countable,
  });

  /// Visits with at least one dose due today or late.
  final List<VaccineAgeGroup> dueNow;

  /// Visits still ahead, soonest first.
  final List<VaccineAgeGroup> upcoming;

  /// Visits with every dose given (or no longer given at this age).
  final List<VaccineAgeGroup> done;

  /// Doses given, and doses that can still count toward the ring.
  final int given;
  final int countable;

  bool get complete => countable > 0 && given == countable;

  static VaccineSections of(ChildVaccineCard card) {
    final dueNow = <VaccineAgeGroup>[];
    final upcoming = <VaccineAgeGroup>[];
    final done = <VaccineAgeGroup>[];
    for (final group in card.groups) {
      final due = group.doses.any((d) =>
          d.status == VaccineDoseStatus.overdue || d.status == VaccineDoseStatus.dueToday);
      final settled = group.doses.every((d) =>
          d.status == VaccineDoseStatus.given ||
          d.status == VaccineDoseStatus.missed ||
          d.status == VaccineDoseStatus.windowPassed);
      if (due) {
        dueNow.add(group);
      } else if (settled) {
        done.add(group);
      } else {
        upcoming.add(group);
      }
    }
    final countable = card.doses
        .where((d) =>
            d.status != VaccineDoseStatus.windowPassed && d.status != VaccineDoseStatus.missed)
        .length;
    return VaccineSections._(
      dueNow: dueNow,
      upcoming: upcoming,
      done: done.reversed.toList(),
      given: card.givenCount,
      countable: countable,
    );
  }
}

/// What each vaccine protects against, in plain words.
String? babyVaccineProtects(String code) => switch (code.toUpperCase()) {
      'BCG' => 'Protects against TB',
      'OPV' || 'IPV' => 'Protects against polio',
      'PENTA' || 'DPT' => 'Protects against whooping cough, tetanus, diphtheria, hepatitis B and Hib',
      'PCV' => 'Protects against pneumonia and meningitis',
      'ROTA' => 'Protects against severe diarrhoea',
      'MR' || 'MEASLES' => 'Protects against measles and rubella',
      'HPV' => 'Protects against cervical cancer',
      'YF' => 'Protects against yellow fever',
      'TCV' || 'TYPHOID' => 'Protects against typhoid',
      'MALARIA' || 'RTSS' || 'R21' => 'Helps protect against malaria',
      _ => null,
    };

class BabyVaccineCard extends StatefulWidget {
  const BabyVaccineCard({
    super.key,
    required this.card,
    required this.childId,
    required this.childName,
    this.onBook,
  });

  final ChildVaccineCard card;
  final String childId;
  final String childName;
  final VoidCallback? onBook;

  @override
  State<BabyVaccineCard> createState() => _BabyVaccineCardState();
}

class _BabyVaccineCardState extends State<BabyVaccineCard> {
  bool _showAllUpcoming = false;
  bool _showDone = false;
  bool _showAllDue = false;

  @override
  void initState() {
    super.initState();
    _markNewlyFinished();
  }

  @override
  void didUpdateWidget(BabyVaccineCard old) {
    super.didUpdateWidget(old);
    if (old.childId != widget.childId) {
      _showAllUpcoming = false;
      _showDone = false;
      _showAllDue = false;
      _markNewlyFinished();
    }
  }

  /// A finished visit (or the whole card) is celebrated with a haptic only
  /// the first time this phone sees it finished.
  Future<void> _markNewlyFinished() async {
    final sections = VaccineSections.of(widget.card);
    final finished = [
      for (final g in sections.done)
        if (g.allGiven) g.ageInDays,
    ];
    if (finished.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'dawa_baby_finished_visits:${widget.childId}';
    final seen = prefs.getStringList(key)?.toSet();
    final now = finished.map((a) => '$a').toSet();
    await prefs.setStringList(key, now.toList());
    if (seen == null) return; // first visit to the card: no fanfare for history
    if (now.difference(seen).isNotEmpty) {
      await (sections.complete ? DawaFeedback.milestone() : DawaFeedback.success());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final card = widget.card;
    if (card.isEmpty) {
      return BabyCard(
        key: const ValueKey('baby-vaccine-card'),
        child: Row(
          children: [
            Icon(Icons.vaccines_outlined, color: p.apricot, size: 32),
            const SizedBox(width: DawaSpacing.sm),
            Expanded(
              child: Text(
                'The vaccine card has not loaded yet. Pull down to refresh, or show your paper card at the clinic.',
                style: context.dawaCaption,
              ),
            ),
          ],
        ),
      );
    }
    final s = VaccineSections.of(card);
    final upcomingShown = _showAllUpcoming ? s.upcoming : s.upcoming.take(1).toList();
    return Column(
      key: const ValueKey('baby-vaccine-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BabySectionTitle(
          title: 'Vaccination card',
          subtitle: s.complete
              ? 'Every routine vaccine is recorded. Well done!'
              : '${s.given} of ${s.countable} given · recorded by your clinic',
          trailing: BabyProgressRing(
            key: ValueKey('baby-vaccine-ring-${widget.childId}'),
            done: s.given,
            total: s.countable,
            size: 72,
            caption: 'given',
          ),
        ),
        const SizedBox(height: DawaSpacing.sm),
        if (s.dueNow.isNotEmpty) ...[
          _SectionLabel(label: 'Due now', color: p.apricot, icon: Icons.notifications_active_rounded),
          for (final (i, g) in s.dueNow.indexed)
            if (i == 0 || _showAllDue)
              _GroupCard(key: ValueKey('baby-due-${g.ageInDays}'), group: g, tone: _Tone.due, today: card.today)
            else if (i == 1)
              _FoldedDue(
                key: const ValueKey('baby-due-more'),
                groups: s.dueNow.skip(1).toList(),
                onTap: () {
                  DawaFeedback.tap();
                  setState(() => _showAllDue = true);
                },
              ),
          if (widget.onBook != null)
            Padding(
              padding: const EdgeInsets.only(bottom: DawaSpacing.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const ValueKey('baby-vaccine-book'),
                  style: FilledButton.styleFrom(
                    backgroundColor: p.apricot,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(48, 48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () {
                    DawaFeedback.tap();
                    widget.onBook!();
                  },
                  icon: const Icon(Icons.calendar_month_rounded, size: 20),
                  label: Text(context.tr('Book a visit for these')),
                ),
              ),
            ),
        ],
        if (s.upcoming.isNotEmpty) ...[
          _SectionLabel(label: 'Coming up', color: p.slate, icon: Icons.schedule_rounded),
          for (final g in upcomingShown)
            _GroupCard(key: ValueKey('baby-upcoming-${g.ageInDays}'), group: g, tone: _Tone.upcoming, today: card.today),
          if (s.upcoming.length > 1)
            _MoreButton(
              key: const ValueKey('baby-upcoming-more'),
              label: _showAllUpcoming
                  ? context.tr('Show less')
                  : '${context.tr('Show')} ${s.upcoming.length - 1} ${context.tr('later visits')}',
              open: _showAllUpcoming,
              onTap: () {
                DawaFeedback.tap();
                setState(() => _showAllUpcoming = !_showAllUpcoming);
              },
            ),
        ],
        if (s.done.isNotEmpty) ...[
          _SectionLabel(label: 'Done', color: p.leaf, icon: Icons.verified_rounded),
          _DoneStrip(
            groups: s.done,
            expanded: _showDone,
            today: card.today,
            onToggle: () {
              DawaFeedback.tap();
              setState(() => _showDone = !_showDone);
            },
          ),
        ],
      ],
    );
  }
}

enum _Tone { due, upcoming }

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, required this.color, required this.icon});

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: DawaSpacing.xs, bottom: DawaSpacing.xs),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              context.tr(label),
              style: context.dawaSectionTitle.copyWith(color: color, fontSize: 15),
            ),
          ],
        ),
      );
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({super.key, required this.group, required this.tone, required this.today});

  final VaccineAgeGroup group;
  final _Tone tone;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final l = MaterialLocalizations.of(context);
    final due = tone == _Tone.due;
    final late = group.doses.any((d) => d.status == VaccineDoseStatus.overdue);
    return Padding(
      padding: const EdgeInsets.only(bottom: DawaSpacing.xs),
      child: BabyCard(
        color: due ? p.apricotSoft : p.card,
        borderColor: due ? p.apricot.withValues(alpha: .35) : p.line,
        padding: const EdgeInsets.fromLTRB(DawaSpacing.md, DawaSpacing.sm, DawaSpacing.md, DawaSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr(vaccineVisitLabel(group.ageInDays)),
                    style: context.dawaSectionTitle.copyWith(color: p.ink),
                  ),
                ),
                _Pill(
                  text: due
                      ? (late ? context.tr('Catch up') : context.tr('Due now'))
                      : l.babyDate(group.doses.first.dueDate),
                  color: due ? p.apricot : p.slate,
                  soft: due ? p.card : p.slateSoft,
                ),
              ],
            ),
            const SizedBox(height: 2),
            for (final dose in group.doses) _DoseLine(dose: dose, today: today),
          ],
        ),
      ),
    );
  }
}

class _DoseLine extends StatelessWidget {
  const _DoseLine({required this.dose, required this.today});

  final VaccineDoseView dose;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final l = MaterialLocalizations.of(context);
    final record = dose.record;
    final (Widget mark, String status) = switch (dose.status) {
      VaccineDoseStatus.given => (const DrawnCheck(size: 22), 'Given'),
      VaccineDoseStatus.overdue => (Icon(Icons.update_rounded, color: p.apricot, size: 22), 'Catch up'),
      VaccineDoseStatus.dueToday => (
          Icon(Icons.radio_button_checked_rounded, color: p.apricot, size: 22),
          dose.dueDate == today ? 'Due today' : 'Due',
        ),
      VaccineDoseStatus.upcoming => (Icon(Icons.radio_button_unchecked_rounded, color: p.slate, size: 22), 'Upcoming'),
      VaccineDoseStatus.missed => (Icon(Icons.remove_circle_outline_rounded, color: p.slate, size: 22), 'Not recorded'),
      VaccineDoseStatus.windowPassed => (Icon(Icons.help_outline_rounded, color: p.slate, size: 22), windowPassedLabel(dose.entry)),
    };
    final detail = record != null
        ? [l.babyDate(record.dateGiven), if (record.facilityName != null) record.facilityName!].join(' · ')
        : dose.status == VaccineDoseStatus.windowPassed
            ? context.tr('No longer given at this age. Ask your clinic.')
            : dose.status == VaccineDoseStatus.overdue
                ? '${context.tr('Was due')} ${l.babyDate(dose.dueDate)}. ${context.tr('It is not too late.')}'
                : context.tr(babyVaccineProtects(dose.entry.vaccineCode) ?? dose.entry.vaccineName);
    return Semantics(
      container: true,
      label: '${dose.entry.doseLabel}. ${context.tr(status)}. $detail',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox.square(dimension: 24, child: Center(child: mark)),
            const SizedBox(width: DawaSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dose.entry.doseLabel, style: context.dawaBody.copyWith(fontWeight: FontWeight.w600, color: p.ink)),
                  Text(detail, style: context.dawaCaption.copyWith(color: p.inkSoft)),
                ],
              ),
            ),
            if (dose.status == VaccineDoseStatus.dueToday)
              Text(
                context.tr(status),
                style: context.dawaCaption.copyWith(color: p.apricot, fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ),
    );
  }
}

/// Finished visits: a row of stamped badges with a star each, folded by
/// default so the card stays short. Tap to see every dose and date.
class _DoneStrip extends StatelessWidget {
  const _DoneStrip({
    required this.groups,
    required this.expanded,
    required this.onToggle,
    required this.today,
  });

  final List<VaccineAgeGroup> groups;
  final bool expanded;
  final VoidCallback onToggle;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    final l = MaterialLocalizations.of(context);
    return BabyCard(
      key: const ValueKey('baby-done-strip'),
      color: p.leafSoft,
      borderColor: p.leaf.withValues(alpha: .25),
      onTap: onToggle,
      semanticLabel: expanded ? 'Hide finished visits' : 'Show finished visits',
      padding: const EdgeInsets.all(DawaSpacing.sm),
      child: AnimatedSize(
        duration: DawaMotion.resolve(context, DawaMotion.standard),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < groups.length; i++)
                  Container(
                    key: ValueKey('baby-visit-stamp-${groups[i].ageInDays}'),
                    padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
                    decoration: BoxDecoration(
                      color: p.card,
                      borderRadius: BorderRadius.circular(BabyRadii.chip),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (groups[i].allGiven)
                          StarPop(size: 18, delay: Duration(milliseconds: 80 * i))
                        else
                          Icon(Icons.check_rounded, size: 18, color: p.slate),
                        const SizedBox(width: 4),
                        Text(
                          context.tr(vaccineVisitLabel(groups[i].ageInDays)),
                          style: context.dawaCaption.copyWith(color: p.ink, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            if (expanded)
              for (final g in groups) ...[
                const SizedBox(height: DawaSpacing.sm),
                Text(context.tr(vaccineVisitLabel(g.ageInDays)), style: context.dawaSectionTitle.copyWith(color: p.ink)),
                for (final d in g.doses) _DoseLine(dose: d, today: today),
              ],
            const SizedBox(height: 6),
            Row(
              children: [
                Flexible(
                  child: Text(
                    expanded ? context.tr('Hide details') : context.tr('See doses and dates'),
                    style: context.dawaCaption.copyWith(color: p.leaf, fontWeight: FontWeight.w600),
                  ),
                ),
                AnimatedRotation(
                  turns: expanded ? .5 : 0,
                  duration: DawaMotion.resolve(context, DawaMotion.fast),
                  child: Icon(Icons.expand_more_rounded, color: p.leaf, size: 20),
                ),
                const Spacer(),
                if (groups.isNotEmpty && groups.first.doses.any((d) => d.record != null))
                  Flexible(
                    child: Text(
                      '${context.tr('Last')} ${l.babyDate(groups.first.doses.map((d) => d.record?.dateGiven).whereType<DateTime>().fold<DateTime>(DateTime(1900), (a, b) => b.isAfter(a) ? b : a))}',
                      textAlign: TextAlign.end,
                      style: context.dawaCaption.copyWith(color: p.inkSoft),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreButton extends StatelessWidget {
  const _MoreButton({super.key, required this.label, required this.open, required this.onTap});

  final String label;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: p.slate, minimumSize: const Size(48, 44)),
        onPressed: onTap,
        icon: AnimatedRotation(
          turns: open ? .5 : 0,
          duration: DawaMotion.resolve(context, DawaMotion.fast),
          child: const Icon(Icons.expand_more_rounded),
        ),
        label: Text(label),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, required this.soft});

  final String text;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(BabyRadii.chip)),
        child: Text(text, style: context.dawaCaption.copyWith(color: color, fontWeight: FontWeight.w600)),
      );
}

/// The other late visits, folded into one calm card: the clinic can give
/// several at once, so the mother does not need every row open.
class _FoldedDue extends StatelessWidget {
  const _FoldedDue({super.key, required this.groups, required this.onTap});

  final List<VaccineAgeGroup> groups;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = BabyPalette.current;
    return Padding(
      padding: const EdgeInsets.only(bottom: DawaSpacing.xs),
      child: BabyCard(
        color: p.apricotSoft,
        borderColor: p.apricot.withValues(alpha: .25),
        onTap: onTap,
        semanticLabel: context.tr('Show all late vaccines'),
        padding: const EdgeInsets.all(DawaSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final g in groups)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: '${context.tr(vaccineVisitLabel(g.ageInDays))}  ',
                      style: context.dawaCaption.copyWith(color: p.ink, fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text: g.doses
                          .where((d) => d.status == VaccineDoseStatus.overdue || d.status == VaccineDoseStatus.dueToday)
                          .map((d) => d.entry.doseLabel)
                          .join(' · '),
                      style: context.dawaCaption.copyWith(color: p.inkSoft),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 2),
            Row(
              children: [
                Flexible(child: Text(
                  '${context.tr('Show')} ${groups.length} ${context.tr(groups.length == 1 ? 'more late visit' : 'more late visits')}',
                  style: context.dawaCaption.copyWith(color: p.apricot, fontWeight: FontWeight.w600),
                )),
                Icon(Icons.expand_more_rounded, color: p.apricot, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
