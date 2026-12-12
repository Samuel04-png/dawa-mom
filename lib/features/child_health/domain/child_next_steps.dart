import '/features/child_health/data/child_health_repository.dart';
import 'child_records.dart';
import 'child_vaccine_card.dart';

/// How soon a child's next vaccine step is. Lower is more urgent.
enum ChildStepUrgency { pastDate, dueToday, upcoming, complete }

/// One child's next vaccine step, read from the clinic-recorded card.
///
/// Home, Care and Notifications all use this so they say the same thing.
/// It sorts and words what the card already decided; it never decides
/// clinical status itself.
class ChildNextStep {
  const ChildNextStep({
    required this.child,
    required this.card,
    required this.urgency,
    required this.doseLabels,
    this.daysUntil,
  });

  final ChildProfile child;
  final ChildVaccineCard card;
  final ChildStepUrgency urgency;
  final List<String> doseLabels;
  final int? daysUntil;

  bool get needsAction =>
      urgency == ChildStepUrgency.pastDate || urgency == ChildStepUrgency.dueToday;

  /// The same sentence Home uses.
  String get message => childVaccineMessage(
        overdueCount: card.overdue.length,
        scheduleComplete: card.isComplete,
        daysUntilNextDose: daysUntil,
        nextDoseLabels: doseLabels,
      );

  static ChildNextStep of(ChildProfile child, ChildVaccineCard card, DateTime today) {
    final next = card.next;
    final urgency = card.overdue.isNotEmpty
        ? ChildStepUrgency.pastDate
        : card.isComplete
            ? ChildStepUrgency.complete
            : (next != null && !next.dueDate.isAfter(today))
                ? ChildStepUrgency.dueToday
                : ChildStepUrgency.upcoming;
    return ChildNextStep(
      child: child,
      card: card,
      urgency: urgency,
      doseLabels: [for (final dose in card.nextVisit) dose.entry.doseLabel],
      daysUntil: next?.dueDate.difference(today).inDays,
    );
  }
}

/// Every child under five, most urgent first; ties go to the youngest.
List<ChildNextStep> childNextSteps(ChildHealthSnapshot snapshot, DateTime today) {
  final steps = [
    for (final child in snapshot.activeChildren(today))
      ChildNextStep.of(child, snapshot.vaccineCardFor(child, today), today),
  ];
  steps.sort((a, b) {
    final byUrgency = a.urgency.index.compareTo(b.urgency.index);
    if (byUrgency != 0) return byUrgency;
    final byDays = (a.daysUntil ?? 1 << 20).compareTo(b.daysUntil ?? 1 << 20);
    if (byDays != 0 && a.urgency == ChildStepUrgency.upcoming) return byDays;
    return b.child.dateOfBirth.compareTo(a.child.dateOfBirth);
  });
  return steps;
}

/// Plain words for a vaccine card. Shared by Home, Care and Notifications.
String childVaccineMessage({
  required int overdueCount,
  required bool scheduleComplete,
  required int? daysUntilNextDose,
  required List<String> nextDoseLabels,
}) {
  if (overdueCount > 0) {
    return overdueCount == 1
        ? '1 vaccine is past its date. Visit your clinic.'
        : '$overdueCount vaccines are past their date. Visit your clinic.';
  }
  if (scheduleComplete) {
    return 'All routine vaccines recorded. Keep up growth checks.';
  }
  final days = daysUntilNextDose;
  final doses = nextDoseLabels.join(', ');
  if (days == null || doses.isEmpty) return 'Open Track for the vaccination card.';
  if (days <= 0) return 'Vaccines due today: $doses.';
  if (days == 1) return 'Next vaccines tomorrow: $doses.';
  return 'Next vaccines in $days days: $doses.';
}
