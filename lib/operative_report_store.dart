import 'package:supabase_flutter/supabase_flutter.dart';

class OperativeReportDraftStore {
  OperativeReportDraftStore(this.hospitalId,{this.patientRef,this.shared=false});
  final String hospitalId;
  final String? patientRef;
  final bool shared;
  bool get _team=>shared||patientRef!=null;
  String get _table=>_team?'patient_operative_reports':'operative_report_drafts';
  SupabaseClient get _client => Supabase.instance.client;
  String _user() {
    final user = _client.auth.currentUser;
    if (user == null || _client.auth.currentSession == null) throw StateError('Session requise');
    return user.id;
  }
  Future<List<Map<String, dynamic>>> load() async {
    final user = _user();
    final all=<Map<String,dynamic>>[];
    for(int start=0;;start+=500){
      var query=_client.from(_table).select(_team?'id,patient_ref,answers,updated_at,author_id,updated_by':'id,answers,updated_at').eq('hospital_id',hospitalId);
      if(!_team)query=query.eq('author_id',user);
      if(patientRef!=null)query=query.eq('patient_ref',patientRef!);
      final rows=await query.order('updated_at',ascending:false).order('id').range(start,start+499);
      if (_user() != user) throw StateError('Session modifiée');
      all.addAll(List<Map<String,dynamic>>.from(rows));
      if(rows.length<500)return all;
    }
  }
  Future<Map<String, dynamic>> save({
    required Map<String, String> answers,required String report,
    String? id,String? expectedUpdatedAt,
  }) async {
    final user = _user();
    if(_team&&patientRef==null)throw StateError('Dossier requis');
    final data=<String,dynamic>{'answers':answers,'report_text':report,'schema_version':1};
    final Map<String,dynamic> row;
    if(id==null){
      row=await _client.from(_table).insert({...data,'hospital_id':hospitalId,if(_team)'patient_ref':patientRef}).select('id,updated_at').single();
    }else{
      if(expectedUpdatedAt==null)throw StateError('Version manquante');
      var query=_client.from(_table).update({...data,if(!_team)'updated_at':DateTime.now().toUtc().toIso8601String()}).eq('id',id).eq('hospital_id',hospitalId).eq('updated_at',expectedUpdatedAt);
      if(_team)query=query.eq('patient_ref',patientRef!);else query=query.eq('author_id',user);
      row=await query.select('id,updated_at').single();
    }
    if(_user()!=user)throw StateError('Session modifiée');
    return row;
  }
}
