/// Release gates for workflows that require independently verified external
/// systems. Defaults deliberately favour the safe, still-useful core product.
///
/// These are build-time flags: do not enable voucher redemption in a patient
/// build until the approved clinic/service eligibility records, Clinician
/// caller, and cross-project reconciliation have all passed.
abstract final class DawaReleaseFeatures {
  /// Care Plan reads `care_plan_items` (202610090001, in production).
  /// On by default since 12 Dec 2026; build with
  /// --dart-define=DAWA_CARE_PLAN_ENABLED=false to turn it off again.
  static const carePlanEnabled = bool.fromEnvironment(
    'DAWA_CARE_PLAN_ENABLED',
    defaultValue: true,
  );

  /// Confidential follow-up (HIV, mother and HIV-exposed baby). OFF.
  /// Needs this build flag AND the server flag `confidential_followup`
  /// (app_feature_flags, migration 202612120004). While either is off the
  /// app shows nothing and makes no request for it.
  static const confidentialFollowupEnabled = bool.fromEnvironment(
    'DAWA_CONFIDENTIAL_FOLLOWUP_ENABLED',
    defaultValue: false,
  );

  static const voucherRedemptionEnabled = bool.fromEnvironment(
    'DAWA_VOUCHER_REDEMPTION_ENABLED',
    defaultValue: false,
  );
}
