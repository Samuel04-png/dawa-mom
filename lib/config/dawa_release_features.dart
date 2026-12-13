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

  static const voucherRedemptionEnabled = bool.fromEnvironment(
    'DAWA_VOUCHER_REDEMPTION_ENABLED',
    defaultValue: false,
  );
}
