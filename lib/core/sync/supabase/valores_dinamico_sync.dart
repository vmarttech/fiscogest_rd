import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube por cola la asignación de tipo y valores de un producto.
class ValoresDinamicoSync {
  ValoresDinamicoSync(this._db);

  final AppDatabase _db;

  @Deprecated('No usar pushTodos; use pushPendientes().')
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'ValoresDinamicoSync.pushTodos legacy está desactivado; use pushPendientes().',
    );
  }

  Future<void> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured || !await SupabaseConfig.hayRed()) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) return;

    final cola = ColaMovimientosSync(_db);
    const entidad = 'producto_dinamico';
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
        final rawProducto = datos['productoId'];
        if (rawProducto is! num) {
          throw Exception('Falta productoId en evento $eventoId');
        }
        final productoId = rawProducto.toInt();
        final now = DateTime.now().toUtc().toIso8601String();

        final links = await (_db.select(_db.productoTipoDinamico)
              ..where((t) => t.productoId.equals(productoId)))
            .get();
        if (links.isEmpty) {
          throw Exception('Producto $productoId no tiene tipo dinámico asignado');
        }
        final link = links.first;
        await client.upsert(
          table: 'producto_tipo_dinamico',
          rows: [
            <String, dynamic>{
              'negocio_id': negocioId,
              'producto_id_local': link.productoId,
              'tipo_id_local': link.tipoId,
              'updated_at': link.updatedAt ?? now,
            },
          ],
          onConflict: 'negocio_id,producto_id_local',
        );

        final valores = await (_db.select(_db.productoAtributosDinamicos)
              ..where((t) => t.productoId.equals(productoId)))
            .get();
        if (valores.isNotEmpty) {
          await client.upsert(
            table: 'producto_atributos_dinamicos',
            rows: valores
                .map(
                  (valor) => <String, dynamic>{
                    'negocio_id': negocioId,
                    'producto_id_local': valor.productoId,
                    'atributo_id_local': valor.atributoId,
                    'valor': valor.valor,
                    'updated_at': now,
                  },
                )
                .toList(growable: false),
            onConflict: 'negocio_id,producto_id_local,atributo_id_local',
          );
        }

        await cola.marcarCompleto(eventoId);
        debugPrint('ValoresDinamicoSync cola: producto $productoId sincronizado');
      } catch (e) {
        await cola.registrarFallo(eventoId, e.toString());
        debugPrint('ValoresDinamicoSync fallo evento $eventoId: $e');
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
