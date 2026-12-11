import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viscera/models.dart';
import 'package:viscera/screens/patient_detail.dart';

PatientCase examplePatient() => PatientCase(
  id:'BLOC-9999', name:'PATIENT DE TEST', age:'58',
  origin:'Consultation', insurance:'CNSS',
  motive:'Hospitalisation test', history:'', exam:'',
  investigations:'', labs:'', immediatePlan:'',
  procedure:'Cholécystectomie', blockTiming:'Différé',
  admissionTiming:'Confirmée', beforeUnit:'TC1', beforeBox:'02',
  afterUnit:'TC1', afterBox:'02', expectedDays:2,
  blockAt:DateTime(2026,11,5,8),
  admittedAt:DateTime(2026,11,5,7),
  fromBlocProgram:true, stage:CaseStage.preoperative,
);

void main() {
  testWidgets('Le CRO est au-dessus des deux actions postopératoires', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390,780));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final patient=examplePatient()..stage=CaseStage.postoperative;
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:patient)));
    await tester.pumpAndSettle();
    final later=find.text('Plus tard');
    if(later.evaluate().isNotEmpty){await tester.tap(later);await tester.pumpAndSettle();}
    final cro=find.byKey(const Key('create-cro-fab'));
    final discharge=find.byKey(const Key('declare-discharge-fab'));
    final observation=find.byKey(const Key('add-daily-observation-fab'));
    expect(cro,findsOneWidget);
    expect(discharge,findsOneWidget);
    expect(observation,findsOneWidget);
    expect(tester.getBottomLeft(cro).dy,lessThan(tester.getTopLeft(discharge).dy));
    expect(tester.getBottomLeft(discharge).dy,lessThan(tester.getTopLeft(observation).dy));
    expect(tester.widget<FloatingActionButton>(cro).onPressed,isNotNull);
    expect(tester.takeException(),isNull);
  });
  testWidgets('Le CRO ne se crée pas avant le bloc', (tester) async {
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:examplePatient())));
    expect(find.byKey(const Key('create-cro-fab')),findsNothing);
    expect(find.byKey(const Key('add-daily-observation-fab')),findsOneWidget);
  });

  testWidgets('La croix ferme la rubrique et revient à la synthèse', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390,780));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final patient=examplePatient();
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:patient,initialSection:'Suivi clinique')));
    final exit=find.byKey(const Key('patient-section-exit'));
    expect(exit,findsOneWidget);
    await tester.tap(exit);
    await tester.pumpAndSettle();
    final selector=find.byKey(const Key('patient-section-selector'));
    expect(tester.widget<DropdownButton<String>>(selector).value,'Synthèse');
    expect(exit,findsNothing);
    expect(tester.takeException(),isNull);
  });

  testWidgets('Les scores ont un accès direct et un vrai formulaire visible',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390,780));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final patient=examplePatient();
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:patient)));
    final selector=find.byKey(const Key('patient-section-selector'));
    expect(tester.widget<DropdownButton<String>>(selector).value,'Synthèse');
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bilans et scores').last);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<String>>(selector).value,'Bilans et scores');
    final open=find.byKey(const Key('open-clinical-score-forms'));
    await tester.scrollUntilVisible(open,200,scrollable:find.byType(Scrollable).first);
    expect(open,findsOneWidget);
    await Scrollable.ensureVisible(tester.element(open),
      alignment:0.3, duration:Duration.zero);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('clinical-score-forms-page')),findsOneWidget);
    expect(find.byKey(const Key('clinical-scores-tile')),findsOneWidget);
    expect(find.byKey(const Key('score-nrs2002')),findsOneWidget);
    expect(find.byKey(const ValueKey('nrs2002-nutrition')),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

  testWidgets('Un patient actif dispose du formulaire de transfert vers un service',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390,780));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final patient=examplePatient();
    await tester.pumpWidget(MaterialApp(home:PatientDetailPage(patient:patient)));
    final selector=find.byKey(const Key('patient-section-selector'));
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suivi clinique').last);
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<String>>(selector).value,'Suivi clinique');
    final transfer=find.byKey(const Key('transfer-patient-service'));
    await tester.scrollUntilVisible(transfer,250,scrollable:find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(transfer,findsOneWidget);
    await Scrollable.ensureVisible(tester.element(transfer),
      alignment: 0.3, duration: Duration.zero);
    await tester.pumpAndSettle();
    expect(transfer, findsOneWidget);
    await tester.tap(transfer);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('transfer-destination-service')),findsOneWidget);
    expect(find.byKey(const Key('transfer-destination-box')),findsOneWidget);
    expect(find.byKey(const Key('transfer-reason')),findsOneWidget);
    expect(find.byKey(const Key('confirm-service-transfer-form')),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
