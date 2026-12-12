import 'package:flutter/foundation.dart';

/// A visit the clinic booked for the mother (or her baby) in DawaClinician.
/// Read-only in DawaMom; it is not one of her own bookings.
@immutable
class ClinicVisit {
  const ClinicVisit({
    required this.id,
    required this.date,
    this.startTime,
    this.clinicName,
    this.kind = ClinicVisitKind.clinicVisit,
  });

  final String id;
  final DateTime date;

  /// "09:30", or null when the clinic gave no time.
  final String? startTime;
  final String? clinicName;
  final ClinicVisitKind kind;

  static ClinicVisit? fromRow(Map<String, dynamic> row) {
    final date = DateTime.tryParse(row['visit_date']?.toString() ?? '');
    final id = row['id']?.toString();
    if (date == null || id == null) return null;
    final time = row['start_time']?.toString();
    final name = row['clinic_name']?.toString().trim();
    return ClinicVisit(
      id: id,
      date: DateTime(date.year, date.month, date.day),
      startTime: time == null || time.length < 5 ? null : time.substring(0, 5),
      clinicName: name == null || name.isEmpty ? null : name,
      kind: row['visit_kind'] == 'child_immunization'
          ? ClinicVisitKind.childImmunization
          : ClinicVisitKind.clinicVisit,
    );
  }
}

enum ClinicVisitKind { clinicVisit, childImmunization }
