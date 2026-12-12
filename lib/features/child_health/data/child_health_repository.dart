import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/backend/supabase/supabase_database.dart';
import '/features/child_health/domain/child_records.dart';
import '/features/child_health/domain/child_vaccine_card.dart';
import '/features/profile/data/health_profile_repository.dart';

/// Reads a mother's children and their clinic records, and saves the birth
/// details she is allowed to enter. Doses and measurements are never written
/// from Flutter: RLS grants only SELECT and the RPCs below check ownership.
class ChildHealthRepository {
  ChildHealthRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);
  static void notifyChanged() => changes.value++;

  static const _cacheKey = 'dawa_child_health_cache_v1';
  static const _childColumns =
      'id,name,sex,date_of_birth,birth_weight_kg,birth_length_cm,place_of_birth,source';

  /// Loads the mother's children and records. When the network or the server
  /// fails, the last records loaded on this phone are returned instead, with
  /// [ChildHealthSnapshot.cachedAt] set, so the Baby tab still works offline.
  Future<ChildHealthSnapshot> load() async {
    final userId = _client.auth.currentUser?.id;
    try {
      final rows = await _fetchRows();
      final ids = [for (final row in rows['children']!) row['id'].toString()];
      final visits =
          ids.isEmpty ? const <ChildVisit>[] : await _loadVisits(ids);
      if (userId != null) await _writeCache(userId, rows);
      return _snapshot(rows, visits);
    } catch (error) {
      final cached = userId == null ? null : await _readCache(userId);
      if (cached != null) return cached;
      rethrow;
    }
  }

  static const _growthColumns =
      'id,child_id,measured_on,weight_kg,length_height_cm,measurement_position,muac_cm,facility_name,voided_at';

  /// Growth rows with head circumference. The column arrives with migration
  /// 202612060001; until it is applied, load the rows without it.
  Future<dynamic> _measurements(List<String> ids) async {
    Future<dynamic> query(String columns) =>
        SupabaseDatabase.instance.runWithFreshSession(
          () => _client
              .from('child_growth_measurements')
              .select(columns)
              .inFilter('child_id', ids)
              .isFilter('voided_at', null)
              .order('measured_on', ascending: true),
        );
    try {
      return await query('$_growthColumns,head_circumference_cm');
    } on PostgrestException catch (error) {
      if (error.code != '42703') rethrow;
      return query(_growthColumns);
    }
  }

  Future<Map<String, List<Map<String, dynamic>>>> _fetchRows() async {
    List<Map<String, dynamic>> maps(dynamic value) => (value as List)
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();

    Future<dynamic> children(String columns) =>
        SupabaseDatabase.instance.runWithFreshSession(
          () => _client
              .from('children')
              .select(columns)
              .isFilter('archived_at', null)
              .order('date_of_birth', ascending: false),
        );
    dynamic childRows;
    try {
      childRows = await children('$_childColumns,child_health_id');
    } on PostgrestException catch (error) {
      // The Child Health ID column arrives with migration 202612010002. Until
      // it is applied, load the records without it instead of failing.
      if (error.code != '42703') rethrow;
      childRows = await children(_childColumns);
    }
    final kids = maps(childRows);
    if (kids.isEmpty) {
      return {
        'children': kids,
        'schedule': [],
        'immunizations': [],
        'measurements': []
      };
    }
    final ids = [for (final row in kids) row['id'].toString()];
    final results = await Future.wait<dynamic>([
      SupabaseDatabase.instance.runWithFreshSession(
        () => _client
            .from('child_vaccine_schedule')
            .select(
              'vaccine_code,vaccine_name,dose_number,dose_label,age_in_days,display_order,active,category,max_age_in_days',
            )
            .eq('active', true)
            .order('display_order', ascending: true),
      ),
      SupabaseDatabase.instance.runWithFreshSession(
        () => _client
            .from('child_immunizations')
            .select(
              'id,child_id,vaccine_code,dose_number,date_given,facility_name,batch_number,recorded_by_name,voided_at',
            )
            .inFilter('child_id', ids)
            .isFilter('voided_at', null),
      ),
      _measurements(ids),
    ]);
    return {
      'children': kids,
      'schedule': maps(results[0]),
      'immunizations': maps(results[1]),
      'measurements': maps(results[2]),
    };
  }

  static ChildHealthSnapshot _snapshot(
    Map<String, List<Map<String, dynamic>>> rows,
    List<ChildVisit> visits, {
    DateTime? cachedAt,
  }) {
    final children = rows['children']!
        .map(ChildProfile.fromMap)
        .whereType<ChildProfile>()
        .toList();
    if (children.isEmpty) return ChildHealthSnapshot.empty(cachedAt: cachedAt);
    return ChildHealthSnapshot(
      children: children,
      schedule: rows['schedule']!
          .map(VaccineScheduleEntry.fromMap)
          .whereType<VaccineScheduleEntry>()
          .toList(),
      immunizations: rows['immunizations']!
          .map(ImmunizationRecord.fromMap)
          .whereType<ImmunizationRecord>()
          .toList(),
      measurements: rows['measurements']!
          .map(GrowthMeasurement.fromMap)
          .whereType<GrowthMeasurement>()
          .toList(),
      visits: visits,
      cachedAt: cachedAt,
    );
  }

  /// The cache is per signed-in user and holds only what this mother can
  /// already read. It is replaced on every successful load.
  Future<void> _writeCache(
      String userId, Map<String, List<Map<String, dynamic>>> rows) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cacheKey,
        jsonEncode({
          'user': userId,
          'at': DateTime.now().toUtc().toIso8601String(),
          'rows': rows,
        }),
      );
    } catch (_) {
      // A full or unavailable store only means no offline copy.
    }
  }

  Future<ChildHealthSnapshot?> _readCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['user'] != userId) return null;
      final rows = {
        for (final entry in (json['rows'] as Map<String, dynamic>).entries)
          entry.key: [
            for (final row in entry.value as List)
              Map<String, dynamic>.from(row as Map),
          ],
      };
      return _snapshot(rows, const [],
          cachedAt: DateTime.parse(json['at'] as String).toLocal());
    } catch (_) {
      return null;
    }
  }

  /// Removes the offline copy, for sign-out.
  static Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
  }

  /// Visits are optional context: a failure never hides the vaccine card.
  Future<List<ChildVisit>> _loadVisits(List<String> childIds) async {
    try {
      final links = await SupabaseDatabase.instance.runWithFreshSession(
        () => _client
            .from('child_appointment_links')
            .select('appointment_id,child_id')
            .inFilter('child_id', childIds),
      );
      final byAppointment = {
        for (final row in (links as List).whereType<Map>())
          row['appointment_id'].toString(): row['child_id'].toString(),
      };
      if (byAppointment.isEmpty) return const [];
      final rows = await SupabaseDatabase.instance.runWithFreshSession(
        () => _client
            .from('appointments')
            .select('id,appointment_date,status')
            .inFilter('id', byAppointment.keys.toList()),
      );
      return [
        for (final row in (rows as List).whereType<Map>())
          if (parseChildDate(row['appointment_date']) != null)
            ChildVisit(
              appointmentId: row['id'].toString(),
              childId: byAppointment[row['id'].toString()]!,
              date: parseChildDate(row['appointment_date'])!,
              status: row['status']?.toString() ?? 'pending',
            ),
      ]..sort((a, b) => a.date.compareTo(b.date));
    } catch (_) {
      return const [];
    }
  }

  /// Links a visit booked from the vaccine card to the child it is for.
  Future<void> linkVisit(
      {required String appointmentId, required String childId}) async {
    try {
      await SupabaseDatabase.instance.runWithFreshSession(
        () => _client.rpc('link_child_appointment', params: {
          'p_appointment_id': appointmentId,
          'p_child_id': childId,
        }),
      );
      notifyChanged();
    } on PostgrestException catch (error) {
      throw ChildHealthException(_message(error));
    }
  }

  Future<String> recordBirth(ChildBirthDetails details) async {
    final error = details.validate(DateTime.now());
    if (error != null) throw ChildHealthException(error);
    try {
      final id = await SupabaseDatabase.instance.runWithFreshSession(
        () => _client.rpc('record_child_birth', params: details.toParams()),
      );
      notifyChanged();
      HealthProfileRepository.notifyChanged();
      return id.toString();
    } on PostgrestException catch (error) {
      throw ChildHealthException(_message(error));
    }
  }

  Future<void> updateBirth(String childId, ChildBirthDetails details) async {
    final error = details.validate(DateTime.now());
    if (error != null) throw ChildHealthException(error);
    try {
      await SupabaseDatabase.instance.runWithFreshSession(
        () => _client.rpc(
          'update_child_birth_details',
          params: {'p_child_id': childId, ...details.toParams()},
        ),
      );
      notifyChanged();
    } on PostgrestException catch (error) {
      throw ChildHealthException(_message(error));
    }
  }

  /// The database RPCs raise short, patient-safe messages for validation
  /// (22023) and ownership (42501) problems. Anything else stays generic.
  static String _message(PostgrestException error) {
    if (error.code == '22023' ||
        error.code == '42501' ||
        error.code == 'P0001') {
      return error.message;
    }
    if (kDebugMode) {
      debugPrint('[ChildHealth] Save failed (${error.code ?? 'unknown'}).');
    }
    return 'Your baby’s details could not be saved. Check your connection and try again.';
  }
}

@immutable
class ChildBirthDetails {
  const ChildBirthDetails({
    required this.name,
    required this.sex,
    required this.dateOfBirth,
    required this.birthWeightKg,
    this.birthLengthCm,
    this.placeOfBirth,
  });

  final String name;
  final ChildSex? sex;
  final DateTime? dateOfBirth;
  final double? birthWeightKg;
  final double? birthLengthCm;
  final String? placeOfBirth;

  /// Mirrors `validate_child_birth_details` so the form can explain a problem
  /// before a network round trip. The database remains the authority.
  String? validate(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (name.trim().isEmpty) return 'Enter your baby’s name.';
    if (name.trim().length > 80) return 'Use a shorter name.';
    if (sex == null) return 'Choose your baby’s sex.';
    final dob = dateOfBirth;
    if (dob == null) return 'Enter the date of birth.';
    if (dob.isAfter(today)) return 'Date of birth cannot be in the future.';
    if (!DateTime(dob.year + 5, dob.month, dob.day).isAfter(today)) {
      return 'Baby mode follows children under 5 years.';
    }
    final weight = birthWeightKg;
    if (weight == null || weight < 0.3 || weight > 7) {
      return 'Birth weight must be between 0.3 and 7 kg.';
    }
    final length = birthLengthCm;
    if (length != null && (length < 20 || length > 65)) {
      return 'Birth length must be between 20 and 65 cm.';
    }
    return null;
  }

  Map<String, dynamic> toParams() => {
        'p_name': name.trim(),
        'p_sex': sex == ChildSex.female ? 'female' : 'male',
        'p_date_of_birth': _dateId(dateOfBirth!),
        'p_birth_weight_kg': birthWeightKg,
        'p_birth_length_cm': birthLengthCm,
        'p_place_of_birth': (placeOfBirth?.trim().isEmpty ?? true)
            ? null
            : placeOfBirth!.trim(),
      };

  static String _dateId(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

@immutable
class ChildHealthSnapshot {
  const ChildHealthSnapshot({
    required this.children,
    required this.schedule,
    required this.immunizations,
    required this.measurements,
    this.visits = const [],
    this.cachedAt,
  });

  const ChildHealthSnapshot.empty({this.cachedAt})
      : children = const [],
        schedule = const [],
        immunizations = const [],
        measurements = const [],
        visits = const [];

  /// Set when these records come from the copy saved on this phone because
  /// the latest load failed; null for live data.
  final DateTime? cachedAt;

  final List<ChildProfile> children;
  final List<VaccineScheduleEntry> schedule;
  final List<ImmunizationRecord> immunizations;
  final List<GrowthMeasurement> measurements;
  final List<ChildVisit> visits;

  ChildVisit? upcomingVisitFor(ChildProfile child, DateTime today) {
    for (final visit in visits) {
      if (visit.childId == child.id && visit.upcomingOn(today)) return visit;
    }
    return null;
  }

  ChildVisit? missedVisitFor(ChildProfile child, DateTime today) {
    ChildVisit? latest;
    for (final visit in visits) {
      if (visit.childId == child.id && visit.missedOn(today)) latest = visit;
    }
    return latest;
  }

  bool get hasChildren => children.isNotEmpty;

  List<ChildProfile> activeChildren(DateTime today) =>
      children.where((child) => child.isActiveOn(today)).toList();

  ChildProfile? byId(String? id) {
    for (final child in children) {
      if (child.id == id) return child;
    }
    return null;
  }

  ChildVaccineCard vaccineCardFor(ChildProfile child, DateTime today) =>
      ChildVaccineCard.build(
        child: child,
        schedule: schedule,
        records: immunizations,
        today: today,
        overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays,
      );

  /// Vitamin A and deworming rounds for the same child.
  ChildVaccineCard supplementCardFor(ChildProfile child, DateTime today) =>
      ChildVaccineCard.build(
        child: child,
        schedule: schedule,
        records: immunizations,
        today: today,
        categories: const {
          ChildScheduleCategory.vitaminA,
          ChildScheduleCategory.deworming,
        },
        overdueGraceDays: ChildVaccineRules.motherOverdueGraceDays,
      );

  List<GrowthMeasurement> measurementsFor(ChildProfile child) =>
      measurements.where((m) => m.childId == child.id && !m.isVoided).toList()
        ..sort((a, b) => a.measuredOn.compareTo(b.measuredOn));
}

class ChildHealthException implements Exception {
  const ChildHealthException(this.message);

  final String message;

  @override
  String toString() => message;
}
