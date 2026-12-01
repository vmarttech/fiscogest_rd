import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube los atributos locales definidos para los tipos de producto.
class AtributoDinamicoSync {
  AtributoDinamicoSync(this._db);

  final AppDatabase _db;

  Future<void> pushTodos() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured || !await SupabaseConfig.hayRed()) return;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('AtributoDinamicoSync: sin negocio_id');
      return;
    }

    final atributos = await _db.select(_db.atributosProductoDinamicos).get();
    if (atributos.isEmpty) return;

    final now = DateTime.now().toUtc().toIso8601String();
    final rows = atributos
        .map(
          (atributo) => <String, dynamic>{
            'negocio_id': negocioId,
            'id_local': atributo.id,
            'tipo_id_local': atributo.tipoId,
            'nombre': atributo.nombre,
            'clave': atributo.clave,
            'tipo_dato': atributo.tipoDato,
            'requerido': atributo.requerido,
            'opciones_json': atributo.opcionesJson,
            'orden': atributo.orden,
            'activo': atributo.activo,
            'updated_at': now,
          },
        )
        .toList(growable: false);

    await SupabaseRestClient().upsert(
      table: 'atributos_producto_dinamicos',
      rows: rows,
      onConflict: 'negocio_id,id_local',
    );
    debugPrint('AtributoDinamicoSync: OK → ${rows.length} atributo(s)');
  }
}
