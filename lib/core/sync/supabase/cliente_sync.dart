import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';

/// Sincronización de clientes por cola de movimientos.
/// Informe §4.1 / §6 / §8.
class ClienteSync {
  ClienteSync(this._db);
  final AppDatabase _db;

  static const int _lote = 20;

  /// Respaldo inactivo: no lo invoca el motor de sync.
  Future<void> pushTodos() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured) return;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('ClienteSync: sin negocio_id');
      return;
    }

    final rows = await _db.select(_db.clientesTable).get();
    if (rows.isEmpty) {
      debugPrint('ClienteSync: no hay clientes locales');
      return;
    }

    final payload = rows
        .map((c) => _payloadCliente(c, negocioId))
        .toList(growable: false);

    await SupabaseRestClient().upsert(
      table: 'clientes',
      rows: payload,
      onConflict: 'negocio_id,id_local',
    );
    debugPrint('ClienteSync pushTodos: OK → ${payload.length} cliente(s)');
  }

  /// Solo eventos pendientes (`entidad = cliente`).
  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      return 0;
    }
    if (!SupabaseConfig.isConfigured) return 0;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('ClienteSync: sin negocio_id para cola');
      return 0;
    }
    final nid = negocioId.trim();

    final cola = ColaMovimientosSync(_db);
    final eventos = await cola.pendientes(
      negocioId: nid,
      entidad: 'cliente',
      limite: 200,
    );
    if (eventos.isEmpty) {
      debugPrint('ClienteSync: sin movimientos pendientes');
      return 0;
    }

    final locales = await _db.select(_db.clientesTable).get();
    final porId = {for (final c in locales) c.id: c};

    final upsertIds = <int>{};
    final eventosPorCliente = <int, List<int>>{};
    var procesados = 0;

    for (final evento in eventos) {
      final eventoId = _asInt(evento['id']);
      final entidadId = _asInt(evento['entidad_id']);
      final accion = ((evento['accion'] as String?) ?? '').trim();

      if (accion == 'delete') {
        if (entidadId == null || eventoId == null) continue;
        try {
          await SupabaseRestClient().delete(
            table: 'clientes',
            filters: {
              'negocio_id': 'eq.$nid',
              'id_local': 'eq.$entidadId',
            },
          );
          await cola.marcarCompleto(eventoId);
          procesados++;
        } catch (e, st) {
          await cola.registrarFallo(eventoId, e.toString());
          debugPrint('ClienteSync cola delete #$entidadId: $e');
          debugPrint('$st');
        }
        continue;
      }

      if (entidadId == null) continue;
      final cliente = porId[entidadId];
      if (cliente == null) {
        if (eventoId != null) await cola.marcarCompleto(eventoId);
        continue;
      }

      upsertIds.add(entidadId);
      if (eventoId != null) {
        eventosPorCliente.putIfAbsent(entidadId, () => []).add(eventoId);
      }
    }

    if (upsertIds.isEmpty) return procesados;

    // §4.1: orden id_local ASC (sin columna de fecha de actualización local).
    final lista = upsertIds.map((id) => porId[id]!).toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    for (var i = 0; i < lista.length; i += _lote) {
      final fin = i + _lote > lista.length ? lista.length : i + _lote;
      final chunk = lista.sublist(i, fin);
      final remotos = await SupabaseRestClient().select(
        table: 'clientes',
        filters: {'negocio_id': 'eq.$nid'},
        order: 'id_local.asc',
      );
      final remotosIds = <int>{};
      for (final r in remotos) {
        final idRemoto = _asInt(r['id_local']);
        if (idRemoto != null) remotosIds.add(idRemoto);
      }

      final nuevos = <Map<String, dynamic>>[];

      try {
        for (final c in chunk) {
          final payload = _payloadCliente(c, nid);
          if (remotosIds.contains(c.id)) {
            final cuerpoPatch = Map<String, dynamic>.from(payload)
              ..remove('negocio_id')
              ..remove('id_local');

            await SupabaseRestClient().patch(
              table: 'clientes',
              filters: {
                'negocio_id': 'eq.$nid',
                'id_local': 'eq.${c.id}',
              },
              body: cuerpoPatch,
            );
          } else {
            nuevos.add(payload);
          }
        }

        if (nuevos.isNotEmpty) {
          await SupabaseRestClient().upsert(
            table: 'clientes',
            rows: nuevos,
            onConflict: 'negocio_id,id_local',
          );
        }
      } catch (e, st) {
        for (final c in chunk) {
          for (final idEvento in eventosPorCliente[c.id] ?? <int>[]) {
            await cola.registrarFallo(idEvento, e.toString());
          }
        }
        debugPrint('ClienteSync cola lote ${i ~/ _lote + 1}: $e');
        debugPrint('$st');
        rethrow;
      }

      for (final c in chunk) {
        for (final idEvento in eventosPorCliente[c.id] ?? <int>[]) {
          await cola.marcarCompleto(idEvento);
        }
      }
      procesados += chunk.length;
      debugPrint(
        'ClienteSync cola: lote ${i ~/ _lote + 1} → ${chunk.length} cliente(s)',
      );
    }

    return procesados;
  }

  Map<String, dynamic> _payloadCliente(
    ClientesTableData c,
    String negocioId,
  ) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': c.id,
      'codigo': c.codigo,
      'nombre': c.nombre,
      'telefono': c.telefono,
      'rnc_cedula': c.rncCedula,
      'activo': c.activo,
      'correo': c.correo,
      'direccion': c.direccion,
      'whatsapp': c.whatsapp,
      'saldo_pendiente': c.saldoPendiente,
      'ingreso_mensual': c.ingresoMensual,
      'limite_cuota_mensual': c.limiteCuotaMensual,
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
