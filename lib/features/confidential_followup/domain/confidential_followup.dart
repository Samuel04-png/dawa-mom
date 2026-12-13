import 'package:flutter/foundation.dart';

/// The mother's confidential follow-up, as the app may show it.
///
/// Wording rule (shared phones): nothing this file returns names the
/// condition. Only the private settings page does, after she opens it.
@immutable
class ConfidentialFollowup {
  const ConfidentialFollowup({
    this.selfStatus,
    this.motherFollowup = false,
    this.children = const [],
  });

  /// Her own opt-in answer: positive, negative or null (not shared).
  final String? selfStatus;

  /// Her clinic has her in follow-up.
  final bool motherFollowup;
  final List<ChildFollowup> children;

  List<ChildFollowup> get activeChildren =>
      children.where((c) => c.active).toList(growable: false);

  /// Shows anything at all only when she is in follow-up (by her own answer
  /// or her clinic) or a child is. Otherwise the app shows nothing.
  bool get showsFollowup =>
      selfStatus == 'positive' || motherFollowup || activeChildren.isNotEmpty;

  static const none = ConfidentialFollowup();
}

@immutable
class ChildFollowup {
  const ChildFollowup({
    required this.childId,
    required this.name,
    required this.active,
    this.nextStepKey,
    this.nextVisitOn,
  });

  final String childId;
  final String name;
  final bool active;
  final String? nextStepKey;
  final DateTime? nextVisitOn;

  /// "Mwila's 6-week test visit". Never names the condition.
  String get nextVisitLabel {
    final step = neutralStepLabels[nextStepKey] ?? 'check-up visit';
    return "$name's $step";
  }
}

/// Clinic schedule keys (hei_schedule in Dawa Clinician) to neutral words.
const neutralStepLabels = <String, String>{
  'prophylaxis_start': 'medicine from birth',
  'pcr_birth': 'birth test',
  'pcr_6w': '6-week test visit',
  'ctx_start': '6-week medicine visit',
  'pcr_6m': '6-month test visit',
  'pcr_12m': '12-month test visit',
  'ab_18m': '18-month test visit',
  'final_after_bf': 'final test visit',
};

/// General guidance shown on the Care tab when follow-up is active.
/// Deliberately neutral: readable by anyone who picks up the phone.
const followupGuidance = <String>[
  'Keep every clinic visit, even when you and your baby feel well.',
  'Take your medicine at the same time every day.',
  "Give your baby's medicine exactly as the clinic showed you.",
  "Your baby's test visits are at about 6 weeks, 6, 12 and 18 months, and after breastfeeding stops.",
  'Ask your clinic about feeding your baby safely.',
];
