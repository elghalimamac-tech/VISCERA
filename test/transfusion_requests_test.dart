import 'package:flutter_test/flutter_test.dart';
import 'package:viscera/transfusion_requests.dart';

void main() {
  Map<String, dynamic> complete() => {
    'stamped':true, 'followup':true, 'navette':true,
    'group1':'A+', 'sample1':'REF1', 'date1':'2026-12-15', 'lab1':true,
    'group2':'A+', 'sample2':'REF2', 'date2':'2026-12-15', 'lab2':true,
    'rai':'Negative', 'raiRef':'LAB3', 'raiDate':'2026-12-15', 'raiReviewed':true,
  };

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
