import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viscera/screens/operative_registry_preview.dart';

void main() {
  testWidgets('Fictional data generates a draft and registry entry', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: OperativeRegistryPreview()));
    await tester.tap(find.text('Exemple fictif'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'CRO'));
    await tester.pumpAndSettle();
    expect(find.textContaining('NON VALIDÉ'), findsOneWidget);
    expect(find.textContaining('Cholécystectomie'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Ajouter au registre fictif'), 250);
    await tester.tap(find.text('Ajouter au registre fictif'));
    await tester.pumpAndSettle();
    expect(find.text('Cas fictif 1 · Cœlioscopie'), findsOneWidget);
    await tester.tap(find.byTooltip('Consulter le projet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mettre à jour le cas fictif'));
    await tester.pumpAndSettle();
    expect(find.text('Cas fictif 1 · Cœlioscopie'), findsOneWidget);
    expect(find.textContaining('Cas fictif 2'), findsNothing);
  });
}
