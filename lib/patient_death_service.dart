import 'package:supabase_flutter/supabase_flutter.dart';

class PatientDeathService {
  SupabaseClient get _client => Supabase.instance.client;
  static bool supported(String id) => RegExp(r'^(BLOC-[0-9]+|MANUAL-[0-9a-fA-F-]{36})$').hasMatch(id);
  String _user() {
    final user = _client.auth.currentUser;
    if (user == null || _client.auth.currentSession == null) throw StateError('Session requise');
    return user.id;
  }
  Future<Map<String, dynamic>?> find(String patientRef) async {
    final user = _user();
    final row = await _client.from('patient_death_reports').select('patient_ref,death_date,reason,reported_at')
      .eq('hospital_id','huim6').eq('patient_ref',patientRef).maybeSingle();
    if (_user() != user) throw StateError('Session modifiée');
    return row;
  }
  Future<Map<String, String>> dates() async {
    final user = _user();
    final result = <String,String>{};
    for (int start=0;;start+=500) {
      final rows = await _client.from('patient_death_reports').select('patient_ref,death_date')
        .eq('hospital_id','huim6').order('patient_ref').range(start,start+499);
      if (_user() != user) throw StateError('Session modifiée');
      for (final row in rows) { result[row['patient_ref'] as String] = row['death_date'] as String; }
      if (rows.length<500) return result;
    }
  }
  Future<void> declare(String patientRef, String date, String reason) async {
    _user();
    if (!supported(patientRef) || reason.trim().isEmpty) throw StateError('Dossier ou cause manquants');
    await _client.from('patient_death_reports').insert({
      'hospital_id':'huim6','patient_ref':patientRef,'death_date':date,'reason':reason.trim(),
    });
  }
}
