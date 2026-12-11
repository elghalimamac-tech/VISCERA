import 'package:supabase_flutter/supabase_flutter.dart';

class OperativeReportDraftStore {
  OperativeReportDraftStore(this.hospitalId);
  final String hospitalId;
  SupabaseClient get _client => Supabase.instance.client;
  String _user() {
    final user = _client.auth.currentUser;
    if (user == null || _client.auth.currentSession == null) {
      throw StateError('Session requise');
    }
    return user.id;
  }

  Future<List<Map<String, dynamic>>> load() async {
    final user = _user();
    final rows = await _client.from('operative_report_drafts')
        .select('id,answers,updated_at')
        .eq('hospital_id', hospitalId).eq('author_id', user)
        .order('updated_at', ascending: false).limit(500);
    if (_user() != user) throw StateError('Session modifiée');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> save({
    required Map<String, String> answers,
    required String report,
    String? id,
    String? expectedUpdatedAt,
  }) async {
    final user = _user();
    final data = <String, dynamic>{
      'answers': answers,
      'report_text': report,
      'schema_version': 1,
    };
    final Map<String, dynamic> row;
    if (id == null) {
      row = await _client.from('operative_report_drafts')
          .insert({...data, 'hospital_id': hospitalId})
          .select('id,updated_at').single();
    } else {
      if (expectedUpdatedAt == null) throw StateError('Version manquante');
      row = await _client.from('operative_report_drafts')
          .update({...data, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', id).eq('hospital_id', hospitalId).eq('author_id', user)
          .eq('updated_at', expectedUpdatedAt).select('id,updated_at').single();
    }
    if (_user() != user) throw StateError('Session modifiée');
    return row;
  }
}
