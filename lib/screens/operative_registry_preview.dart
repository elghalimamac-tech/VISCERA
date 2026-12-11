import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';

/// Prototype isolé : aucune lecture ou écriture clinique, aucune donnée réelle.
class OperativeRegistryPreview extends StatefulWidget {
  const OperativeRegistryPreview({super.key});
  @override
  State<OperativeRegistryPreview> createState() => _OperativeRegistryPreviewState();
}

const _sections = <String, List<String>>{
  'Préopératoire': ['Indication', 'ASA', 'Contexte'],
  'Intervention': ['Intervention', 'Opérateur fictif', 'Anesthésie', 'Voie d’abord'],
  'Exploration et geste': ['Constatations', 'Gestes réalisés', 'Pièces opératoires', 'Drainage'],
  'Fin d’intervention': ['Pertes sanguines (mL)', 'Événements peropératoires', 'Consignes postopératoires'],
};
const _choices = <String, List<String>>{
  'ASA': ['I', 'II', 'III', 'IV', 'V', 'Non renseigné'],
  'Contexte': ['Programmé', 'Urgence'],
  'Intervention': ['Cholécystectomie', 'Appendicectomie', 'Colectomie', 'Autre'],
  'Anesthésie': ['Générale', 'Locorégionale', 'Autre'],
  'Voie d’abord': ['Cœlioscopie', 'Laparotomie', 'Conversion', 'Autre'],
  'Drainage': ['Oui', 'Non', 'Non renseigné'],
  'Événements peropératoires': ['Aucun constaté', 'Oui — à préciser dans les gestes', 'Non renseigné'],
};
const _required = ['Indication', 'ASA', 'Contexte', 'Intervention', 'Opérateur fictif',
  'Anesthésie', 'Voie d’abord', 'Constatations', 'Gestes réalisés',
  'Événements peropératoires', 'Consignes postopératoires'];
final _fields = _sections.values.expand((v) => v).toList();

class _OperativeRegistryPreviewState extends State<OperativeRegistryPreview> {
  final Map<String, String> _values = {};
  final List<Map<String, String>> _records = [];
  int _section = 0;
  int _view = 0;
  int _revision = 0;
  int get _filled => _required.where(_isFilled).length;
  bool _isFilled(String field) {
    final v = _values[field]?.trim() ?? '';
    return v.isNotEmpty && v != 'Non renseigné';
  }
  String _value(String key) => (_values[key]?.trim().isNotEmpty ?? false)
      ? _values[key]!.trim() : 'Non renseigné';
  void _example() => setState(() {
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
    final b = StringBuffer('PROJET DE COMPTE RENDU OPÉRATOIRE — NON VALIDÉ\n'
        'DÉMONSTRATION — PATIENT FICTIF\n');
    for (final section in _sections.entries) {
      b.writeln('\n${section.key.toUpperCase()}');
      for (final field in section.value) {
        b.writeln('$field : ${_value(field)}');
      }
    }
    b.writeln('\nValidation et signature médicales requises. Ne pas utiliser en clinique.');
    return b.toString();
  }
  bool get _lossValid {
    final v = _values['Pertes sanguines (mL)']?.trim() ?? '';
    final n = int.tryParse(v);
    return v.isEmpty || (n != null && n >= 0);
  }
  void _save() {
    if (_filled != _required.length || !_lossValid) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Compléter les champs requis et vérifier les pertes sanguines.')));
      return;
    }
    setState(() {
      _records.add(Map<String, String>.from(_values));
      _view = 2;
    });
  }
  void _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copié. Données fictives uniquement.')));
  }
  String _csvCell(String value) {
    final guarded = RegExp(r'^[=+@\-\t\r\n]').hasMatch(value) ? "'$value" : value;
    return '"${guarded.replaceAll('"', '""')}"';
  }
  String get _csv => [
    _fields.map(_csvCell).join(';'),
    ..._records.map((r) => _fields.map((f) => _csvCell(r[f] ?? '')).join(';')),
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final names = _sections.keys.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Registre chirurgical · CRO')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('VISCERA / CHIRURGIE VISCÉRALE', style: TextStyle(
              color: VColors.muted, fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 8),
          Text('Une saisie, trois usages', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          const Card(child: Padding(padding: EdgeInsets.all(14), child: Text(
              'MODE DÉMONSTRATION · Ne saisir aucune donnée réelle. Aucun accès à Supabase. Les brouillons et entrées sont perdus en quittant cet écran.'))),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in ['Saisie', 'CRO', 'Registre & indicateurs'].asMap().entries)
              ChoiceChip(label: Text(entry.value), selected: _view == entry.key,
                  onSelected: (_) => setState(() => _view = entry.key)),
          ]),
          const SizedBox(height: 16),
          if (_view == 0) ...[
            Row(children: [
              Expanded(child: Text('Complétude : $_filled / ${_required.length} champs requis')),
              TextButton(onPressed: _example, child: const Text('Exemple fictif')),
            ]),
            LinearProgressIndicator(value: _filled / _required.length),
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
            for (final f in _sections[names[_section]]!) _field(f),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (_section > 0) OutlinedButton(onPressed: () => setState(() => _section--),
                  child: const Text('Précédent')),
              FilledButton(onPressed: () => setState(() {
                if (_section < names.length - 1) { _section++; } else { _view = 1; }
              }), child: Text(_section < names.length - 1 ? 'Suivant' : 'Générer le CRO')),
            ]),
          ] else if (_view == 1) ...[
            Card(child: Padding(padding: const EdgeInsets.all(18),
              child: SelectableText(_report))),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(onPressed: () => _copy(_report),
                  icon: const Icon(Icons.copy), label: const Text('Copier le projet')),
              FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save_outlined),
                  label: const Text('Ajouter au registre fictif')),
            ]),
          ] else ...[
            Text('Activité de démonstration', style: Theme.of(context).textTheme.titleLarge),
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
                subtitle: Text('Cas fictif ${entry.key + 1} · ${entry.value['Voie d’abord']}'),
                trailing: IconButton(icon: const Icon(Icons.visibility_outlined),
                  tooltip: 'Consulter le projet',
                  onPressed: () => setState(() {
                    _values..clear()..addAll(entry.value);
                    _revision++;
                    _view = 1;
                  })),
              )),
            if (_records.isEmpty) const Text('Aucun cas fictif enregistré.'),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: _records.isEmpty ? null : () => _copy(_csv),
                icon: const Icon(Icons.table_chart_outlined), label: const Text('Copier CSV fictif')),
            TextButton(onPressed: () => setState(() {
              _values.clear(); _revision++; _section = 0; _view = 0;
            }), child: const Text('Nouvelle saisie fictive')),
          ],
        ]),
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
    final label = _required.contains(field) ? '$field *' : field;
    final options = _choices[field];
    return Padding(padding: const EdgeInsets.only(bottom: 12),
      child: options != null
        ? DropdownButtonFormField<String>(
            key: ValueKey('$_revision-$field'),
            initialValue: _values[field], isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: options.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => setState(() => _values[field] = v ?? ''))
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
