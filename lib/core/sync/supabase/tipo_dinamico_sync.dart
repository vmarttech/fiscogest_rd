import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube el catálogo local de tipos de producto personalizados.
class TipoDinamicoSync {
  TipoDinamicoSync(this._db);

  final AppDatabase _db;

  Future<void> pushTodos() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured || !await SupabaseConfig.hayRed()) return;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('TipoDinamicoSync: sin negocio_id');
      return;
    }

    final tipos = await _db.select(_db.tiposProductoDinamicos).get();
    if (tipos.isEmpty) return;

    final now = DateTime.now().toUtc().toIso8601String();
    final rows = tipos
        .map(
          (tipo) => <String, dynamic>{
            'negocio_id': negocioId,
            'id_local': tipo.id,
            'nombre': tipo.nombre,
            'clave': tipo.clave,
            'descripcion': tipo.descripcion,
            'es_sistema': tipo.esSistema,
            'activo': tipo.activo,
            'created_at': tipo.createdAt,
            'updated_at': now,
          },
        )
        .toList(growable: false);

    await SupabaseRestClient().upsert(
      table: 'tipos_producto_dinamicos',
      rows: rows,
      onConflict: 'negocio_id,id_local',
    );
    debugPrint('TipoDinamicoSync: OK → ${rows.length} tipo(s)');
  }
}
