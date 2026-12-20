import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/navigation/teclado_global.dart';

void main() {
  testWidgets('escribir mantiene el foco y tocar fuera lo libera', (
    tester,
  ) async {
    final foco = FocusNode();
    addTearDown(foco.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ToquesFueraDelTeclado(
          child: Scaffold(
            body: Column(
              children: [
                TextField(focusNode: foco),
                const SizedBox(key: Key('fuera'), width: 200, height: 100),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '123');
    expect(foco.hasFocus, isTrue);
    await tester.tap(find.byKey(const Key('fuera')), warnIfMissed: false);
    await tester.pump();
    expect(foco.hasFocus, isFalse);
  });

  testWidgets('el primer retroceso consume el teclado de Android', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final foco = FocusNode();
    addTearDown(foco.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TextField(focusNode: foco)),
      ),
    );
    await tester.enterText(find.byType(TextField), '123');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(await TecladoGlobal().didPopRoute(), isTrue);
    await tester.pump();
    expect(foco.hasFocus, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });
}
