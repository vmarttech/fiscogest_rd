import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube pedidos de licencia por cola: solo el pedido creado/marcado.
class PedidoSync {
  PedidoSync(this._db);

  final AppDatabase _db;

  @Deprecated('No usar pushTodos; la sincronización por cola usa pushPendientes.')
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'PedidoSync.pushTodos legacy está desactivado; use pushPendientes().',
    );
  }

  /// Encola un pedido local por referencia y empuja su cola pendiente.
  Future<void> pushPedidoPorReferencia(String referencia) async {
    final ref = referencia.trim();
    if (ref.isEmpty) return;
    if (!SupabaseConfig.isConfigured) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) return;

    final row = await (_db.select(_db.pedidosLicenciaTable)
          ..where((t) => t.referencia.equals(ref)))
        .getSingleOrNull();
    if (row == null) {
      throw Exception('Pedido local no encontrado por referencia: $ref');
    }

    await ColaMovimientosSync(_db).encolar(
      negocioId: negocioId,
      entidad: 'pedido_licencia',
      entidadId: row.id,
      accion: 'upsert',
      payload: {'referencia': ref},
    );
    await pushPendientes();
  }

  Future<void> pushPendientes() async {
    if (!SupabaseConfig.isConfigured) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('PedidoSync: sin negocio_id');
      return;
    }

    final cola = ColaMovimientosSync(_db);
    const entidad = 'pedido_licencia';
    final pendientes = await cola.pendientes(
      negocioId: negocioId,
      entidad: entidad,
      limite: 100,
    );
    if (pendientes.isEmpty) return;

    final client = SupabaseRestClient();
    for (final evento in pendientes) {
      final eventoId = (evento['id'] as num).toInt();
      try {
        final cuerpoRaw = evento['payload'];
        final Map<String, dynamic> cuerpo;
        if (cuerpoRaw is String) {
          cuerpo = jsonDecode(cuerpoRaw) as Map<String, dynamic>;
        } else if (cuerpoRaw is Map) {
          cuerpo = Map<String, dynamic>.from(cuerpoRaw);
        } else {
          throw Exception('Payload inválido en evento $eventoId');
        }

        final datosRaw = cuerpo['datos'];
        final datos = datosRaw is Map
            ? Map<String, dynamic>.from(datosRaw)
            : Map<String, dynamic>.from(cuerpo);
        final referencia = datos['referencia']?.toString().trim();
        if (referencia == null || referencia.isEmpty) {
          throw Exception('Falta referencia en evento $eventoId');
        }

        final row = await (_db.select(_db.pedidosLicenciaTable)
              ..where((t) => t.referencia.equals(referencia)))
            .getSingleOrNull();
        if (row == null) {
          throw Exception('Pedido local $referencia no existe para sincronizar');
        }

        await client.upsert(
          table: 'pedidos_licencia',
          rows: [_payload(row, negocioId)],
          onConflict: 'referencia',
        );
        await cola.marcarCompleto(eventoId);
        debugPrint('PedidoSync cola: pedido $referencia sincronizado');
      } catch (e) {
        await cola.registrarFallo(eventoId, e.toString());
        debugPrint('PedidoSync fallo evento $eventoId: $e');
      }
    }
  }

  Map<String, dynamic> _payload(PedidosLicenciaTableData p, String negocioId) {
    DateTime? expira;
    final expRaw = p.fechaExpiracionPedido;
    if (expRaw.isNotEmpty) {
      expira = DateTime.tryParse(expRaw);
    }

    DateTime? creado;
    final creaRaw = p.fechaCreacion;
    if (creaRaw.isNotEmpty) {
      creado = DateTime.tryParse(creaRaw);
    }

    return <String, dynamic>{
      if (negocioId.isNotEmpty) 'negocio_id': negocioId,
      'referencia': p.referencia,
      'plan': p.plan,
      'vigencia_tipo': p.vigenciaTipo,
      'monto': p.monto,
      'estado': p.estado,
      'created_at':
          (creado ?? DateTime.now()).toUtc().toIso8601String(),
      if (expira != null) 'expires_at': expira.toUtc().toIso8601String(),
    };
  }
}
