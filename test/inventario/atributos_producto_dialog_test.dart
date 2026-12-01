import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/inventario_dinamico_providers.dart';

void main() {
  testWidgets(
    'el diálogo de atributo cancela y guarda sin controladores liberados ni overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                const AtributosProductoDinamicosPage(tipoId: 1),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tipoProductoDinamicoControllerProvider.overrideWith(
              _TipoControllerFalso.new,
            ),
            atributosPorTipoControllerProvider.overrideWith(
              _AtributosControllerFalso.new,
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Nuevo atributo'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Nuevo atributo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.ancestor(
          of: find.text('Nombre *'),
          matching: find.byType(TextFormField),
        ),
        'Color',
      );
      await tester.enterText(
        find.ancestor(
          of: find.text('Clave única *'),
          matching: find.byType(TextFormField),
        ),
        'color',
      );
      await tester.tap(find.text('Crear atributo'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

class _TipoControllerFalso extends TipoProductoDinamicoController {
  @override
  Future<List<TipoProductoDinamico>> build() async => const [
    TipoProductoDinamico(id: 1, nombre: 'Celulares', clave: 'celulares'),
  ];
}

class _AtributosControllerFalso extends AtributoProductoDinamicoController {
  @override
  Future<List<AtributoProductoDinamico>> build(int tipoId) async => const [];

  @override
  Future<void> guardar(AtributoProductoDinamico entidad) async {
    state = AsyncValue.data([entidad]);
  }
}
