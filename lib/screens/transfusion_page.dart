import 'package:flutter/material.dart';
import '../models.dart';
import '../transfusion_requests.dart';

class TransfusionPage extends StatefulWidget {
  const TransfusionPage({super.key, required this.patient});
  final PatientCase patient;
  @override
  State<TransfusionPage> createState() => _TransfusionPageState();
}

class _TransfusionPageState extends State<TransfusionPage> {
  late final TransfusionStore _store = TransfusionStore('huim6', widget.patient.id);
  List<TransfusionRequest>? _requests;
  bool _loading = false;
  bool _failed = false;
  String _filter = 'Tous';
  bool get _canEdit => canCreateTransfusionRequest(widget.patient.stage,
      serverRecord: widget.patient.fromManualAdmission || widget.patient.fromBlocProgram);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() { _loading = true; _failed = false; _requests = null; });
    try {
      final requests = await _store.load();
      if (mounted) setState(() => _requests = requests);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open([TransfusionRequest? request]) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => _TransfusionEditor(store: _store, patient: widget.patient,
        request: request, readOnly: !_canEdit),
    ));
    if (mounted && changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _requests ?? const <TransfusionRequest>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Dossier transfusionnel'), actions: [
        IconButton(tooltip: 'Actualiser le dossier', onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh)),
      ]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        _Identity(patient: widget.patient),
        if (!_canEdit) const Padding(padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('Dossier clos ou non admis : historique consultable uniquement.')),
        if (_loading) const LinearProgressIndicator(),
        if (_failed) ...[
          const SizedBox(height: 16),
          const Text('Impossible de charger le dossier partagé. Aucun historique ne peut être confirmé.'),
          OutlinedButton(onPressed: _load, child: const Text('Réessayer')),
        ],
        if (_requests != null) ...[
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text('${rows.length} demande(s)', style: Theme.of(context).textTheme.titleLarge)),
            if (_canEdit) FilledButton.icon(onPressed: () => _open(),
              icon: const Icon(Icons.add), label: const Text('Nouvelle demande')),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final key in ['Tous', ...transfusionProducts.keys])
              ChoiceChip(label: Text(key == 'Tous' ? 'Tous' : key == 'AUTRE' ? 'Autres' : key,
                ), selected: _filter == key, onSelected: (_) => setState(() => _filter = key)),
          ]),
          if (rows.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 28),
            child: Text('Aucune demande de sang enregistrée pour ce dossier.')),
          for (final product in transfusionProducts.entries)
            if ((_filter == 'Tous' || _filter == product.key) &&
                rows.any((r) => r.product == product.key)) ...[
              const SizedBox(height: 18),
              Text(product.value, style: Theme.of(context).textTheme.titleMedium),
              for (final r in rows.where((r) => r.product == product.key))
                Card(child: ListTile(
                  isThreeLine: true,
                  onTap: () => _open(r),
                  leading: const Icon(Icons.bloodtype_outlined),
                  title: Text('${r.quantity} unité(s) · ${transfusionStatuses[r.status]}'),
                  subtitle: Text('${_displayDate(r.createdAt)} · ${transfusionUrgencies[r.row['urgency']] ?? ''}\n'
                     'Documents : ${r.documentsVerified ? 'vérification effectuée' : 'à vérifier'} · '
                     'Envoi : ${r.requestSent ? 'confirmé' : 'non confirmé'}\n'
                     '${r.warnings.length == 0 ? 'Contrôles documentaires renseignés' : '${r.warnings.length} point(s) à vérifier'}'),
                  trailing: const Icon(Icons.chevron_right),
                )),
            ],
          if (rows.isNotEmpty && _filter != 'Tous' && !rows.any((r) => r.product == _filter))
            const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Text('Aucune demande pour ce type de PSL.')),
        ],
      ])),
    );
  }
}

String _displayDate(String value) {
  final date = DateTime.tryParse(value)?.toLocal();
  if (date == null) return value;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year} · ${two(date.hour)}:${two(date.minute)}';
}

class _Identity extends StatelessWidget {
  const _Identity({required this.patient});
  final PatientCase patient;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(14), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(patient.name, style: Theme.of(context).textTheme.titleLarge),
        Text('Dossier : ${patient.id} · HUIM6'),
        Text('Naissance : ${patient.birthDate?.toIso8601String().split('T').first ?? 'à vérifier'}'),
      ],
    )),
  );
}

class _TransfusionEditor extends StatefulWidget {
  const _TransfusionEditor({required this.store, required this.patient, this.request, required this.readOnly});
  final TransfusionStore store;
  final PatientCase patient;
  final TransfusionRequest? request;
  final bool readOnly;
  @override
  State<_TransfusionEditor> createState() => _TransfusionEditorState();
}

class _TransfusionEditorState extends State<_TransfusionEditor> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _details = widget.request?.details ?? {};
  late String _product = widget.request?.product ?? 'CGR';
  late String _status = widget.request?.status ?? 'Brouillon';
  late String _urgency = (widget.request?.row['urgency'] as String?) ?? 'Programmee';
  late final _quantity = TextEditingController(text: widget.request?.quantity.toString() ?? '');
  final _controllers = <String, TextEditingController>{};
  bool _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    for (final controller in _controllers.values) { controller.dispose(); }
    super.dispose();
  }

  Map<String, dynamic> _snapshot() => {
    ..._details, for (final e in _controllers.entries) e.key: e.value.text.trim(),
  };

  void _invalidateDocuments() {
    _details['documentsVerified'] = false;
  }

  void _setSent(bool sent) {
    _details['requestSent'] = sent;
    _status = transfusionTransmissionStatus(_status, sent);
  }

  void _invalidatePrescription() {
    _invalidateDocuments();
    _setSent(false);
  }

  Widget _field(String key, String label, {bool multiline = false, bool mandatory = false, String? hint, bool date = false}) {
    final c = _controllers.putIfAbsent(key,
      () => TextEditingController(text: (_details[key] ?? '').toString()));
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: TextFormField(
      controller: c, readOnly: widget.readOnly || _saving, maxLines: multiline ? 3 : 1,
      maxLength: multiline ? 3000 : 200,
      decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder(), counterText: ''),
      validator: (v) {
        final s = (v ?? '').trim();
        if (mandatory && s.isEmpty) return 'À renseigner';
        if (date && s.isNotEmpty && (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) ||
            DateTime.tryParse(s)?.toIso8601String().split('T').first != s)) return 'Date : AAAA-MM-JJ';
        return null;
      },
      onChanged: (_) => setState(() {
        if (const {'indication', 'prescriber', 'qualifications', 'requestedFor', 'otherProduct'}.contains(key)) {
          _invalidatePrescription();
        } else if (const {'documentRefs', 'date1', 'sample1', 'date2', 'sample2',
            'raiDate', 'raiRef', 'raiComment', 'navetteRef', 'followupRef'}.contains(key)) {
          _invalidateDocuments();
        }
        if (key == 'sample1' || key == 'date1') _details['lab1'] = false;
        if (key == 'sample2' || key == 'date2') _details['lab2'] = false;
        if (key == 'raiDate' || key == 'raiRef' || key == 'raiComment') _details['raiReviewed'] = false;
      }),
    ));
  }

  Widget _choice(String label, Map<String,String> values, String? current,
      ValueChanged<String> onChange, {bool disabled = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 10), child: DropdownButtonFormField<String>(
      key: ValueKey('$label:$current'), isExpanded: true, initialValue: values.containsKey(current) ? current : null,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      items: values.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))).toList(),
      onChanged: widget.readOnly || _saving || disabled ? null : (v) { if (v != null) setState(() => onChange(v)); },
    ),
  );
  Widget _check(String key, String label) => CheckboxListTile(
    contentPadding: EdgeInsets.zero, title: Text(label), value: _details[key] == true,
    onChanged: widget.readOnly || _saving ? null : (v) => setState(() {
      _details[key] = v == true;
      _invalidateDocuments();
    }),
  );

  Widget _determination(int n) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(n == 1 ? '1re détermination' : '2e détermination', style: const TextStyle(fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    _choice('Groupe ABO / RhD', {for (final g in bloodGroups) g:g}, _details['group$n'] as String?,
      (v) { _details['group$n'] = v; _details['lab$n'] = false; _invalidateDocuments(); }),
    _field('date$n', 'Date du prélèvement', hint: 'AAAA-MM-JJ', date: true),
    _field('sample$n', 'Référence du prélèvement / compte rendu'),
    _check('lab$n', 'Résultat vérifié sur le document du laboratoire'),
    const SizedBox(height: 10),
  ]);

  Future<void> _save() async {
    if (_saving || widget.readOnly || !_form.currentState!.validate()) return;
    final details = _snapshot();
    final quantity = int.tryParse(_quantity.text.trim());
    final mandatory = ['indication', 'prescriber', if (_product == 'AUTRE') 'otherProduct'];
    final missing = mandatory.any((k) => (details[k] ?? '').toString().trim().isEmpty);
    final invalidDate = ['date1', 'date2', 'raiDate', 'requestedFor'].any((key) {
      final value = (details[key] ?? '').toString().trim();
      return value.isNotEmpty && (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
        DateTime.tryParse(value)?.toIso8601String().split('T').first != value);
    });
    if (quantity == null || quantity < 1 || quantity > 2147483647 || missing || invalidDate) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(
        'Vérifiez le nombre d’unités, l’indication, le prescripteur et les dates (AAAA-MM-JJ).')));
      return;
    }
    if (_status == 'Annulee' && (details['cancellation'] ?? '').toString().trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Renseignez le motif d’annulation.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.store.save(product: _product, quantity: quantity,
        urgency: _urgency, status: _status, details: details, previous: widget.request);
      if (mounted) { setState(() => _saving = false); Navigator.pop(context, true); }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(
        'Enregistrement non confirmé. En cas de conflit, revenez au dossier et actualisez avant de ressaisir.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final warnings = transfusionWarnings(_product, _snapshot());
    return PopScope(canPop: !_saving, child: Scaffold(
      appBar: AppBar(title: Text(widget.request == null ? 'Nouvelle demande de sang' : 'Demande de sang')),
      body: SafeArea(child: Form(key: _form, child: ListView(padding: const EdgeInsets.all(16), children: [
        _Identity(patient: widget.patient),
        if (widget.request != null) Padding(padding: const EdgeInsets.symmetric(vertical:8),
          child: Text('Demande : ${widget.request!.id}\nCréée : ${_displayDate(widget.request!.createdAt)}')),
        const SizedBox(height: 14),
        Text('Prescription', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        _choice('Type de PSL', transfusionProducts, _product, (v) { _product = v; _invalidatePrescription(); }, disabled: widget.request != null),
        if (_product == 'AUTRE') _field('otherProduct', 'Préciser le PSL', mandatory: true),
        TextFormField(controller: _quantity, enabled: !widget.readOnly && !_saving,
          onChanged: (_) => setState(_invalidatePrescription),
          keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nombre d’unités demandées', border: OutlineInputBorder()),
          validator: (value) { final n = int.tryParse(value?.trim() ?? ''); return n == null || n < 1 || n > 2147483647 ? 'Nombre entier positif requis' : null; }),
        const SizedBox(height: 10),
        _choice('Urgence', transfusionUrgencies, _urgency, (v) { _urgency = v; _invalidatePrescription(); }),
        _field('indication', 'Indication / contexte clinique', multiline: true, mandatory: true),
        _field('prescriber', 'Médecin prescripteur', mandatory: true),
        _field('qualifications', 'Qualifications / transformations prescrites'),
        _field('requestedFor', 'Date prévue', hint: 'AAAA-MM-JJ', date: true),
        _choice('État administratif de la demande', {
          for (final entry in transfusionStatuses.entries)
            if (entry.key != 'Transmise' || _details['requestSent'] == true || _status == 'Transmise')
              entry.key: entry.value,
        }, _status, (v) {
          _status = transfusionTransmissionStatus(v, _details['requestSent'] == true);
        }),
        if (_status == 'Annulee') _field('cancellation', 'Motif d’annulation', mandatory: true),
        const Divider(height: 28),
        Text('Documents à contrôler', style: Theme.of(context).textTheme.titleLarge),
        for (final d in transfusionDocuments.entries) _check(d.key, d.value),
        _field('documentRefs', 'Références des documents papier / laboratoire', multiline: true),
        const Divider(height: 28),
        Text('Bilan immuno-hématologique', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        _determination(1),
        _determination(2),
        _choice('RAI · Recherche d’agglutinines irrégulières',
          const {'Pending':'En attente', 'Negative':'Négative', 'Positive':'Positive'},
          _details['rai'] as String?, (v) { _details['rai'] = v; _details['raiReviewed'] = false; _invalidateDocuments(); }),
        _field('raiDate', 'Date du prélèvement RAI', hint: 'AAAA-MM-JJ', date: true),
        _field('raiRef', 'Référence du compte rendu RAI'),
        _field('raiComment', 'Anticorps identifiés / avis du laboratoire', multiline: true),
        _check('raiReviewed', 'Validité de la RAI vérifiée selon procédure locale'),
        const Divider(height: 28),
        Text('Fiche navette et suivi', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        _field('delivery', 'Livraison : références des poches, horaires, contrôle réception', multiline: true),
        _field('navetteRef', 'Référence / retour de la fiche navette'),
        _field('followupRef', 'Référence de la fiche de suivi'),
        _field('followupNotes', 'Suivi : références des poches, administration, retour / incidents', multiline: true),
        const Divider(height: 28),
        Text('Points documentaires à vérifier', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        if (warnings.isEmpty) const Text('Aucun champ documentaire manquant selon cette liste.'),
        for (final warning in warnings) Padding(padding: const EdgeInsets.only(bottom: 4),
          child: Text('• $warning', style: TextStyle(color: Theme.of(context).colorScheme.error))),
        const Divider(height: 28),
        Text('Vérification et envoi', style: Theme.of(context).textTheme.titleLarge),
        CheckboxListTile(
          key: const Key('transfusion-documents-verified'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Vérification des documents effectuée'),
          subtitle: const Text('Les écarts éventuels restent signalés ci-dessus.'),
          value: _details['documentsVerified'] == true,
          onChanged: widget.readOnly || _saving ? null :
            (v) => setState(() => _details['documentsVerified'] = v == true),
        ),
        CheckboxListTile(
          key: const Key('transfusion-request-sent'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Envoi de la demande effectué'),
          subtitle: const Text('À cocher après l’envoi réel au service de transfusion. Aucun envoi automatique.'),
          value: _details['requestSent'] == true,
          onChanged: widget.readOnly || _saving ? null :
            (v) => setState(() => _setSent(v == true)),
        ),
        _field('transmissionReference', 'Destinataire / canal / référence d’envoi (facultatif)'),
        if (_details['documentsVerified'] == true && widget.request?.documentsVerified == true &&
            widget.request?.row['documents_verified_at'] is String)
          Text('Dernière vérification enregistrée : ${_displayDate(widget.request!.row['documents_verified_at'] as String)}'),
        if (_details['requestSent'] == true && widget.request?.requestSent == true &&
            widget.request?.row['request_sent_at'] is String)
          Text('Dernière confirmation d’envoi : ${_displayDate(widget.request!.row['request_sent_at'] as String)}'),
        const SizedBox(height: 8),
        const Text('Ce suivi ne constitue ni une validation de compatibilité, ni une autorisation de transfuser. '
          'Appliquer les contrôles, prescriptions et procédures du service de transfusion, y compris en urgence.'),
        const SizedBox(height: 16),
        if (!widget.readOnly) FilledButton.icon(onPressed: _saving ? null : _save,
          icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'Enregistrement…' : 'Enregistrer la demande')),
      ]))),
    ));
  }
}
