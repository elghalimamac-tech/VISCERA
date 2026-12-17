import 'package:flutter_test/flutter_test.dart';
import 'package:viscera/transfusion_requests.dart';
import 'package:viscera/models.dart';

void main() {
  Map<String, dynamic> complete() => {
    'stamped':true, 'followup':true, 'navette':true,
    'group1':'A+', 'sample1':'REF1', 'date1':'2026-12-15', 'lab1':true,
    'group2':'A+', 'sample2':'REF2', 'date2':'2026-12-15', 'lab2':true,
    'rai':'Negative', 'raiRef':'LAB3', 'raiDate':'2026-12-15', 'raiReviewed':true,
  };

  test('demandes possibles à chaque étape du parcours clinique actif', () {
    for (final stage in [CaseStage.scheduled, CaseStage.preoperative,
        CaseStage.inTheatre, CaseStage.postoperative, CaseStage.dischargeReady]) {
      expect(canCreateTransfusionRequest(stage, serverRecord:true), isTrue,
        reason: stage.name);
      expect(canCreateTransfusionRequest(stage, serverRecord:false), isFalse);
    }
    for (final stage in [CaseStage.discharged, CaseStage.notAdmitted]) {
      expect(canCreateTransfusionRequest(stage, serverRecord:true), isFalse);
    }
  });
  test('envoi déclaré change seulement les états de transmission initiaux', () {
    expect(transfusionTransmissionStatus('Brouillon', false), 'Brouillon');
    expect(transfusionTransmissionStatus('Brouillon', true), 'Transmise');
    expect(transfusionTransmissionStatus('Transmise', false), 'Brouillon');
    expect(transfusionTransmissionStatus('Transmise', true), 'Transmise');
    expect(transfusionTransmissionStatus('Livree', false), 'Livree');
    expect(transfusionTransmissionStatus('Annulee', true), 'Annulee');
  });
  test('attestations indépendantes des contrôles individuels', () {
    final data = {'documentsVerified': true, 'requestSent': true};
    final request = TransfusionRequest({'details': data});
    expect(request.documentsVerified, isTrue);
    expect(request.requestSent, isTrue);
    expect(transfusionWarnings('CGR', request.details), isNotEmpty);
    final unconfirmed = TransfusionRequest({'details': {}});
    expect(unconfirmed.documentsVerified, isFalse);
    expect(unconfirmed.requestSent, isFalse);
  });
  test('une demande vide ne valide aucun contrôle', () {
    final warnings = transfusionWarnings('CGR', {});
    expect(warnings, hasLength(7));
  });
  test('documents et bilans renseignés ne signalent pas de manque', () {
    expect(transfusionWarnings('CGR', complete()), isEmpty);
  });
  test('discordance et références identiques restent signalées', () {
    final data = complete();
    data['group2'] = 'O+'; data['sample2'] = 'ref1';
    final warnings = transfusionWarnings('CGR', data);
    expect(warnings.any((w) => w.contains('Discordance')), isTrue);
    expect(warnings.any((w) => w.contains('identiques')), isTrue);
  });
  test('RAI positive ou validité non vérifiée restent signalées', () {
    final data = complete();
    data['rai'] = 'Positive'; data['raiReviewed'] = false;
    expect(transfusionWarnings('CGR', data), hasLength(2));
  });
  test('un résultat de groupage non vérifié est signalé', () {
    final data = complete()..['lab2']=false;
    expect(transfusionWarnings('CGR', data).single, contains('2e détermination'));
  });
}
