import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

class CuentaPorCobrarSync {
  CuentaPorCobrarSync(this._db);

  final AppDatabase _db;
  static const int _lote = 20;
  static const String _tablaCuenta = 'cuentas_cobrar';
  static const String _tablaCobro = 'cobros_cxc';

  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return 0;
    if (!SupabaseConfig.isConfigured) return 0;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('CuentaPorCobrarSync: sin negocio_id para cola');
      return 0;
    }
    final nid = negocioId.trim();
    final cola = ColaMovimientosSync(_db);

    final filas = await _db
        .customSelect(
          '''
          SELECT id, entidad_id, accion
          FROM cola_sincronizacion
          WHERE entidad = ?
            AND estado = 'pendiente'
            AND (negocio_id = ? OR negocio_id IS NULL OR negocio_id = '')
          ORDER BY datetime(fecha_creacion) ASC, id ASC
          LIMIT ?
          ''',
          variables: [
            const Variable<String>('cuenta_por_cobrar'),
            Variable<String>(nid),
            const Variable<int>(200),
          ],
        )
        .get();

    if (filas.isEmpty) return 0;

    final eventosPorCuenta = <int, List<int>>{};
    for (final fila in filas) {
      final eventoId = _asInt(fila.data['id']);
      final cuentaId = _asInt(fila.data['entidad_id']);
      final accion = (fila.data['accion'] as String? ?? '').trim();
      if (eventoId == null || cuentaId == null) continue;

      if (accion == 'delete') {
        try {
          await SupabaseRestClient().delete(
            table: _tablaCuenta,
            filters: {'negocio_id': 'eq.$nid', 'id_local': 'eq.$cuentaId'},
          );
          await cola.marcarCompleto(eventoId);
        } catch (e, st) {
          await cola.registrarFallo(eventoId, e.toString());
          debugPrint('CuentaPorCobrarSync delete #$cuentaId: $e');
          debugPrint('$st');
        }
        continue;
      }

      eventosPorCuenta.putIfAbsent(cuentaId, () => <int>[]).add(eventoId);
    }

    if (eventosPorCuenta.isEmpty) return 0;
    var procesados = 0;

    for (final entry in eventosPorCuenta.entries) {
      final cuentaId = entry.key;
      final eventoIds = entry.value;
      try {
        final cuenta = await _leerCuenta(cuentaId);
        if (cuenta == null) {
          for (final id in eventoIds) {
            await cola.marcarCompleto(id);
          }
          procesados += eventoIds.length;
          continue;
        }

        await SupabaseRestClient().upsert(
          table: _tablaCuenta,
          rows: [_payloadCuenta(cuenta, nid)],
          onConflict: 'negocio_id,id_local',
        );

        final cobros = await _leerCobros(cuentaId);
        final cobroRows =
            cobros.map((cobro) => _payloadCobro(cobro, nid)).toList();

        for (var i = 0; i < cobroRows.length; i += _lote) {
          final fin = (i + _lote > cobroRows.length)
              ? cobroRows.length
              : i + _lote;
          await SupabaseRestClient().upsert(
            table: _tablaCobro,
            rows: cobroRows.sublist(i, fin),
            onConflict: 'negocio_id,id_local',
          );
        }

        for (final id in eventoIds) {
          await cola.marcarCompleto(id);
        }
        procesados += eventoIds.length;
      } catch (e, st) {
        for (final id in eventoIds) {
          await cola.registrarFallo(id, e.toString());
        }
        debugPrint('CuentaPorCobrarSync cuenta #$cuentaId: $e');
        debugPrint('$st');
        rethrow;
      }
    }
    return procesados;
  }

  Future<Map<String, Object?>?> _leerCuenta(int cuentaId) async {
    final fila = await _db
        .customSelect(
          '''
          SELECT
            c.id,
            c.cliente_id,
            cl.nombre AS cliente_nombre,
            c.venta_id,
            c.monto_original,
            c.monto_abonado,
            c.saldo_pendiente,
            c.fecha_vencimiento,
            c.estado,
            c.tasa_interes,
            c.numero_cuotas,
            c.monto_interes_total,
            COALESCE(c.abono_inicial_pactado, 0.0) AS abono_inicial_pactado
          FROM cuentas_cobrar_table c
          LEFT JOIN clientes_table cl ON cl.id = c.cliente_id
          WHERE c.id = ?
          ''',
          variables: [Variable<int>(cuentaId)],
        )
        .getSingleOrNull();
    return fila?.data;
  }

  Future<List<Map<String, Object?>>> _leerCobros(int cuentaId) async {
    final filas = await _db
        .customSelect(
          '''
          SELECT id, cuenta_cobrar_id, fecha, monto_abonado,
                 forma_pago, saldo_anterior, saldo_actual
          FROM cobros_table
          WHERE cuenta_cobrar_id = ?
          ORDER BY id ASC
          ''',
          variables: [Variable<int>(cuentaId)],
        )
        .get();
    return filas.map((fila) => fila.data).toList(growable: false);
  }

  Map<String, dynamic> _payloadCuenta(
    Map<String, Object?> row,
    String negocioId,
  ) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': _asInt(row['id']),
      'cliente_id_local': _asInt(row['cliente_id']),
      'nombre_cliente': row['cliente_nombre'],
      'venta_id_local': _asInt(row['venta_id']),
      'monto_original': _asDouble(row['monto_original']),
      'monto_pagado': _asDouble(row['monto_abonado']),
      'saldo': _asDouble(row['saldo_pendiente']),
      'fecha': DateTime.now().toUtc().toIso8601String(),
      'vencimiento': _fechaIso(row['fecha_vencimiento']),
      'estado': row['estado'] as String? ?? 'pendiente',
      'numero_cuotas': _asInt(row['numero_cuotas']) ?? 1,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> _payloadCobro(
    Map<String, Object?> row,
    String negocioId,
  ) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': _asInt(row['id']),
      'cuenta_id_local': _asInt(row['cuenta_cobrar_id']),
      'fecha': _fechaIso(row['fecha']),
      'monto_abonado': _asDouble(row['monto_abonado']),
      'forma_pago': row['forma_pago'] as String? ?? 'efectivo',
      'saldo_anterior': _asDouble(row['saldo_anterior']),
      'saldo_actual': _asDouble(row['saldo_actual']),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  String? _fechaIso(Object? raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw.toUtc().toIso8601String();
    if (raw is int) {
      final ms = raw.abs() > 10000000000 ? raw : raw * 1000;
      return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();
    }
    if (raw is double) {
      final ms = raw.abs() > 10000000000 ? raw : raw * 1000;
      return DateTime
          .fromMillisecondsSinceEpoch(ms.round(), isUtc: true)
          .toIso8601String();
    }
    final texto = raw.toString().trim();
    if (texto.isEmpty) return null;
    final entero = int.tryParse(texto);
    if (entero != null) return _fechaIso(entero);
    return texto;
  }

  double _asDouble(Object? raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  int? _asInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }
}
