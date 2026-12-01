import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube la asignación de tipo y los valores locales de atributos.
class ValoresDinamicoSync {
  ValoresDinamicoSync(this._db);

  final AppDatabase _db;

  Future<void> pushTodos() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured || !await SupabaseConfig.hayRed()) return;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('ValoresDinamicoSync: sin negocio_id');
      return;
    }

    final client = SupabaseRestClient();
    final links = await _db.select(_db.productoTipoDinamico).get();
    if (links.isNotEmpty) {
      final now = DateTime.now().toUtc().toIso8601String();
      final rows = links
          .map(
            (link) => <String, dynamic>{
              'negocio_id': negocioId,
              'producto_id_local': link.productoId,
              'tipo_id_local': link.tipoId,
              'updated_at': link.updatedAt ?? now,
            },
          )
          .toList(growable: false);
      await client.upsert(
        table: 'producto_tipo_dinamico',
        rows: rows,
        onConflict: 'negocio_id,producto_id_local',
      );
      debugPrint('ValoresDinamicoSync: OK → ${rows.length} asignación(es)');
    }

    final valores = await _db.select(_db.productoAtributosDinamicos).get();
    if (valores.isEmpty) return;

    final now = DateTime.now().toUtc().toIso8601String();
    final rows = valores
        .map(
          (valor) => <String, dynamic>{
            'negocio_id': negocioId,
            'producto_id_local': valor.productoId,
            'atributo_id_local': valor.atributoId,
            'valor': valor.valor,
            'updated_at': now,
          },
        )
        .toList(growable: false);
    await client.upsert(
      table: 'producto_atributos_dinamicos',
      rows: rows,
      onConflict: 'negocio_id,producto_id_local,atributo_id_local',
    );
    debugPrint('ValoresDinamicoSync: OK → ${rows.length} valor(es)');
  }
}
