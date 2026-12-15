import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';

/// Caja: sesiones y movimientos (§4.4 / §6 / §8).
/// Excluye sesiones automáticas [AUTO_DIA_PLAN]. No toca ventas.
class CajaSync {
  CajaSync(this._db);
  final AppDatabase _db;

  static const int _lote = 20;
  static const String _marcaAuto = '[AUTO_DIA_PLAN]';

  bool _esAuto(CajaSesionData s) =>
      s.observacion?.startsWith(_marcaAuto) ?? false;

  /// Legacy de tabla completa desactivado. Producción solo usa pushPendientes.
  /// No barre filas locales viejas ni hace backfill retrospectivo.
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'CajaSync.pushTodos está desactivado; sincronice por cola con pushPendientes.',
    );
  }

  /// Orden §4.4: sesiones primero, luego movimientos por fecha/id.
  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      return 0;
    }
    if (!SupabaseConfig.isConfigured) return 0;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('CajaSync: sin negocio_id para cola');
      return 0;
    }
    final nid = negocioId.trim();
    final cola = ColaMovimientosSync(_db);

    var procesados = 0;
    procesados += await _pushSesionesPendientes(cola, nid);
    procesados += await _pushMovimientosPendientes(cola, nid);
    return procesados;
  }

  Future<int> _pushSesionesPendientes(
    ColaMovimientosSync cola,
    String nid,
  ) async {
    final eventos = await cola.pendientes(
      negocioId: nid,
      entidad: 'sesion_caja',
      limite: 200,
    );
    if (eventos.isEmpty) return 0;

    final locales = await _db.select(_db.cajaSesionesTable).get();
    final porId = {for (final s in locales) s.id: s};

    final upsertIds = <int>{};
    final eventosPorId = <int, List<int>>{};
    var procesados = 0;

    for (final evento in eventos) {
      final eventoId = _asInt(evento['id']);
      final entidadId = _asInt(evento['entidad_id']);
      final accion = ((evento['accion'] as String?) ?? '').trim();

      if (accion == 'delete') {
        if (entidadId == null || eventoId == null) continue;
        try {
          await SupabaseRestClient().delete(
            table: 'caja_sesiones',
            filters: {
              'negocio_id': 'eq.$nid',
              'id_local': 'eq.$entidadId',
            },
          );
          await cola.marcarCompleto(eventoId);
          procesados++;
        } catch (e, st) {
          await cola.registrarFallo(eventoId, e.toString());
          debugPrint('CajaSync delete sesión #$entidadId: $e');
          debugPrint('$st');
        }
        continue;
      }

      if (entidadId == null) continue;
      final sesion = porId[entidadId];
      if (sesion == null || _esAuto(sesion)) {
        if (eventoId != null) await cola.marcarCompleto(eventoId);
        continue;
      }
      upsertIds.add(entidadId);
      if (eventoId != null) {
        eventosPorId.putIfAbsent(entidadId, () => []).add(eventoId);
      }
    }

    if (upsertIds.isEmpty) return procesados;

    final lista = upsertIds.map((id) => porId[id]!).toList()
      ..sort((a, b) {
        final c = a.fechaApertura.compareTo(b.fechaApertura);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

    for (var i = 0; i < lista.length; i += _lote) {
      final fin = i + _lote > lista.length ? lista.length : i + _lote;
      final chunk = lista.sublist(i, fin);
      final payload =
          chunk.map((s) => _payloadSesion(s, nid)).toList(growable: false);
      try {
        await SupabaseRestClient().upsert(
          table: 'caja_sesiones',
          rows: payload,
          onConflict: 'negocio_id,id_local',
        );
      } catch (e, st) {
        for (final s in chunk) {
          for (final eid in eventosPorId[s.id] ?? <int>[]) {
            await cola.registrarFallo(eid, e.toString());
          }
        }
        debugPrint('CajaSync lote sesión: $e');
        debugPrint('$st');
        rethrow;
      }
      for (final s in chunk) {
        for (final eid in eventosPorId[s.id] ?? <int>[]) {
          await cola.marcarCompleto(eid);
        }
      }
      procesados += chunk.length;
      debugPrint(
        'CajaSync cola: lote sesión ${i ~/ _lote + 1} → ${payload.length}',
      );
    }
    return procesados;
  }

  Future<int> _pushMovimientosPendientes(
    ColaMovimientosSync cola,
    String nid,
  ) async {
    final eventos = await cola.pendientes(
      negocioId: nid,
      entidad: 'caja_movimiento',
      limite: 200,
    );
    if (eventos.isEmpty) return 0;

    final locales = await _db.select(_db.cajaMovimientosTable).get();
    final porId = {for (final m in locales) m.id: m};

    final upsertIds = <int>{};
    final eventosPorId = <int, List<int>>{};
    var procesados = 0;

    for (final evento in eventos) {
      final eventoId = _asInt(evento['id']);
      final entidadId = _asInt(evento['entidad_id']);
      final accion = ((evento['accion'] as String?) ?? '').trim();

      if (accion == 'delete') {
        if (entidadId == null || eventoId == null) continue;
        try {
          await SupabaseRestClient().delete(
            table: 'caja_movimientos',
            filters: {
              'negocio_id': 'eq.$nid',
              'id_local': 'eq.$entidadId',
            },
          );
          await cola.marcarCompleto(eventoId);
          procesados++;
        } catch (e, st) {
          await cola.registrarFallo(eventoId, e.toString());
          debugPrint('CajaSync delete mov #$entidadId: $e');
          debugPrint('$st');
        }
        continue;
      }

      if (entidadId == null) continue;
      final mov = porId[entidadId];
      if (mov == null) {
        if (eventoId != null) await cola.marcarCompleto(eventoId);
        continue;
      }
      upsertIds.add(entidadId);
      if (eventoId != null) {
        eventosPorId.putIfAbsent(entidadId, () => []).add(eventoId);
      }
    }

    if (upsertIds.isEmpty) return procesados;

    // §4.4: por fecha, luego id_local
    final lista = upsertIds.map((id) => porId[id]!).toList()
      ..sort((a, b) {
        final c = a.fecha.compareTo(b.fecha);
        return c != 0 ? c : a.id.compareTo(b.id);
      });

    for (var i = 0; i < lista.length; i += _lote) {
      final fin = i + _lote > lista.length ? lista.length : i + _lote;
      final chunk = lista.sublist(i, fin);
      final payload =
          chunk.map((m) => _payloadMov(m, nid)).toList(growable: false);
      try {
        await SupabaseRestClient().upsert(
          table: 'caja_movimientos',
          rows: payload,
          onConflict: 'negocio_id,id_local',
        );
      } catch (e, st) {
        for (final m in chunk) {
          for (final eid in eventosPorId[m.id] ?? <int>[]) {
            await cola.registrarFallo(eid, e.toString());
          }
        }
        debugPrint('CajaSync lote movimiento: $e');
        debugPrint('$st');
        rethrow;
      }
      for (final m in chunk) {
        for (final eid in eventosPorId[m.id] ?? <int>[]) {
          await cola.marcarCompleto(eid);
        }
      }
      procesados += chunk.length;
      debugPrint(
        'CajaSync cola: lote mov ${i ~/ _lote + 1} → ${payload.length}',
      );
    }
    return procesados;
  }

  Map<String, dynamic> _payloadSesion(CajaSesionData s, String negocioId) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': s.id,
      'fecha_apertura': s.fechaApertura.toUtc().toIso8601String(),
      'fondo_inicial': s.fondoInicial,
      'usuario_id_local': s.usuarioId,
      'estado': s.estado,
      'fecha_cierre': s.fechaCierre?.toUtc().toIso8601String(),
      'saldo_teorico': s.saldoTeorico,
      'monto_contado': s.montoContado,
      'diferencia': s.diferencia,
      'observacion': s.observacion,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> _payloadMov(CajaMovimientoData m, String negocioId) {
    final refId =
        (m.referenciaId.abs() > 2147483647) ? 0 : m.referenciaId;
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': m.id,
      'tipo': m.tipo.name,
      'referencia_tipo': m.referenciaTipo.name,
      'referencia_id': refId,
      'monto': m.monto,
      'forma_pago': m.formaPago.name,
      'saldo_anterior': m.saldoAnterior,
      'saldo_nuevo': m.saldoNuevo,
      'fecha': m.fecha.toUtc().toIso8601String(),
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
