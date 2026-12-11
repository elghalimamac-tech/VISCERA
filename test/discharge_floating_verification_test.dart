import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viscera/models.dart';
import 'package:viscera/screens/patient_detail.dart';
import 'package:viscera/screens/discharge.dart';

PatientCase dischargePatient({CaseStage stage = CaseStage.postoperative,
    DateTime? admittedAt, DateTime? blockAt,
    bool fromBlocProgram = false}) => PatientCase(
  id:'TEST-DISCHARGE', name:'PATIENT TEST', age:'52',
  origin:'Consultation', insurance:'CNSS',
  motive:'Motif à vérifier', history:'', exam:'',
  investigations:'', labs:'', immediatePlan:'',
  procedure:'Intervention de test', blockTiming:'Différé',
  admissionTiming:'Immédiate', beforeUnit:'TC1', beforeBox:'02',
  afterUnit:'TC2', afterBox:'06', expectedDays:2,
  blockAt:blockAt ?? DateTime(2026, 11, 1),
  admittedAt:admittedAt ?? DateTime(2026, 11, 1, 7),
  fromBlocProgram:fromBlocProgram,
  stage:stage,
);

void completeAllDocuments(PatientCase patient) {
  for (final requirement in ClinicalDocuments.discharge) {
    final doc=patient.check(requirement.key);
    if (requirement.optional) {
      doc.notApplicable=true;
    } else {
      doc.verified=true;
      doc.stamped=requirement.needsStamp ? true : null;
    }
  }
}

void main() {
  test('Sortie impossible en préopératoire et sans documents', () {
    final patient=dischargePatient(stage:CaseStage.preoperative);
    completeAllDocuments(patient);
    expect(patient.canDeclareDischarge,isFalse);
    patient.stage=CaseStage.postoperative;
    expect(patient.canDeclareDischarge,isTrue);
    patient.check('cro').stamped=false;
    expect(patient.canDeclareDischarge,isFalse);
    patient.check('cro').stamped=true;
    expect(patient.canDeclareDischarge,isTrue);
    patient.admittedAt=null;
    expect(patient.canDeclareDischarge,isFalse);
  });

  testWidgets('Boutons flottants sortie rouge et observation clinique',
      (tester) async {
    final patient=dischargePatient();
    await tester.pumpWidget(MaterialApp(
      home:PatientDetailPage(patient:patient,initialSection:'Tout le dossier'),
    ));
    expect(find.byKey(const Key('declare-discharge-fab')),findsOneWidget);
    expect(find.text('Observation quotidienne'),findsOneWidget);

    final redButton=tester.widget<FloatingActionButton>(
      find.byKey(const Key('declare-discharge-fab')));
    expect(redButton.backgroundColor,const Color(0xFFB4232F));

    await tester.tap(find.byKey(const Key('declare-discharge-fab')));
    await tester.pumpAndSettle();
    expect(find.text('Vérification avant sortie'),findsOneWidget);
    expect(find.text('0 / 11 documents vérifiés'),findsOneWidget);
    expect(find.text('DATE D’ADMISSION'),findsOneWidget);
    expect(find.byKey(const Key('discharge-admission-date')),findsOneWidget);
    expect(find.text('01/11/2026'),findsOneWidget);
    expect(find.text('Intervention chirurgicale'),findsOneWidget);
    expect(find.byKey(const Key('discharge-procedure-label')),findsOneWidget);
    expect(find.text('Intervention de test'),findsWidgets);
    expect(tester.widget<Text>(find.byKey(const Key('discharge-procedure-label'))).data,
      'Intervention de test');
    final bulk=find.byKey(const Key('bulk-verify-discharge-documents'));
    expect(bulk,findsOneWidget);
    // Le bouton est dans le pied de la fenêtre, pas parmi les documents.
    expect(find.ancestor(of:bulk,matching:find.byType(ListView)),findsNothing);
    expect(tester.widget<FilledButton>(bulk).onPressed,isNotNull);
    final pending=tester.widget<FilledButton>(
      find.widgetWithText(FilledButton,'Déclarer la sortie et libérer le box'));
    expect(pending.onPressed,isNull);
    expect(patient.stage,CaseStage.postoperative);
    expect(patient.dischargeAt,isNull);
    final draftButton=find.text('Rédiger les brouillons de sortie');
    await tester.scrollUntilVisible(draftButton, 250,
      scrollable:find.byType(Scrollable).last);
    expect(draftButton,findsOneWidget);
  });

  testWidgets('Brouillons de sortie sans checklist ni double validation',
      (tester) async {
    final patient=dischargePatient(stage: CaseStage.dischargeReady);
    await tester.pumpWidget(MaterialApp(home:DischargePage(patient:patient)));
    await tester.pumpAndSettle();
    expect(find.text('Brouillons de sortie'),findsOneWidget);
    final save=find.byKey(const Key('save-discharge-drafts'));
    // Les éditeurs multiligne rendent la fin de la liste à la demande.
    // Défilement direct : pas de geste intercepté par un champ de texte.
    final scroll=tester.state<ScrollableState>(find.byType(Scrollable).first);
    for(var i=0; i<6 && save.evaluate().isEmpty; i++){
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(save,findsOneWidget);
    expect(find.text('Checklist documentaire de sortie'),findsNothing);
    expect(find.text('Valider la sortie et libérer le box'),findsNothing);
    expect(find.text('Déclarer la sortie et libérer le box'),findsNothing);
  });

  testWidgets('Les FAB ne masquent jamais le bouton non admis en bas du dossier',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final patient = dischargePatient(fromBlocProgram: true);
    await tester.pumpWidget(MaterialApp(home: PatientDetailPage(patient: patient,initialSection:'Tout le dossier')));
    await tester.pumpAndSettle();
    // La fenêtre de réévaluation de sortie est indépendante du défilement
    // du dossier ; la fermer avant de vérifier l'accessibilité des actions.
    final later = find.text('Plus tard');
    if (later.evaluate().isNotEmpty) {
      await tester.tap(later);
      await tester.pumpAndSettle();
    }

    final omission = find.byKey(const Key('omit-program-admission'));
    final dischargeFab = find.byKey(const Key('declare-discharge-fab'));
    expect(dischargeFab, findsOneWidget);
    // Le dossier est long : accéder à la dernière action sans présumer
    // que le premier maxScrollExtent estimé correspond au bas réel.
    await tester.scrollUntilVisible(omission, 220,
      scrollable:find.byType(Scrollable).first);
    await Scrollable.ensureVisible(tester.element(omission),
      alignment:0.30, duration:Duration.zero);
    await tester.pumpAndSettle();

    expect(omission, findsOneWidget);
    expect(tester.widget<OutlinedButton>(omission).onPressed, isNotNull);
    expect(
      tester.getBottomLeft(omission).dy,
      lessThan(tester.getTopLeft(dischargeFab).dy),
      reason: 'L’action non admis doit être entièrement au-dessus des FAB.',
    );
  });

  testWidgets('Validation médicale également exigée après documents',
      (tester) async {
    final patient=dischargePatient();
    completeAllDocuments(patient);
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:patient,initialSection:'Tout le dossier')));
    await tester.tap(find.byKey(const Key('declare-discharge-fab')));
    await tester.pumpAndSettle();
    expect(find.text('11 / 11 documents vérifiés'),findsOneWidget);
    final confirm=find.widgetWithText(
      FilledButton,'Déclarer la sortie et libérer le box');
    expect(tester.widget<FilledButton>(confirm).onPressed,isNull);
    expect(patient.stage,CaseStage.postoperative);
  });

  testWidgets('Pas de bouton rouge avant postopératoire',
      (tester) async {
    final patient=dischargePatient(stage:CaseStage.preoperative);
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:patient,initialSection:'Tout le dossier')));
    expect(find.byKey(const Key('declare-discharge-fab')),findsNothing);
    expect(find.text('Observation quotidienne'),findsOneWidget);
  });
  testWidgets('Date d’admission : programme officiel prioritaire sur admittedAt',
      (tester) async {
    final patient = dischargePatient(
      blockAt: DateTime(2026, 10, 30, 7),
      admittedAt: DateTime(2026, 11, 2, 18),
      fromBlocProgram: true,
    );
    await tester.pumpWidget(MaterialApp(
      home: PatientDetailPage(patient: patient,initialSection:'Tout le dossier'),
    ));
    await tester.tap(find.byKey(const Key('declare-discharge-fab')));
    await tester.pumpAndSettle();
    expect(find.text('30/10/2026'), findsOneWidget);
    expect(find.text('02/11/2026'), findsNothing);
    expect(find.text('Date du programme opératoire · admission de suivi'),
      findsOneWidget);
  });

  testWidgets('Date d’admission manuelle : admis réel, pas date du bloc',
      (tester) async {
    final patient = dischargePatient(
      blockAt: DateTime(2026, 11, 3),
      admittedAt: DateTime(2026, 11, 1, 8),
    );
    await tester.pumpWidget(MaterialApp(
      home: PatientDetailPage(patient: patient,initialSection:'Tout le dossier'),
    ));
    await tester.tap(find.byKey(const Key('declare-discharge-fab')));
    await tester.pumpAndSettle();
    expect(find.text('01/11/2026'), findsOneWidget);
    expect(find.text('Date d’admission enregistrée'), findsOneWidget);
  });

}
