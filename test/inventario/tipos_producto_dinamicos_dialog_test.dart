import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart';
import 'package:fiscogest_rd/features/inventario/presentation/providers/inventario_dinamico_providers.dart';

void main() {
  testWidgets(
    'el diálogo de tipo abre, cancela y guarda sin usar controladores liberados',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const TiposProductoDinamicosPage(),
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
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Instrucciones de uso'), findsOneWidget);
      expect(find.text('¿Cómo organizar tus productos?'), findsNothing);

      await tester.tap(find.text('Instrucciones de uso'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Un TIPO es una clasificación'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Acciones del tipo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar tipo'));
      await tester.pumpAndSettle();
      expect(find.text('Editar tipo de producto'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Acciones del tipo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar tipo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

class _TipoControllerFalso extends TipoProductoDinamicoController {
  static const _tipo = TipoProductoDinamico(
    id: 1,
    nombre: 'Repuestos',
    clave: 'repuestos',
  );

  @override
  Future<List<TipoProductoDinamico>> build() async => const [_tipo];

  @override
  Future<void> actualizar(TipoProductoDinamico entidad) async {
    state = AsyncValue.data([entidad]);
  }
}
