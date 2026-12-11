import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'package:share_plus/share_plus.dart';
import '../operative_report_store.dart';
import '../operative_registry_choices.dart';

/// Prototype isolé : aucune lecture ou écriture clinique, aucune donnée réelle.
class OperativeRegistryPreview extends StatefulWidget {
  const OperativeRegistryPreview({super.key, this.hospitalId, this.patientRef, this.patientName, this.operationDate, this.startNew=false});
  final bool startNew;
  final String? patientRef, patientName, operationDate;
  final String? hospitalId;
  @override
  State<OperativeRegistryPreview> createState() => _OperativeRegistryPreviewState();
}

const _sections = <String, List<String>>{
  'Préopératoire': ['Indication', 'ASA', 'Contexte'],
  'Intervention': ['Intervention', 'Opérateur fictif', 'Aides fictifs', 'Anesthésiste fictif', 'Anesthésie', 'Installation', 'Préparation et dispositifs', 'Voie d’abord', 'Incision / accès', 'Pression du PNP (mmHg)', 'Trocarts'],
  'Exploration et geste': ['Constatations', 'Gestes réalisés', 'Pièces opératoires', 'Anatomopathologie', 'Drainage', 'Type et site du drainage'],
  'Fin d’intervention': ['Hémostase', 'Compte des textiles', 'Fermeture et pansement', 'Pertes sanguines (mL)', 'Événements peropératoires', 'Consignes postopératoires'],
};
final _choices = <String, List<String>>{
  'ASA': ['I', 'II', 'III', 'IV', 'V', 'Non renseigné'],
  'Contexte': ['Programmé', 'Urgence'],
  'Intervention': [..._templates.keys],
  'Anesthésie': ['Générale', 'Rachianesthésie', 'Locorégionale', 'Locale', 'Autre'],
  'Voie d’abord': ['Cœlioscopie', 'Laparotomie', 'Robot-assistée', 'Conversion', 'Abord cervical', 'Abord inguinal', 'Autre'],
  'Drainage': ['Oui', 'Non', 'Non renseigné'],
  'Latéralité': ['Droite', 'Gauche', 'Bilatérale', 'Non applicable', 'Non renseigné'],
  'Compte des textiles': ['Correct', 'Discordance — à préciser', 'Non renseigné'],
  'Anatomopathologie': ['Adressée', 'Non adressée', 'Non applicable', 'Non renseigné'],
  'Événements peropératoires': ['Aucun constaté', 'Oui — à préciser dans les gestes', 'Non renseigné'],
};
const _required = ['Indication', 'ASA', 'Contexte', 'Intervention', 'Opérateur fictif',
  'Anesthésie', 'Voie d’abord', 'Constatations', 'Gestes réalisés',
  'Événements peropératoires', 'Consignes postopératoires'];
// Libellés abstraits des modèles du service ; aucune donnée de patient,
// aucun nom ni constat opératoire importé. Tous les champs sont à confirmer.
const _templates = <String, List<String>>{
  'Cholécystectomie': ['Aspect de la vésicule', 'Identification des éléments cystiques', 'Artère et canal cystiques', 'Sens de dissection', 'Bilistase', 'Extraction'],
  'Appendicectomie': ['Aspect et base appendiculaires', 'Épanchement / abcès', 'Mésoappendice', 'Traitement de la base', 'Extraction'],
  'Iléohémicolectomie droite': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Structures identifiées', 'Résection', 'Anastomose : type et technique', 'Extraction'],
  'Résection colorectale': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Structures identifiées', 'Motif de conversion', 'Résection', 'Anastomose : type et technique', 'Épreuve d’étanchéité', 'Stomie'],
  'Hernie inguinale — TAPP': ['Latéralité', 'Type et contenu herniaires', 'Sac et structures identifiées', 'Prothèse : matériau et dimensions', 'Fixation de la prothèse', 'Fermeture péritonéale'],
  'Hernie inguinale — Lichtenstein': ['Latéralité', 'Type et contenu herniaires', 'Sac et structures identifiées', 'Prothèse : matériau et dimensions', 'Fixation de la prothèse'],
  'Éventration par plaque': ['Siège et contenu pariétaux', 'Fermeture du défect', 'Prothèse : matériau et dimensions', 'Fixation de la prothèse'],
  'Duodénopancréatectomie céphalique': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Résection', 'Montage digestif', 'Anastomose pancréatique', 'Anastomose biliaire', 'Anastomose digestive'],
  'Gastrectomie totale': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Résection', 'Montage digestif', 'Anastomose digestive', 'Épreuve d’étanchéité', 'Jéjunostomie'],
  'Sleeve gastrectomie': ['Calibrage gastrique', 'Libération gastrique', 'Agrafage', 'Hémostase de la tranche', 'Extraction'],
  'Thyroïdectomie totale': ['Structures identifiées', 'Pédicules thyroïdiens', 'Résection'],
  'Raphie de perforation gastroduodénale': ['Siège et taille de la perforation', 'Aspect des berges', 'Épanchement / abcès', 'Biopsie', 'Raphie', 'Épiplooplastie', 'Toilette péritonéale'],
  'Hémicolectomie gauche': ['Bilan d’exploration oncologique', 'Stomie préexistante', 'Pédicules et curage', 'Structures identifiées', 'Mobilisation colique', 'Résection', 'Anastomose : type et technique', 'Épreuve d’étanchéité'],
  'Colectomie totale': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Mobilisation colique', 'Résection', 'Anastomose : type et technique', 'Extraction'],
  'Coloproctectomie totale': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Résection', 'Réservoir iléal', 'Temps périnéal', 'Anastomose iléoanale', 'Stomie', 'Gestes associés'],
  'Hernie inguinale — TEP': ['Latéralité', 'Espace extrapéritonéal', 'Type et contenu herniaires', 'Sac et structures identifiées', 'Prothèse : matériau et dimensions', 'Fixation de la prothèse'],
  'Hernie ombilicale par plaque': ['Siège et contenu pariétaux', 'Nombre et taille des orifices', 'Fermeture du défect', 'Prothèse : matériau et dimensions', 'Fixation de la prothèse'],
  'Splénectomie totale': ['Aspect de la rate et adhérences', 'Pédicule splénique', 'Résection', 'Gestes associés'],
  'Cytoréduction et CHIP': ['Exploration péritonéale', 'Sites de péritonectomie', 'Organes réséqués', 'Technique CHIP', 'Durée de CHIP', 'Sites de drainage'],
  'Double dérivation biliodigestive et gastro-jéjunale': ['Bilan d’exploration oncologique', 'Montage digestif', 'Anastomose biliaire', 'Anastomose digestive', 'Prélèvements bactériologiques'],
  'Kyste hydatique hépatique': ['Nombre, siège et taille des kystes', 'Contenu et communication des kystes', 'Fistule biliaire', 'Geste sur les kystes', 'Cholangiographie', 'Gestes associés'],
  'Amputation abdominopérinéale': ['Bilan d’exploration oncologique', 'Pédicules et curage', 'Structures identifiées', 'Temps abdominal', 'Temps périnéal', 'Stomie'],
  'Hartmann': ['Exploration et contamination', 'Motif de conversion', 'Pédicules et curage', 'Structures identifiées', 'Résection', 'Stomie', 'Toilette péritonéale'],
  'Autre': [],
};
final _specificFields = _templates.values.expand((v) => v).toSet().toList();
final _fields = [..._sections.values.expand((v) => v), ..._specificFields];
final _csvFields = [..._fields, ...registryChoiceCatalog.keys.map((f) => '$f — précision')];
const _exclusiveGroups = <String, List<List<String>>>{
  'Aspect et base appendiculaires': [['Base saine', 'Base inflammatoire', 'Base nécrotique']],
  'Anastomose : type et technique': [['Termino-terminale', 'Termino-latérale', 'Latéro-terminale', 'Latéro-latérale'], ['Manuelle', 'Mécanique'], ['Intracorporelle', 'Extracorporelle']],
  'Stomie': [['Iléostomie', 'Colostomie'], ['Terminale', 'Latérale'], ['De protection', 'Définitive']],
  'Type et contenu herniaires': [['Directe', 'Indirecte', 'Mixte'], ['Sac vide', 'Épiploon', 'Grêle', 'Côlon']],
  'Sac et structures identifiées': [['Sac réduit', 'Sac réséqué']],
};


class _OperativeRegistryPreviewState extends State<OperativeRegistryPreview> {
  final Map<String, String> _values = {};
  final List<Map<String, String>> _records = [];
  int _section = 0;
  int _view = 0;
  int _revision = 0;
  int? _recordIndex;
  bool get _connected => widget.hospitalId != null;
  late final OperativeReportDraftStore? _remote = _connected ? OperativeReportDraftStore(widget.hospitalId!,patientRef:widget.patientRef) : null;
  final List<Map<String, dynamic>> _remoteRows = [];
  bool _busy = false;
  bool _loadFailed = false;
  StreamSubscription<AuthState>? _authSubscription;
  String? _sessionUser;
  bool _sessionLost = false;
  @override
  void initState() {
    super.initState();
    if (_connected) {
      final auth = Supabase.instance.client.auth;
      _sessionUser = auth.currentUser?.id;
      _sessionLost = _sessionUser == null || auth.currentSession == null;
      _authSubscription = auth.onAuthStateChange.listen((state) {
        if (!mounted) return;
        if (state.session?.user.id != _sessionUser || state.session == null) {
          setState(() {
            _sessionLost = true;
            _values.clear(); _records.clear(); _remoteRows.clear();
            _recordIndex = null;
          });
        }
      });
      if (!_sessionLost) _loadRemote();
    }
  }
  @override
  void dispose() { _authSubscription?.cancel(); super.dispose(); }
  void _seedIdentity(){if(widget.patientRef!=null)_values['Identité / référence patient']=widget.patientName??widget.patientRef!;}
  void _seedPatient(){
    if(widget.patientRef!=null){
      _values['Identité / référence patient']=widget.patientName??widget.patientRef!;
      _values['Date opératoire']=widget.operationDate??'';
    }
  }
  Future<void> _loadRemote() async {
    setState(() { _busy = true; _loadFailed = false; });
    try {
      final rows = await _remote!.load();
      final answers = rows.map((r) => Map<String, String>.from(r['answers'] as Map)).toList();
      if (!mounted || _sessionLost) return;
      setState(() { _records..clear()..addAll(answers); _remoteRows..clear()..addAll(rows); _recordIndex = null; _values.clear(); _seedPatient(); _revision++; if(widget.patientRef!=null)_view=widget.startNew||rows.isEmpty?0:2; });
    } catch (_) { if (mounted) setState(() => _loadFailed = true); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  List<String> get _activeSpecific => _templates[_values['Intervention']] ?? const [];
  List<String> get _mandatory => [..._required, if (_connected) ...['Identité / référence patient', 'Date opératoire'], if (_activeSpecific.contains('Latéralité')) 'Latéralité'];
  int get _filled => _mandatory.where(_isFilled).length;
  bool _isFilled(String field) {
    final v = _values[field]?.trim() ?? '';
    return v.isNotEmpty && v != 'Non renseigné' && !(field == 'Latéralité' && v == 'Non applicable');
  }
  String _displayField(String field) => _connected ? field.replaceAll(' fictifs', '').replaceAll(' fictif', '') : field;
  String _value(String key) {
    final value = _values[key]?.trim() ?? '';
    final detail = _values['$key — précision']?.trim() ?? '';
    return [if (value.isNotEmpty) value, if (detail.isNotEmpty) detail].isEmpty
        ? 'Non renseigné' : [if (value.isNotEmpty) value, if (detail.isNotEmpty) detail].join(' — ');
  }
  bool get _missingOther => registryChoiceCatalog.keys.any((field) =>
      (_values[field] ?? '').split(' ; ').contains('Autre') &&
      (_values['$field — précision']?.trim().isEmpty ?? true));
  void _choose(String field, String option, bool selected, bool multi) {
    setState(() {
      final old = (_values[field] ?? '').split(' ; ').where((v) => v.isNotEmpty).toSet();
      if (!selected) {
        old.remove(option);
      } else if (!multi) {
        old..clear()..add(option);
      } else {
        if (option == 'Non renseigné' || option == 'Non applicable') {
          old.clear();
        } else {
          old.removeAll(['Non renseigné', 'Non applicable']);
          for (final group in _exclusiveGroups[field] ?? const <List<String>>[]) {
            if (group.contains(option)) {
              // Sac vide est exclusif des contenus, qui peuvent coexister.
              if (field == 'Type et contenu herniaires' && group.contains('Sac vide')) {
                if (option == 'Sac vide') { old.removeAll(group); }
                else { old.remove('Sac vide'); }
              } else { old.removeAll(group); }
            }
          }
        }
        old.add(option);
      }
      _values[field] = old.join(' ; ');
    });
  }
  Widget _structuredField(String field, String label, List<String> choices) {
    final selected = (_values[field] ?? '').split(' ; ').toSet();
    final multi = registryMultiFields.contains(field);
    return Padding(padding: const EdgeInsets.only(bottom: 18), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.titleMedium),
        Text(multi ? 'Plusieurs choix possibles' : 'Un seul choix',
            style: const TextStyle(color: VColors.muted, fontSize: 12)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final option in {...choices, 'Autre', 'Non renseigné', 'Non applicable'})
            FilterChip(label: Text(option), selected: selected.contains(option),
              onSelected: (v) => _choose(field, option, v, multi)),
        ]),
        const SizedBox(height: 8),
        TextFormField(key: ValueKey('$_revision-$field-detail'),
          initialValue: _values['$field — précision'],
          decoration: InputDecoration(labelText: selected.contains('Autre') ? 'Préciser (obligatoire)' : 'Précision facultative'),
          onChanged: (v) => setState(() => _values['$field — précision'] = v)),
      ],
    ));
  }
  void _example() => setState(() {
    _recordIndex = null;
    _values.clear();
    _values.addAll({
      'Indication': 'Lithiase vésiculaire symptomatique (exemple fictif)',
      'ASA': 'II', 'Contexte': 'Programmé',
      'Intervention': 'Cholécystectomie', 'Opérateur fictif': 'Dr Démonstration',
      'Anesthésie': 'Générale', 'Voie d’abord': 'Cœlioscopie',
      'Constatations': 'Exemple fictif : vésicule lithiasique.',
      'Gestes réalisés': 'Exemple fictif : cholécystectomie réalisée.',
      'Pièces opératoires': 'Vésicule biliaire', 'Drainage': 'Non',
      'Pertes sanguines (mL)': '10', 'Événements peropératoires': 'Aucun constaté',
      'Consignes postopératoires': 'À renseigner et à valider par le chirurgien.',
    });
    _revision++;
    _section = 0;
    _view = 0;
  });
  String get _report {
    final b = StringBuffer('PROJET DE COMPTE RENDU OPÉRATOIRE — NON VALIDÉ\n');
    if (_connected) { b.writeln('Établissement : HUIM6'); b.writeln('Patient : ${_value('Identité / référence patient')}'); b.writeln('Date opératoire : ${_value('Date opératoire')}'); }
    else { b.writeln('DÉMONSTRATION — PATIENT FICTIF'); }
    for (final section in _sections.entries) {
      b.writeln('\n${section.key.toUpperCase()}');
      for (final field in section.value) {
        if (field == 'Type et site du drainage' && _values['Drainage'] != 'Oui') continue;
        b.writeln('${_displayField(field)} : ${_value(field)}');
      }
      if (section.key == 'Exploration et geste') {
        for (final field in _activeSpecific) { b.writeln('$field : ${_value(field)}'); }
      }
    }
    b.writeln('\nValidation et signature médicales requises. ${_connected ? 'Brouillon non signé.' : 'Ne pas utiliser en clinique.'}');
    return b.toString();
  }
  bool get _lossValid {
    final v = _values['Pertes sanguines (mL)']?.trim() ?? '';
    final n = int.tryParse(v);
    return v.isEmpty || (n != null && n >= 0);
  }
  Future<void> _save() async {
    if (_filled != _mandatory.length || !_lossValid || _missingOther) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Compléter les champs requis, les précisions « Autre » et vérifier les pertes sanguines.')));
      return;
    }
    if (_busy || _loadFailed || _sessionLost) return;
    _seedIdentity();
    final snapshot = Map<String, String>.from(_values);
    Map<String, dynamic>? saved;
    if (_connected) {
      setState(() => _busy = true);
      try {
        final old = _recordIndex == null ? null : _remoteRows[_recordIndex!];
        saved = await _remote!.save(answers: snapshot, report: _report,
          id: old?['id'] as String?, expectedUpdatedAt: old?['updated_at'] as String?);
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enregistrement non confirmé. Vérifiez la connexion ou la version du brouillon.')));
        return;
      } finally { if (mounted) setState(() => _busy = false); }
      if (!mounted || _sessionLost) return;
    }
    setState(() {
      if (_recordIndex == null) {
        if (saved != null) _remoteRows.add(saved);
        _records.add(snapshot);
        _recordIndex = _records.length - 1;
      } else {
        _records[_recordIndex!] = snapshot;
        if (saved != null) _remoteRows[_recordIndex!] = saved;
      }
      _view = 2;
    });
  }
  Future<void> _shareReport() async {
    if (_connected) {
      final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Partager le CRO ?'),
        content: const Text('Ce brouillon peut contenir des données médicales. Utilisez exclusivement un canal autorisé et vérifiez le destinataire. Le partage ne vaut pas validation médicale.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Partager'))],
      ));
      if (accepted != true || !mounted || _sessionLost) return;
    }
    try {
      final box = context.findRenderObject();
      await Share.share(_report, subject: 'VISCERA — Projet de CRO',
        sharePositionOrigin: box is RenderBox ? box.localToGlobal(Offset.zero) & box.size : null);
    } catch (_) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Partage indisponible. Utilisez un canal autorisé.'))); }
  }
  void _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_connected ? 'Copié. Respectez la confidentialité.' : 'Copié. Données fictives uniquement.')));
  }
  String _csvCell(String value) {
    final guarded = RegExp(r'^[=+@\-\t\r\n]').hasMatch(value) ? "'$value" : value;
    return '"${guarded.replaceAll('"', '""')}"';
  }
  String get _csv => [
    _csvFields.map(_csvCell).join(';'),
    ..._records.map((r) => _csvFields.map((f) => _csvCell(r[f] ?? '')).join(';')),
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    if (_sessionLost) return Scaffold(appBar: AppBar(title: const Text('Comptes rendus opératoires')), body: const Center(child: Text('Session terminée. Reconnectez-vous.')));
    final names = _sections.keys.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Comptes rendus opératoires')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: AbsorbPointer(absorbing: _busy, child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('VISCERA / CHIRURGIE VISCÉRALE', style: TextStyle(
              color: VColors.muted, fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 8),
          Text(widget.patientRef!=null?'Compte rendu opératoire':'Une saisie, trois usages', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(_connected
              ? 'HUIM6 · CRO du dossier, accessibles aux médecins autorisés. Brouillons non signés. Partager uniquement par un canal autorisé.'
              : 'MODE DÉMONSTRATION · Ne saisir aucune donnée réelle. Aucun accès à Supabase. Les brouillons et entrées sont perdus en quittant cet écran.'))),
          if (_busy) const LinearProgressIndicator(),
          if (_loadFailed) ListTile(title: const Text('Chargement des brouillons impossible'), trailing: TextButton(onPressed: _loadRemote, child: const Text('Réessayer'))),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in ['Saisie', 'CRO', _connected ? 'CRO enregistrés' : 'Registre & indicateurs'].asMap().entries)
              ChoiceChip(label: Text(entry.value), selected: _view == entry.key,
                  onSelected: (_) => setState(() => _view = entry.key)),
          ]),
          const SizedBox(height: 16),
          if (_view == 0) ...[
            Row(children: [
              Expanded(child: Text('Complétude : $_filled / ${_mandatory.length} champs requis')),
              if (!_connected) TextButton(onPressed: _example, child: const Text('Exemple fictif')),
            ]),
            LinearProgressIndicator(value: _filled / _mandatory.length),
            const SizedBox(height: 16),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final entry in names.asMap().entries)
                ChoiceChip(label: Text('${entry.key + 1}. ${entry.value}'),
                  selected: _section == entry.key,
                  onSelected: (_) => setState(() => _section = entry.key)),
            ]),
            const SizedBox(height: 14),
            Text(names[_section], style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (_connected && _section == 0) ...[if(widget.patientRef!=null) Text('Patient : ${widget.patientName??widget.patientRef}',style:const TextStyle(fontWeight:FontWeight.bold)) else _field('Identité / référence patient'), _field('Date opératoire')],
            for (final f in _sections[names[_section]]!)
              if (f != 'Type et site du drainage' || _values['Drainage'] == 'Oui') _field(f),
            if (names[_section] == 'Exploration et geste' && _activeSpecific.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Champs propres à l’intervention', style: Theme.of(context).textTheme.titleMedium),
              const Text('Aucun constat ni geste n’est présumé réalisé. Renseigner uniquement ce qui a été vérifié.'),
              const SizedBox(height: 12),
              for (final f in _activeSpecific) _field(f),
            ],
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (_section > 0) OutlinedButton(onPressed: () => setState(() => _section--),
                  child: const Text('Précédent')),
              FilledButton(onPressed: () => setState(() {
                if (_section < names.length - 1) { _section++; } else { _view = 1; }
              }), child: Text(_section < names.length - 1 ? 'Suivant' : 'Générer le CRO')),
            ]),
          ] else if (_view == 1) ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              if(widget.patientRef!=null) OutlinedButton.icon(onPressed:()=>setState((){_view=0;_section=0;}),icon:const Icon(Icons.edit_outlined),label:const Text('Modifier le CRO')),
              FilledButton.icon(onPressed: _shareReport, icon: const Icon(Icons.share_outlined), label: const Text('Partager le CRO')),
              OutlinedButton.icon(onPressed: () => _copy(_report),
                  icon: const Icon(Icons.copy), label: const Text('Copier le projet')),
              FilledButton.icon(onPressed: _loadFailed ? null : _save, icon: const Icon(Icons.save_outlined),
                  label: Text(_connected ? 'Enregistrer le CRO' : (_recordIndex == null ? 'Ajouter au registre fictif' : 'Mettre à jour le cas fictif'))),
            ]),
            const SizedBox(height: 12),
            Card(child: Padding(padding: const EdgeInsets.all(18), child: SelectableText(_report))),
          ] else ...[
            Text(_connected ? 'CRO du patient enregistrés' : 'Activité de démonstration', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(spacing: 10, runSpacing: 10, children: [
              _metric('Interventions', _records.length),
              _metric('Urgences', _records.where((r) => r['Contexte'] == 'Urgence').length),
              _metric('Cœlioscopies', _records.where((r) => r['Voie d’abord'] == 'Cœlioscopie').length),
            ]),
            const SizedBox(height: 10),
            for (final entry in _records.asMap().entries)
              Card(child: ListTile(
                title: Text(entry.value['Intervention'] ?? 'Non renseigné'),
                subtitle: Text(_connected ? '${entry.value['Date opératoire'] ?? 'Date non renseignée'} · ${entry.value['Voie d’abord'] ?? 'Voie non renseignée'}' : 'Cas fictif ${entry.key + 1} · ${entry.value['Voie d’abord']}'),
                trailing: IconButton(icon: const Icon(Icons.visibility_outlined),
                  tooltip: 'Consulter ou modifier le CRO',
                  onPressed: () => setState(() {
                    _recordIndex = entry.key;
                    _values..clear()..addAll(entry.value); _seedIdentity();
                    _revision++;
                    _view = 1;
                  })),
              )),
            if (_records.isEmpty) Text(_connected ? 'Aucun brouillon enregistré.' : 'Aucun cas fictif enregistré.'),
            const SizedBox(height: 12),
            if (!_connected) OutlinedButton.icon(onPressed: _records.isEmpty ? null : () => _copy(_csv),
                icon: const Icon(Icons.table_chart_outlined), label: const Text('Copier CSV fictif')),
            TextButton(onPressed: () => setState(() {
              _recordIndex = null; _values.clear(); _seedPatient(); _revision++; _section = 0; _view = 0;
            }), child: Text(_connected ? 'Nouveau CRO' : 'Nouvelle saisie fictive')),
          ],
        ])),
      ))),
    );
  }
  Widget _metric(String label, int number) => Card(child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(children: [
      Text('$number', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      Text(label),
    ]),
  ));
  Widget _field(String field) {
    final display = _displayField(field);
    final label = _mandatory.contains(field) ? '$display *' : display;
    final generated = registryChoiceCatalog[field];
    if (generated != null) return _structuredField(field, label, generated);
    final options = _choices[field];
    return Padding(padding: const EdgeInsets.only(bottom: 12),
      child: options != null
        ? DropdownButtonFormField<String>(
            key: ValueKey('$_revision-$field'),
            initialValue: _values[field], isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: options.map((v) => DropdownMenuItem(value: v, child: Text(v, overflow: TextOverflow.ellipsis))).toList(),
            onChanged: (v) => setState(() {
              if (field == 'Intervention' && v != _values[field]) {
                for (final key in _specificFields) { _values.remove(key); _values.remove('$key — précision'); }
                _revision++;
              }
              _values[field] = v ?? '';
              if (field == 'Drainage' && v != 'Oui') { _values.remove('Type et site du drainage'); _values.remove('Type et site du drainage — précision'); }
            }))
        : TextFormField(
            key: ValueKey('$_revision-$field'), initialValue: _values[field],
            maxLines: field == 'Pertes sanguines (mL)' ? 1 : 3,
            keyboardType: field == 'Pertes sanguines (mL)' ? TextInputType.number : TextInputType.multiline,
            decoration: InputDecoration(labelText: label,
              errorText: field == 'Pertes sanguines (mL)' && !_lossValid ? 'Nombre entier positif ou nul' : null),
            onChanged: (v) => setState(() => _values[field] = v)),
    );
  }
}
