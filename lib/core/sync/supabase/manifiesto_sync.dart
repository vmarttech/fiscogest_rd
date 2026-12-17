import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Cola local para manifiestos de traslado entre almacenes.
///
/// La nube puede no tener aún las tablas remotas; en ese caso el evento queda
/// en cola, se registra el fallo y se reintenta en el siguiente ciclo. Nunca
/// modifica existencias ni el movimiento de stock.
class ManifiestoSync {
  ManifiestoSync(this._db);

  final AppDatabase _db;

  static const _especificaciones = [
    {'entidad': 'manifiesto_cabecera', 'tabla': 'manifiesto_cabeceras'},
    {'entidad': 'manifiesto_detalle', 'tabla': 'manifiesto_detalles'},
    {'entidad': 'manifiesto_config', 'tabla': 'manifiesto_config_global'},
    {'entidad': 'manifiesto_acta', 'tabla': 'manifiesto_actas_custodia'},
  ];

  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) {
      return 0;
    }
    if (!SupabaseConfig.isConfigured) {
      return 0;
    }
    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('ManifiestoSync: sin negocio_id para cola');
      return 0;
    }
    final nid = negocioId.trim();
    final cola = ColaMovimientosSync(_db);
    var procesados = 0;

    for (final espec in _especificaciones) {
      final entidad = espec['entidad']!;
      final tabla = espec['tabla']!;
      final eventos = await cola.pendientes(
        negocioId: nid,
        entidad: entidad,
        limite: 100,
      );
      if (eventos.isEmpty) {
        debugPrint('ManifiestoSync $entidad: sin movimientos pendientes');
        continue;
      }

      for (var i = 0; i < eventos.length; i += 50) {
        final fin = i + 50 > eventos.length ? eventos.length : i + 50;
        final lote = eventos.sublist(i, fin);
        final filas = <Map<String, dynamic>>[];

        for (final evento in lote) {
          final datos = _datos(evento);
          if (datos == null) {
            final eventoId = _entero(evento['id']);
            if (eventoId != null) {
              await cola.marcarCompleto(eventoId);
            }
            continue;
          }
          datos['negocio_id'] = nid;
          filas.add(datos);
        }

        if (filas.isEmpty) {
          continue;
        }
        try {
          await SupabaseRestClient().upsert(
            table: tabla,
            rows: filas,
            onConflict: 'negocio_id,id_local',
          );
          for (final evento in lote) {
            final eventoId = _entero(evento['id']);
            if (eventoId != null) {
              await cola.marcarCompleto(eventoId);
            }
          }
          procesados += filas.length;
          debugPrint(
            'ManifiestoSync $entidad: lote ${i ~/ 50 + 1} → ${filas.length}',
          );
        } catch (e, st) {
          for (final evento in lote) {
            final eventoId = _entero(evento['id']);
            if (eventoId != null) {
              await cola.registrarFallo(eventoId, e.toString());
            }
          }
          debugPrint('ManifiestoSync $entidad lote ${i ~/ 50 + 1}: $e');
          debugPrint('$st');
        }
      }
    }

    return procesados;
  }

  Map<String, dynamic>? _datos(Map<String, Object?> evento) {
    try {
      final raw = evento['payload'];
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
      if (raw is String && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final datos = decoded['datos'];
        if (datos is Map) {
          return Map<String, dynamic>.from(datos);
        }
      }
    } catch (_) {
      // Payload corrupto: no se lanza para no frenar el resto del engine.
    }
    return null;
  }

  int? _entero(Object? valor) {
    if (valor is int) {
      return valor;
    }
    if (valor is num) {
      return valor.toInt();
    }
    if (valor is String) {
      return int.tryParse(valor.trim());
    }
    return null;
  }
}
