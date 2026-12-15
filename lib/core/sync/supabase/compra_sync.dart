import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/compra.dart';

/// Sync de compras: cabecera + detalle juntos (§4.3 / §6 / §8).
/// No toca kardex ni stock; solo tablas compras / compras_detalle.
class CompraSync {
  CompraSync(this._db);
  final AppDatabase _db;

  static const int _lote = 20;

  /// Respaldo inactivo en el motor.
  Future<void> pushTodos() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured) return;
    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('CompraSync: sin negocio_id');
      return;
    }

    final compras = await _db.select(_db.comprasTable).get();
    if (compras.isEmpty) {
      debugPrint('CompraSync: no hay compras locales');
    } else {
      final payload =
          compras.map((c) => _payloadCompra(c, negocioId)).toList(growable: false);
      await SupabaseRestClient().upsert(
        table: 'compras',
        rows: payload,
        onConflict: 'negocio_id,id_local',
      );
      debugPrint('CompraSync pushTodos: OK → ${payload.length} compra(s)');
    }

    final dets = await _db.select(_db.detalleCompraTable).get();
    if (dets.isEmpty) {
      debugPrint('CompraSync: no hay detalle local');
      return;
    }
    final detPayload =
        dets.map((d) => _payloadDetalle(d, negocioId)).toList(growable: false);
    for (var i = 0; i < detPayload.length; i += _lote) {
      final fin = i + _lote > detPayload.length ? detPayload.length : i + _lote;
      final chunk = detPayload.sublist(i, fin);
      await SupabaseRestClient().upsert(
        table: 'compras_detalle',
        rows: chunk,
        onConflict: 'negocio_id,id_local',
      );
    }
    debugPrint('CompraSync pushTodos: OK → ${detPayload.length} detalle(s)');
  }

  /// Solo cola `entidad = compra`. Padre antes que hijo; completo solo si ambos OK.
  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      return 0;
    }
    if (!SupabaseConfig.isConfigured) return 0;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('CompraSync: sin negocio_id para cola');
      return 0;
    }
    final nid = negocioId.trim();

    final cola = ColaMovimientosSync(_db);
    final eventos = await cola.pendientes(
      negocioId: nid,
      entidad: 'compra',
      limite: 200,
    );
    if (eventos.isEmpty) {
      debugPrint('CompraSync: sin movimientos pendientes');
      return 0;
    }

    final locales = await _db.select(_db.comprasTable).get();
    final porId = {for (final c in locales) c.id: c};

    final upsertIds = <int>{};
    final eventosPorCompra = <int, List<int>>{};
    var procesados = 0;

    for (final evento in eventos) {
      final eventoId = _asInt(evento['id']);
      final entidadId = _asInt(evento['entidad_id']);
      final accion = ((evento['accion'] as String?) ?? '').trim();

      // Delete: hijos primero, luego padre.
      if (accion == 'delete') {
        if (entidadId == null || eventoId == null) continue;
        try {
          await SupabaseRestClient().delete(
            table: 'compras_detalle',
            filters: {
              'negocio_id': 'eq.$nid',
              'compra_id': 'eq.$entidadId',
            },
          );
          await SupabaseRestClient().delete(
            table: 'compras',
            filters: {
              'negocio_id': 'eq.$nid',
              'id_local': 'eq.$entidadId',
            },
          );
          await cola.marcarCompleto(eventoId);
          procesados++;
        } catch (e, st) {
          await cola.registrarFallo(eventoId, e.toString());
          debugPrint('CompraSync cola delete #$entidadId: $e');
          debugPrint('$st');
        }
        continue;
      }

      if (entidadId == null) continue;
      final compra = porId[entidadId];
      if (compra == null) {
        // Ya no existe local: no reintentar eternamente.
        if (eventoId != null) await cola.marcarCompleto(eventoId);
        continue;
      }
      upsertIds.add(entidadId);
      if (eventoId != null) {
        eventosPorCompra.putIfAbsent(entidadId, () => []).add(eventoId);
      }
    }

    if (upsertIds.isEmpty) return procesados;

    // Orden id_local ASC (cabeceras).
    final lista = upsertIds.map((id) => porId[id]!).toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    for (var i = 0; i < lista.length; i += _lote) {
      final fin = i + _lote > lista.length ? lista.length : i + _lote;
      final chunk = lista.sublist(i, fin);
      final idsChunk = chunk.map((c) => c.id).toList(growable: false);
      final payload =
          chunk.map((c) => _payloadCompra(c, nid)).toList(growable: false);

      // 1) Cabecera
      try {
        await SupabaseRestClient().upsert(
          table: 'compras',
          rows: payload,
          onConflict: 'negocio_id,id_local',
        );
      } catch (e, st) {
        for (final c in chunk) {
          for (final eid in eventosPorCompra[c.id] ?? <int>[]) {
            await cola.registrarFallo(eid, e.toString());
          }
        }
        debugPrint('CompraSync cola lote cabecera ${i ~/ _lote + 1}: $e');
        debugPrint('$st');
        rethrow;
      }

      // 2) Detalle de esas compras (lote 20). id_local = id texto local (legacy ok).
      final dets = (await _db.select(_db.detalleCompraTable).get())
          .where((d) => idsChunk.contains(d.compraId))
          .toList()
        ..sort((a, b) => a.id.compareTo(b.id));

      try {
        for (var j = 0; j < dets.length; j += _lote) {
          final finD = j + _lote > dets.length ? dets.length : j + _lote;
          final detChunk = dets.sublist(j, finD);
          final detPayload = detChunk
              .map((d) => _payloadDetalle(d, nid))
              .toList(growable: false);
          if (detPayload.isEmpty) continue;
          await SupabaseRestClient().upsert(
            table: 'compras_detalle',
            rows: detPayload,
            onConflict: 'negocio_id,id_local',
          );
        }
      } catch (e, st) {
        // No marcar completo: reintento del evento reenvía cabecera + detalle.
        for (final c in chunk) {
          for (final eid in eventosPorCompra[c.id] ?? <int>[]) {
            await cola.registrarFallo(eid, e.toString());
          }
        }
        debugPrint('CompraSync cola lote detalle ${i ~/ _lote + 1}: $e');
        debugPrint('$st');
        rethrow;
      }

      // 3) Solo ahora: completo
      for (final c in chunk) {
        for (final eid in eventosPorCompra[c.id] ?? <int>[]) {
          await cola.marcarCompleto(eid);
        }
      }
      procesados += chunk.length;
      debugPrint(
        'CompraSync cola: lote ${i ~/ _lote + 1} → '
        '${payload.length} compra(s), ${dets.length} detalle(s)',
      );
    }

    return procesados;
  }

  Map<String, dynamic> _payloadCompra(ComprasTableData c, String negocioId) {
    final estado = c.estado;
    final estadoStr =
        estado is String ? estado : estado.toString().split('.').last;
    final compraRapida = esRegistroCompraRapida(
      observaciones: c.observaciones,
      nombreProveedor: c.nombreProveedor,
    );
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': c.id,
      'proveedor_id': c.proveedorId,
      'nombre_proveedor': c.nombreProveedor,
      'numero_comprobante': compraRapida ? '' : c.numeroComprobante,
      'tipo_comprobante': c.tipoComprobante,
      'ncf': c.ncf,
      'forma_pago': compraRapida ? 'contado' : c.formaPago,
      'condicion_pago': compraRapida ? 'contado' : c.condicionPago,
      'dias_credito': compraRapida ? 0 : c.diasCredito,
      'fecha_emision': c.fechaEmision.toUtc().toIso8601String(),
      'fecha_confirmacion': c.fechaConfirmacion?.toUtc().toIso8601String(),
      'fecha_vencimiento': c.fechaVencimiento?.toUtc().toIso8601String(),
      'fecha_recepcion': c.fechaRecepcion?.toUtc().toIso8601String(),
      'fecha_pago': c.fechaPago?.toUtc().toIso8601String(),
      'subtotal_sin_impuestos': c.subtotalSinImpuestos,
      'monto_descuento_global': c.montoDescuentoGlobal,
      'tasa_impuesto': c.tasaImpuesto,
      'monto_impuesto': c.montoImpuesto,
      'total_compra': c.totalCompra,
      'estado': estadoStr,
      'observaciones': c.observaciones,
      'creado_en': c.creadoEn.toUtc().toIso8601String(),
      'actualizado_en': c.actualizadoEn?.toUtc().toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// id_local = id texto local del detalle (soporta legacy "123_L0").
  /// compra_id remoto = id_local de la cabecera (mismo negocio).
  Map<String, dynamic> _payloadDetalle(
    DetalleCompraTableData d,
    String negocioId,
  ) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': d.id,
      'compra_id': d.compraId,
      'producto_id': d.productoId,
      'nombre_producto': d.nombreProducto,
      'cantidad': d.cantidad ?? 0,
      'costo_unitario': d.costoUnitario ?? 0,
      'flete_unitario': d.fleteUnitario ?? 0,
      'seguro_unitario': d.seguroUnitario ?? 0,
      'aranceles_unitario': d.arancelesUnitario ?? 0,
      'gastos_unitario': d.gastosUnitario ?? 0,
      'descuento_porcentaje': d.descuentoPorcentaje ?? 0,
      'monto_descuento_linea': d.montoDescuentoLinea ?? 0,
      'subtotal_linea': d.subtotalLinea ?? 0,
      'base_imponible_linea': d.baseImponibleLinea ?? 0,
      'itbis_linea': d.itbisLinea ?? 0,
      'total_linea': d.totalLinea ?? 0,
      'costo_adquisicion': d.costoAdquisicion ?? 0,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
