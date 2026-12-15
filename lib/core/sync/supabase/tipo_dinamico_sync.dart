import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube por cola los tipos de producto personalizados.
class TipoDinamicoSync {
  TipoDinamicoSync(this._db);

  final AppDatabase _db;

  @Deprecated('No usar pushTodos; use pushPendientes().')
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'TipoDinamicoSync.pushTodos legacy está desactivado; use pushPendientes().',
    );
  }

  Future<void> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured || !await SupabaseConfig.hayRed()) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) return;

    final cola = ColaMovimientosSync(_db);
    const entidad = 'tipo_producto_dinamico';
    final eventos = await cola.pendientes(
      negocioId: negocioId,
      entidad: entidad,
      limite: 100,
    );
    if (eventos.isEmpty) return;

    final client = SupabaseRestClient();
    for (final evento in eventos) {
      final eventoId = (evento['id'] as num).toInt();
      try {
        final datos = _datos(evento);
        final rawId = datos['tipoId'];
        if (rawId is! num) throw Exception('Falta tipoId en evento $eventoId');

        final row = await (_db.select(_db.tiposProductoDinamicos)
              ..where((t) => t.id.equals(rawId.toInt())))
            .getSingleOrNull();
        if (row == null) throw Exception('Tipo local ${rawId.toInt()} no existe');

        final now = DateTime.now().toUtc().toIso8601String();
        await client.upsert(
          table: 'tipos_producto_dinamicos',
          rows: [
            <String, dynamic>{
              'negocio_id': negocioId,
              'id_local': row.id,
              'nombre': row.nombre,
              'clave': row.clave,
              'descripcion': row.descripcion,
              'es_sistema': row.esSistema,
              'activo': row.activo,
              'created_at': row.createdAt,
              'updated_at': now,
            },
          ],
          onConflict: 'negocio_id,id_local',
        );
        await cola.marcarCompleto(eventoId);
        debugPrint('TipoDinamicoSync cola: tipo ${row.id} sincronizado');
      } catch (e) {
        await cola.registrarFallo(eventoId, e.toString());
        debugPrint('TipoDinamicoSync fallo evento $eventoId: $e');
      }
    }
  }

  Map<String, dynamic> _datos(Map<dynamic, dynamic> evento) {
    final raw = evento['payload'];
    final Map<String, dynamic> cuerpo = raw is String
        ? jsonDecode(raw) as Map<String, dynamic>
        : raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final rawDatos = cuerpo['datos'];
    return rawDatos is Map
        ? Map<String, dynamic>.from(rawDatos)
        : cuerpo;
  }
}
