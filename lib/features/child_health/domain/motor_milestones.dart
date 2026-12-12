import 'package:flutter/foundation.dart';

/// The six WHO gross motor milestones and the age windows in which healthy
/// children reach them (1st to 99th percentile, WHO Motor Development Study,
/// Acta Paediatrica 2006 Suppl 450).
@immutable
class MotorMilestone {
  const MotorMilestone({
    required this.id,
    required this.label,
    required this.fromMonths,
    required this.toMonths,
    this.optional = false,
  });

  final String id;
  final String label;
  final double fromMonths;
  final double toMonths;

  /// Some healthy children never crawl on hands and knees, so it is not
  /// raised with the health worker when missing.
  final bool optional;

  /// "Most babies: 4 to 9 months".
  String get window =>
      'Most babies: ${fromMonths.floor()} to ${toMonths.ceil()} months';
}

enum MilestoneStatus { done, notYet, now, askClinic }

abstract final class MotorMilestones {
  static const all = [
    MotorMilestone(id: 'sit', label: 'Sits without support', fromMonths: 3.8, toMonths: 9.2),
    MotorMilestone(id: 'stand_help', label: 'Stands holding on', fromMonths: 4.8, toMonths: 11.4),
    MotorMilestone(id: 'crawl', label: 'Crawls on hands and knees', fromMonths: 5.2, toMonths: 13.5, optional: true),
    MotorMilestone(id: 'walk_help', label: 'Walks holding on', fromMonths: 5.9, toMonths: 13.7),
    MotorMilestone(id: 'stand', label: 'Stands alone', fromMonths: 6.9, toMonths: 16.9),
    MotorMilestone(id: 'walk', label: 'Walks alone', fromMonths: 8.2, toMonths: 17.6),
  ];

  /// The checklist is shown from 3 months until all are reached or age 2.
  static bool showFor(int ageDays) => ageDays >= 91 && ageDays < 731;

  static double ageInMonths(int ageDays) => ageDays / 30.4375;

  static MilestoneStatus statusOf(
    MotorMilestone milestone, {
    required int ageDays,
    required bool done,
  }) {
    if (done) return MilestoneStatus.done;
    final months = ageInMonths(ageDays);
    if (months < milestone.fromMonths) return MilestoneStatus.notYet;
    if (months <= milestone.toMonths || milestone.optional) {
      return MilestoneStatus.now;
    }
    return MilestoneStatus.askClinic;
  }
}
