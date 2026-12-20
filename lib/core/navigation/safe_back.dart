import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';
import 'package:fiscogest_rd/core/navigation/teclado_retroceso.dart';

String _rutaAnterior(String path, String fallback) {
  if (path.startsWith('/admin/negocios/')) return '/admin/negocios';
  if (path.startsWith('/inventario/atributos-dinamicos/')) {
    return '/inventario/tipos-dinamicos';
  }
  if (path.startsWith('/inventario-fisico/capturar/')) {
    return '/inventario-fisico/listar';
  }
  if (path.startsWith('/ventas/cobro/cxc/')) return '/creditos/cuentas';
  if (path.startsWith('/compras/detalle/')) return '/compras/lista';
  if (path.startsWith('/compras/historial-costos/')) return '/compras';
  if (path.startsWith('/inventario/entrada/') ||
      path.startsWith('/inventario/salida/')) {
    return '/inventario';
  }
  if (path.startsWith('/diferencias-conteo-fisico/')) {
    return '/inventario-fisico/listar';
  }
  if (path.startsWith('/recepcion/')) return '/compras';
  if (path.startsWith('/reports/detalle/')) return '/reports/hub';
  if (path.startsWith('/ventas/cotizaciones/')) return '/ventas';
  if (path.startsWith('/compras/cuentas-pagar/')) {
    return '/compras/cuentas-pagar';
  }

  const rutasAnteriores = <String, String>{
    '/admin/negocios': '/configuracion',
    '/admin/avisos/nuevo': '/configuracion',
    '/admin/campanas': '/configuracion',
    '/admin/campanas/nueva': '/admin/campanas',
    '/ofertas-disponibles': '/',
    '/productos/nuevo': '/inventario',
    '/registrar-ajuste': '/lista-ajustes',
    '/lista-ajustes': '/inventario',
    '/transferencias/registrar': '/inventario',
    '/presentaciones': '/inventario',
    '/ventas/simulador-credito': '/ventas',
    '/usuarios': '/configuracion',
    '/licencia': '/configuracion',
    '/licencia/comprar': '/licencia',
    '/licencia/activar': '/licencia',
    '/licencia/admin': '/licencia',
    '/legal/privacidad': '/configuracion',
    '/legal/terminos': '/configuracion',
    '/legal/eliminar-cuenta': '/configuracion',
    '/contabilidad/asientos/nuevo': '/contabilidad',
    '/contabilidad/asientos/detalle': '/contabilidad',
    '/nomina/planillas': '/nomina',
    '/nomina/prestaciones': '/nomina',
  };
  final explicit = rutasAnteriores[path];
  if (explicit != null) return explicit;

  final slash = path.lastIndexOf('/');
  if (slash > 0) return path.substring(0, slash);
  return fallback;
}

/// Leading uniforme para páginas secundarias que usan un Scaffold propio.
Widget safeBackButton(BuildContext context, {required String fallback}) {
  return IconButton(
    tooltip: 'Atrás',
    icon: const Icon(Icons.arrow_back),
    onPressed: () => safeBack(context, fallback: fallback),
  );
}

void safeBack(BuildContext context, {String fallback = '/'}) {
  if (ocultarTecladoSiVisible(context)) return;
  final router = GoRouter.of(context);
  final path = router.routerDelegate.currentConfiguration.uri.path;
  // Compra rápida solo está disponible en Simplificado; nunca regresar al
  // formulario de compra normal desde esta pantalla.
  if (path == '/compras/rapida') {
    context.go('/');
    return;
  }
  if (router.canPop()) {
    router.pop();
    return;
  }
  if (path == '/' || path.isEmpty) return;
  final previous = _rutaAnterior(path, fallback);
  if (path != previous) context.go(previous);
}

/// Botón atrás del sistema (Android):
/// - Si hay historial → pop
/// - Si no está en dashboard → ir a /
/// - Si está en / → preguntar salir
Future<void> handleSystemBack(
  BuildContext context, {
  required String currentPath,
}) async {
  final router = GoRouter.of(context);

  if (router.canPop()) {
    router.pop();
    return;
  }

  if (currentPath != '/' && currentPath.isNotEmpty) {
    final previous = _rutaAnterior(currentPath, '/');
    if (previous != currentPath) context.go(previous);
    return;
  }

  final salir = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(ServicioIdioma.t(ctx, 'Salir')),
      content: Text(ServicioIdioma.t(ctx, '¿Quieres salir de la app?')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ServicioIdioma.t(ctx, 'No')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ServicioIdioma.t(ctx, 'Sí')),
        ),
      ],
    ),
  );

  if (salir == true) {
    await SystemNavigator.pop();
  }
}
