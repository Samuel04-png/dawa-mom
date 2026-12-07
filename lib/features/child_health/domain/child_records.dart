import 'package:flutter/foundation.dart';

/// Records for DawaMom baby mode. Everything except [ChildProfile]'s birth
/// details is written by Dawa Clinician and is read-only here.

enum ChildSex { female, male }

ChildSex? childSexFrom(Object? value) => switch (value?.toString()) {
      'female' => ChildSex.female,
      'male' => ChildSex.male,
      _ => null,
    };

@immutable
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.name,
    required this.sex,
    required this.dateOfBirth,
    this.birthWeightKg,
    this.birthLengthCm,
    this.placeOfBirth,
    this.childHealthId,
    this.enteredByMother = true,
  });

  final String id;
  final String name;
  final ChildSex sex;
  final DateTime dateOfBirth;
  final double? birthWeightKg;
  final double? birthLengthCm;
  final String? placeOfBirth;

  /// Opaque ID shown as a QR code; see ChildHealthId.
  final String? childHealthId;

  /// Clinic-created children can only be corrected by a health worker.
  final bool enteredByMother;

  /// Baby mode follows a child until the fifth birthday (60 months).
  bool isActiveOn(DateTime today) =>
      _dateOnly(today).isBefore(childFifthBirthday(dateOfBirth));

  static ChildProfile? fromMap(Map<String, dynamic> row) {
    final id = row['id']?.toString();
    final sex = childSexFrom(row['sex']);
    final dob = parseChildDate(row['date_of_birth']);
    final name = row['name']?.toString().trim() ?? '';
    if (id == null || id.isEmpty || sex == null || dob == null) return null;
    return ChildProfile(
      id: id,
      name: name.isEmpty ? 'Baby' : name,
      sex: sex,
      dateOfBirth: dob,
      birthWeightKg: _double(row['birth_weight_kg']),
      birthLengthCm: _double(row['birth_length_cm']),
      placeOfBirth: _text(row['place_of_birth']),
      childHealthId: _text(row['child_health_id']),
      enteredByMother: (row['source']?.toString() ?? 'dawa_mom') == 'dawa_mom',
    );
  }
}

/// Vaccines and the six-monthly supplements share one schedule table.
enum ChildScheduleCategory { vaccine, vitaminA, deworming }

ChildScheduleCategory childScheduleCategoryFrom(Object? value) =>
    switch (value?.toString()) {
      'vitamin_a' => ChildScheduleCategory.vitaminA,
      'deworming' => ChildScheduleCategory.deworming,
      _ => ChildScheduleCategory.vaccine,
    };

@immutable
class VaccineScheduleEntry {
  const VaccineScheduleEntry({
    required this.vaccineCode,
    required this.vaccineName,
    required this.doseNumber,
    required this.doseLabel,
    required this.ageInDays,
    required this.displayOrder,
    this.category = ChildScheduleCategory.vaccine,
    this.maxAgeInDays,
  });

  final ChildScheduleCategory category;

  /// Oldest age at which the dose may still be given; null means no limit.
  final int? maxAgeInDays;
  bool get isSupplement => category != ChildScheduleCategory.vaccine;
  final String vaccineCode;
  final String vaccineName;
  final int doseNumber;
  final String doseLabel;
  final int ageInDays;
  final int displayOrder;

  String get key => '$vaccineCode#$doseNumber';

  /// Rows without an age, or rows that are inactive, never reach the app:
  /// the database policy hides inactive rows and this guard drops the rest.
  static VaccineScheduleEntry? fromMap(Map<String, dynamic> row) {
    final code = row['vaccine_code']?.toString();
    final dose = _int(row['dose_number']);
    final age = _int(row['age_in_days']);
    if (code == null || dose == null || age == null) return null;
    if (row['active'] == false) return null;
    return VaccineScheduleEntry(
      vaccineCode: code,
      vaccineName: row['vaccine_name']?.toString() ?? code,
      doseNumber: dose,
      doseLabel: row['dose_label']?.toString() ?? '$code $dose',
      ageInDays: age,
      displayOrder: _int(row['display_order']) ?? 0,
      category: childScheduleCategoryFrom(row['category']),
      maxAgeInDays: _int(row['max_age_in_days']),
    );
  }
}

@immutable
class ImmunizationRecord {
  const ImmunizationRecord({
    required this.id,
    required this.childId,
    required this.vaccineCode,
    required this.doseNumber,
    required this.dateGiven,
    this.facilityName,
    this.batchNumber,
    this.recordedByName,
    this.voidedAt,
  });

  final String id;
  final String childId;
  final String vaccineCode;
  final int doseNumber;
  final DateTime dateGiven;
  final String? facilityName;
  final String? batchNumber;
  final String? recordedByName;
  final DateTime? voidedAt;

  String get key => '$vaccineCode#$doseNumber';
  bool get isVoided => voidedAt != null;

  static ImmunizationRecord? fromMap(Map<String, dynamic> row) {
    final id = row['id']?.toString();
    final childId = row['child_id']?.toString();
    final code = row['vaccine_code']?.toString();
    final dose = _int(row['dose_number']);
    final date = parseChildDate(row['date_given']);
    if (id == null || childId == null || code == null || dose == null || date == null) {
      return null;
    }
    return ImmunizationRecord(
      id: id,
      childId: childId,
      vaccineCode: code,
      doseNumber: dose,
      dateGiven: date,
      facilityName: _text(row['facility_name']),
      batchNumber: _text(row['batch_number']),
      recordedByName: _text(row['recorded_by_name']),
      voidedAt: DateTime.tryParse(row['voided_at']?.toString() ?? ''),
    );
  }
}

enum MeasurementPosition { lying, standing }

@immutable
class GrowthMeasurement {
  const GrowthMeasurement({
    required this.id,
    required this.childId,
    required this.measuredOn,
    this.weightKg,
    this.lengthHeightCm,
    this.position,
    this.muacCm,
    this.headCircumferenceCm,
    this.facilityName,
    this.voidedAt,
  });

  final String id;
  final String childId;
  final DateTime measuredOn;
  final double? weightKg;
  final double? lengthHeightCm;
  final MeasurementPosition? position;
  final double? muacCm;
  final double? headCircumferenceCm;
  final String? facilityName;
  final DateTime? voidedAt;

  bool get isVoided => voidedAt != null;

  static GrowthMeasurement? fromMap(Map<String, dynamic> row) {
    final id = row['id']?.toString();
    final childId = row['child_id']?.toString();
    final date = parseChildDate(row['measured_on']);
    if (id == null || childId == null || date == null) return null;
    return GrowthMeasurement(
      id: id,
      childId: childId,
      measuredOn: date,
      weightKg: _double(row['weight_kg']),
      lengthHeightCm: _double(row['length_height_cm']),
      position: switch (row['measurement_position']?.toString()) {
        'lying' => MeasurementPosition.lying,
        'standing' => MeasurementPosition.standing,
        _ => null,
      },
      muacCm: _double(row['muac_cm']),
      headCircumferenceCm: _double(row['head_circumference_cm']),
      facilityName: _text(row['facility_name']),
      voidedAt: DateTime.tryParse(row['voided_at']?.toString() ?? ''),
    );
  }
}

DateTime childFifthBirthday(DateTime dob) =>
    DateTime(dob.year + 5, dob.month, dob.day);

DateTime? parseChildDate(Object? value) {
  if (value == null) return null;
  final parsed = value is DateTime ? value : DateTime.tryParse(value.toString());
  return parsed == null ? null : _dateOnly(parsed);
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

double? _double(Object? value) =>
    value == null ? null : double.tryParse(value.toString());

int? _int(Object? value) =>
    value == null ? null : int.tryParse(value.toString());

String? _text(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

/// A clinic visit the mother booked for a child (existing appointments,
/// linked through `child_appointment_links`).
@immutable
class ChildVisit {
  const ChildVisit({
    required this.appointmentId,
    required this.childId,
    required this.date,
    required this.status,
  });

  final String appointmentId;
  final String childId;
  final DateTime date;
  final String status;

  bool get isOpen => const {'pending', 'confirmed', 'rescheduled'}.contains(status);

  /// The date passed without the visit being completed or cancelled.
  bool missedOn(DateTime today) =>
      status == 'missed' || (isOpen && date.isBefore(today));

  bool upcomingOn(DateTime today) => isOpen && !date.isBefore(today);
}
