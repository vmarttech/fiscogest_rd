import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';

/// Ficha maestra de producto (§4.2). No sincroniza kardex ni stock_almacen.
class ProductoSync {
  ProductoSync(this._db);
  final AppDatabase _db;

  static const int _lote = 20;

  @Deprecated('No usar pushTodos; use pushPendientes().')
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'ProductoSync.pushTodos legacy está desactivado; use pushPendientes().',
    );
  }


  /// Encola la ficha actual del producto para que [pushPendientes] suba el
  /// saldo y demás datos maestros. No sincroniza kardex ni stock_almacen.
  Future<void> encolarProducto(
    int productoId, {
    String accion = 'upsert',
    String origen = 'manual',
  }) async {
    try {
      final negocioId = await NegocioLocal.getId();
      if (negocioId == null || negocioId.trim().isEmpty) return;

      final row = await (_db.select(_db.productosTable)
            ..where((t) => t.id.equals(productoId)))
          .getSingleOrNull();

      await ColaMovimientosSync(_db).encolar(
        negocioId: negocioId.trim(),
        entidad: 'producto',
        entidadId: productoId,
        accion: accion,
        payload: <String, Object?>{
          'productoId': productoId,
          'origen': origen,
          if (row != null) 'codigo': row.codigo,
          if (row != null) 'nombre': row.nombre,
          if (row != null) 'activo': row.activo,
          if (row != null) 'stock': row.stock,
        },
      );
    } catch (e, st) {
      debugPrint('ProductoSync encolarProducto #$productoId: $e');
      debugPrint('$st');
    }
  }

  /// Solo pendientes de cola (`entidad = producto`).
  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      return 0;
    }
    if (!SupabaseConfig.isConfigured) return 0;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('ProductoSync: sin negocio_id para cola');
      return 0;
    }
    final nid = negocioId.trim();

    final cola = ColaMovimientosSync(_db);
    final eventos = await cola.pendientes(
      negocioId: nid,
      entidad: 'producto',
      limite: 200,
    );
    if (eventos.isEmpty) {
      debugPrint('ProductoSync: sin movimientos pendientes');
      return 0;
    }

    final locales = await _db.select(_db.productosTable).get();
    final porId = {for (final p in locales) p.id: p};

    final upsertIds = <int>{};
    final eventosPorProducto = <int, List<int>>{};
    var procesados = 0;

    for (final evento in eventos) {
      final eventoId = _asInt(evento['id']);
      final entidadId = _asInt(evento['entidad_id']);
      final accion = ((evento['accion'] as String?) ?? '').trim();

      if (accion == 'delete') {
        if (entidadId == null || eventoId == null) continue;
        try {
          await SupabaseRestClient().delete(
            table: 'productos',
            filters: {
              'negocio_id': 'eq.$nid',
              'id_local': 'eq.$entidadId',
            },
          );
          await cola.marcarCompleto(eventoId);
          procesados++;
        } catch (e, st) {
          await cola.registrarFallo(eventoId, e.toString());
          debugPrint('ProductoSync cola delete #$entidadId: $e');
          debugPrint('$st');
        }
        continue;
      }

      if (entidadId == null) continue;
      final producto = porId[entidadId];
      if (producto == null) {
        if (eventoId != null) await cola.marcarCompleto(eventoId);
        continue;
      }
      upsertIds.add(entidadId);
      if (eventoId != null) {
        eventosPorProducto.putIfAbsent(entidadId, () => []).add(eventoId);
      }
    }

    if (upsertIds.isEmpty) return procesados;

    // §4.2: id_local ASC (sin fecha de actualización en tabla).
    final lista = upsertIds.map((id) => porId[id]!).toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    for (var i = 0; i < lista.length; i += _lote) {
      final fin = i + _lote > lista.length ? lista.length : i + _lote;
      final chunk = lista.sublist(i, fin);
      final payload =
          chunk.map((p) => _payloadProducto(p, nid)).toList(growable: false);

      try {
        await SupabaseRestClient().upsert(
          table: 'productos',
          rows: payload,
          onConflict: 'negocio_id,id_local',
        );
      } catch (e, st) {
        for (final p in chunk) {
          for (final idEvento in eventosPorProducto[p.id] ?? <int>[]) {
            await cola.registrarFallo(idEvento, e.toString());
          }
        }
        debugPrint('ProductoSync cola lote ${i ~/ _lote + 1}: $e');
        debugPrint('$st');
        rethrow;
      }

      for (final p in chunk) {
        for (final idEvento in eventosPorProducto[p.id] ?? <int>[]) {
          await cola.marcarCompleto(idEvento);
        }
      }
      procesados += chunk.length;
      debugPrint(
        'ProductoSync cola: lote ${i ~/ _lote + 1} → ${payload.length} producto(s)',
      );
    }

    return procesados;
  }

  /// Payload de ficha (mismo contrato que pushTodos). No incluye kardex.
  Map<String, dynamic> _payloadProducto(
    ProductoData p,
    String negocioId,
  ) {
    final payload = <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': p.id,
      'codigo': p.codigo,
      'nombre': p.nombre,
      'precio_venta': p.precioVenta ?? 0,
      'precio_compra': p.precioCompra ?? 0,
      'stock': p.stock ?? 0,
      'activo': p.activo == 1,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      'stock_minimo': p.stockMinimo ?? 0,
    };

    if (p.categoriaId != 0) {
      payload['categoria_id_local'] = p.categoriaId;
    }
    if (p.marcaId != 0) {
      payload['marca_id_local'] = p.marcaId;
    }
    if (p.unidadMedidaId != 0) {
      payload['unidad_medida_id_local'] = p.unidadMedidaId;
    }

    final barcode = p.codigoBarras?.trim();
    if (barcode != null && barcode.isNotEmpty) {
      payload['codigo_barra'] = barcode;
    }

    return payload;
  }

  int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
