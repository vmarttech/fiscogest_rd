import 'package:fiscogest_rd/core/sync/supabase/renovar_token.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/cliente_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/dispositivo_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/pedido_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/tipo_dinamico_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/atributo_dinamico_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/valores_dinamico_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/sync_pull.dart';
import 'package:fiscogest_rd/core/sync/supabase/usuario_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/venta_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/compra_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/manifiesto_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/caja_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/fio_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/cuenta_por_cobrar_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';

/// Único punto de entrada para sync del negocio + plataforma.
///
/// Día a día: usuarios, productos, clientes, (ventas… se irán sumando).
/// Plataforma: pedidos_licencia, dispositivos_licencia.
class SyncEngine {
  SyncEngine(this._db);
  final AppDatabase _db;

  /// Local → Supabase (todas las tablas registradas).
  Future<void> pushAll() async {
    if (!SupabaseConfig.isConfigured) {
      debugPrint('SyncEngine.pushAll: Supabase no configurado');
      return;
    }
    await RenovarToken.asegurar();
    final jwt = await SesionNube.tokenVigente();
    final hayJwt = jwt != null && jwt.isNotEmpty;
    if (!hayJwt) {
      debugPrint(
        'SyncEngine.pushAll: sin JWT vigente — se omite push '
        '(inicie sesión con red para EmitirToken).',
      );
      return;
    }
    debugPrint('SyncEngine.pushAll: inicio');
    Future<void> step(String name, Future<void> Function() fn) async {
      try {
        await fn();
      } catch (e, st) {
        debugPrint('SyncEngine.pushAll [$name]: $e');
        debugPrint('$st');
      }
    }

    await step('licencia', () => LicenciaSync(_db).pushAlNegocio());
    await step('dispositivos', () => DispositivoSync(_db).pushEsteEquipo());
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      debugPrint('SyncEngine.pushAll: plan local sin sync operativo');
      return;
    }
    await step('productos', () => ProductoSync(_db).pushPendientes());
    await step('usuarios', () => UsuarioSync(_db).pushPendientes());
    await step('pedidos', () => PedidoSync(_db).pushPendientes());
    // Inventario dinámico depende de los productos y de su catálogo local.
    await step('tipos_dinamicos', () => TipoDinamicoSync(_db).pushPendientes());
    await step(
      'atributos_dinamicos',
      () => AtributoDinamicoSync(_db).pushPendientes(),
    );
    await step(
      'valores_dinamicos',
      () => ValoresDinamicoSync(_db).pushPendientes(),
    );
    await step('clientes', () => ClienteSync(_db).pushPendientes());
    await step('ventas', () => VentaSync(_db).pushPendientes());
    await step('compras', () => CompraSync(_db).pushPendientes());
    await step('manifiestos', () => ManifiestoSync(_db).pushPendientes());
    await step('caja', () => CajaSync(_db).pushPendientes());
    await step('fios', () => FioSync(_db).pushPendientes());
    await step(
      'cuentas_por_cobrar',
      () => CuentaPorCobrarSync(_db).pushPendientes(),
    );
    debugPrint('SyncEngine.pushAll: fin');
  }

  /// Supabase → local (negocio actual vía NegocioLocal / pull).
  Future<void> pullAll() async {
    if (!SupabaseConfig.isConfigured) {
      debugPrint('SyncEngine.pullAll: Supabase no configurado');
      return;
    }
    debugPrint('SyncEngine.pullAll: inicio');
    try {
      await SyncPull(_db).pullTodoElNegocio();
      // Cuando existan pulls de ventas/caja, se llaman aquí o dentro de SyncPull.
      debugPrint('SyncEngine.pullAll: OK');
    } catch (e, st) {
      debugPrint('SyncEngine.pullAll: $e');
      debugPrint('$st');
      rethrow;
    }
  }
}
