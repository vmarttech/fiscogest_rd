import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

class FioSync {
  FioSync(this._db);

  final AppDatabase _db;

  @Deprecated('No usar pushTodos; la sincronización por cola usa pushPendientes.')
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'FioSync.pushTodos legacy está desactivado; use pushPendientes().',
    );
  }

  Future<void> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('FioSync: sin negocio_id');
      return;
    }

    final cola = ColaMovimientosSync(_db);
    const entidad = 'fio';
    final pendientes = await cola.pendientes(
      negocioId: negocioId,
      entidad: entidad,
      limite: 100,
    );
    if (pendientes.isEmpty) return;

    final cliente = SupabaseRestClient();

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
          throw Exception('Payload de cola inválido para evento $eventoId');
        }

        final datosRaw = cuerpo['datos'];
        final datos = datosRaw is Map
            ? Map<String, dynamic>.from(datosRaw)
            : <String, dynamic>{};

        final entidadId = (evento['entidad_id'] as num?)?.toInt();
        final rawId = datos['fioId'];
        int? fioId = rawId is int
            ? rawId
            : rawId is num
                ? rawId.toInt()
                : rawId is String
                    ? int.tryParse(rawId)
                    : null;
        fioId ??= entidadId;

        if (fioId == null) {
          throw Exception('No se resolvió fioId del evento $eventoId');
        }
        final fioIdFinal = fioId;

        final fio = await (_db.select(_db.fiosTable)
              ..where((t) => t.id.equals(fioIdFinal)))
            .getSingleOrNull();
        if (fio == null) {
          throw Exception('Fio local $fioId no existe para sincronizar');
        }

        await cliente.upsert(
          table: 'fios',
          rows: [_payload(negocioId: negocioId, fio: fio)],
          onConflict: 'negocio_id,id_local',
        );
        await cola.marcarCompleto(eventoId);
        debugPrint('FioSync cola: fio ${fio.id} sincronizado');
      } catch (e) {
        await cola.registrarFallo(eventoId, e.toString());
        debugPrint('FioSync fallo evento $eventoId: $e');
      }
    }
  }

  Map<String, dynamic> _payload({
    required String negocioId,
    required FioData fio,
  }) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': fio.id,
      'nombre_cliente': fio.nombreCliente,
      'monto_original': fio.montoOriginal,
      'monto_abonado': fio.montoAbonado,
      'saldo_pendiente': fio.saldoPendiente,
      'fecha': fio.fecha.toUtc().toIso8601String(),
      'nota': fio.nota,
      'estado': fio.estado,
      'venta_id_local': fio.ventaId,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }
}
