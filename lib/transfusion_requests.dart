import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';

const transfusionProducts = <String, String>{
  'CGR': 'CGR · Concentrés de globules rouges',
  'PFC': 'PFC · Plasma frais congelé',
  'PLAQUETTES': 'Concentrés plaquettaires',
  'AUTRE': 'Autre produit sanguin labile',
};
const transfusionUrgencies = <String, String>{
  'Programmee': 'Programmée', 'Urgente': 'Urgente', 'Urgence vitale': 'Urgence vitale',
};
const transfusionStatuses = <String, String>{
  'Brouillon': 'Brouillon', 'Transmise': 'Transmise',
  'Livraison partielle': 'Livraison partielle', 'Livree': 'Livrée',
  'Cloturee': 'Clôturée', 'Annulee': 'Annulée',
};
const transfusionDocuments = <String, String>{
  'stamped': 'Demande de sang cachetée et signée',
  'followup': 'Fiche de suivi transfusionnel',
  'navette': 'Fiche navette',
};
const bloodGroups = ['A+', 'A−', 'B+', 'B−', 'AB+', 'AB−', 'O+', 'O−'];

/// Tous les stades du parcours clinique actif, y compris avant admission,
/// au bloc et avant la sortie. Archives/exclusions : consultation seulement.
bool canCreateTransfusionRequest(CaseStage stage, {required bool serverRecord}) =>
  serverRecord && stage != CaseStage.discharged && stage != CaseStage.notAdmitted;

class TransfusionRequest {
  const TransfusionRequest(this.row);
  final Map<String, dynamic> row;
  String get id => row['id'] as String;
  String get product => row['product'] as String;
  int get quantity => row['quantity'] as int;
  String get status => row['status'] as String;
  String get updatedAt => row['updated_at'] as String;
  String get createdAt => row['created_at'] as String;
  Map<String, dynamic> get details => Map<String, dynamic>.from(row['details'] as Map);
  bool get documentsVerified => details['documentsVerified'] == true;
  bool get requestSent => details['requestSent'] == true;
  List<String> get warnings => transfusionWarnings(product, details);
}

/// Les deux étapes administratives sont indépendantes. Un envoi déclaré
/// reste traçable même si des contrôles documentaires sont encore en attente.
String transfusionTransmissionStatus(String status, bool sent) {
  if (status == 'Brouillon' && sent) return 'Transmise';
  if (status == 'Transmise' && !sent) return 'Brouillon';
  return status;
}

/// Aide documentaire, PAS un avis de compatibilité ni une autorisation.
/// L'application ne fixe aucune durée de validité d'une RAI.
List<String> transfusionWarnings(String product, Map<String, dynamic> details) {
  String value(String key) => (details[key] ?? '').toString().trim();
  bool present(String key) => value(key).isNotEmpty;
  final warnings = <String>[
    for (final d in transfusionDocuments.entries)
      if (details[d.key] != true) d.value + ' : à vérifier',
  ];
  final d1 = bloodGroups.contains(value('group1')) && present('sample1') && present('date1') && details['lab1'] == true;
  final d2 = bloodGroups.contains(value('group2')) && present('sample2') && present('date2') && details['lab2'] == true;
  if (!d1) warnings.add('1re détermination : non documentée complètement');
  if (!d2) warnings.add('2e détermination : non documentée complètement');
  if (d1 && d2 && value('sample1').toLowerCase() == value('sample2').toLowerCase()) {
    warnings.add('Références identiques : vérifier les deux prélèvements distincts');
  }
  if (d1 && d2 && value('group1') != value('group2')) {
    warnings.add('Discordance des groupages : contrôle laboratoire requis');
  }
  if (!['Negative', 'Positive'].contains(value('rai')) || !present('raiRef') || !present('raiDate')) {
    warnings.add('RAI : résultat ou référence/date non renseigné');
  }
  if (value('rai') == 'Positive') warnings.add('RAI positive : avis immuno-hématologique requis');
  if (product == 'CGR' && details['raiReviewed'] != true) {
    warnings.add('RAI : validité à confirmer selon procédure locale');
  }
  return warnings;
}

class TransfusionStore {
  TransfusionStore(this.hospitalId, this.patientRef);
  final String hospitalId, patientRef;
  SupabaseClient get _client => Supabase.instance.client;
  String _user() {
    final user = _client.auth.currentUser;
    if (user == null || _client.auth.currentSession == null) throw StateError('Session requise');
    return user.id;
  }
  Future<List<String>> _refs(String user) async {
    final r = await _client.rpc('viscera_transfusion_refs', params: {
      'p_hospital': hospitalId, 'p_ref': patientRef,
    });
    if (_user() != user) throw StateError('Session modifiée');
    final result = List<String>.from(r as List);
    if (result.isEmpty) throw StateError('Dossier introuvable');
    return result;
  }
  Future<List<TransfusionRequest>> load() async {
    final user = _user();
    final refs = await _refs(user);
    final result = <TransfusionRequest>[];
    for (var start = 0;; start += 200) {
      final rows = await _client.from('patient_transfusion_requests').select()
          .eq('hospital_id', hospitalId).inFilter('patient_ref', refs)
          .order('created_at', ascending: false).order('id').range(start, start + 199);
      if (_user() != user) throw StateError('Session modifiée');
      result.addAll(rows.map((r) => TransfusionRequest(Map<String, dynamic>.from(r))));
      if (rows.length < 200) return result;
    }
  }
  Future<void> save({required String product, required int quantity, required String urgency,
      required String status, required Map<String, dynamic> details, TransfusionRequest? previous}) async {
    final user = _user();
    final refs = await _refs(user);
    final data = {'quantity': quantity, 'urgency': urgency,
      'status': transfusionTransmissionStatus(status, details['requestSent'] == true), 'details': details};
    if (previous == null) {
      await _client.from('patient_transfusion_requests').insert({
        ...data, 'product': product, 'hospital_id': hospitalId, 'patient_ref': refs.first,
      }).select('id').single();
    } else {
      await _client.from('patient_transfusion_requests').update(data)
          .eq('id', previous.id).eq('hospital_id', hospitalId)
          .inFilter('patient_ref', refs).eq('updated_at', previous.updatedAt).select('id').single();
    }
    if (_user() != user) throw StateError('Session modifiée');
  }
}
