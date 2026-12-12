import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/clinic_visit.dart';

/// Visits booked for the mother by the clinic (synced from DawaClinician).
/// RLS returns only her own rows.
class ClinicVisitRepository {
  ClinicVisitRepository({SupabaseClient? client}) : _injected = client;

  final SupabaseClient? _injected;
  SupabaseClient get _client => _injected ?? Supabase.instance.client;

  /// The earliest scheduled visit from [today] on, or null.
  Future<ClinicVisit?> next(DateTime today) async {
    final day = DateTime(today.year, today.month, today.day);
    final rows = await _client
        .from('clinic_visits')
        .select('id,visit_date,start_time,clinic_name,visit_kind')
        .eq('status', 'scheduled')
        .gte('visit_date', day.toIso8601String().substring(0, 10))
        .order('visit_date')
        .order('start_time')
        .limit(1);
    final list = List<Map<String, dynamic>>.from(rows as List);
    return list.isEmpty ? null : ClinicVisit.fromRow(list.first);
  }
}
