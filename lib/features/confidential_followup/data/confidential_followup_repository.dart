import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/config/dawa_release_features.dart';
import '/features/confidential_followup/domain/confidential_followup.dart';

/// Reads and writes the mother's confidential follow-up. Every table is
/// limited to her own rows by RLS. Nothing here is cached on the device.
class ConfidentialFollowupRepository {
  ConfidentialFollowupRepository({
    SupabaseClient? client,
    bool? buildFlag,
  })  : _client = client,
        _buildFlag =
            buildFlag ?? DawaReleaseFeatures.confidentialFollowupEnabled;

  SupabaseClient? _client;
  final bool _buildFlag;

  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  SupabaseClient get _supabase => _client ??= Supabase.instance.client;

  String? get _uid => _supabase.auth.currentUser?.id;

  /// Both the build flag and the server flag must be on. With the build flag
  /// off no request is made at all.
  Future<bool> enabled() async {
    if (!_buildFlag) return false;
    try {
      return await _supabase.rpc('confidential_followup_enabled') == true;
    } catch (_) {
      return false;
    }
  }

  Future<ConfidentialFollowup> load() async {
    if (!await enabled()) return ConfidentialFollowup.none;
    final uid = _uid;
    if (uid == null) return ConfidentialFollowup.none;
    final own = await _supabase
        .from('mother_private_health')
        .select('self_status')
        .eq('profile_id', uid)
        .maybeSingle();
    final rows = await _supabase
        .from('confidential_followup')
        .select('child_id,followup_active,next_step_key,next_visit_on')
        .eq('profile_id', uid);
    final list = (rows as List).whereType<Map>().toList();
    final childIds = [
      for (final r in list)
        if (r['child_id'] != null) r['child_id'].toString(),
    ];
    final names = <String, String>{};
    if (childIds.isNotEmpty) {
      final kids = await _supabase
          .from('children')
          .select('id,name')
          .inFilter('id', childIds);
      for (final k in (kids as List).whereType<Map>()) {
        names[k['id'].toString()] = k['name']?.toString() ?? 'Baby';
      }
    }
    return ConfidentialFollowup(
      selfStatus: own?['self_status']?.toString(),
      motherFollowup: list
          .any((r) => r['child_id'] == null && r['followup_active'] == true),
      children: [
        for (final r in list)
          if (r['child_id'] != null)
            ChildFollowup(
              childId: r['child_id'].toString(),
              name: names[r['child_id'].toString()] ?? 'Baby',
              active: r['followup_active'] == true,
              nextStepKey: r['next_step_key']?.toString(),
              nextVisitOn:
                  DateTime.tryParse(r['next_visit_on']?.toString() ?? ''),
            ),
      ],
    );
  }

  /// positive or negative. Shared with her clinic only while the feature is on.
  Future<void> saveSelfStatus(String status) async {
    assert(status == 'positive' || status == 'negative');
    final uid = _uid;
    if (uid == null) throw StateError('Signed out');
    await _supabase.from('mother_private_health').upsert({
      'profile_id': uid,
      'self_status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    changes.value++;
  }

  Future<void> removeSelfStatus() async {
    final uid = _uid;
    if (uid == null) throw StateError('Signed out');
    await _supabase
        .from('mother_private_health')
        .delete()
        .eq('profile_id', uid);
    changes.value++;
  }
}
