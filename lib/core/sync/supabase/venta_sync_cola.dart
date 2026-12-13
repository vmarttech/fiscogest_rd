import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/venta_sync.dart';

/// Puente de diagnóstico/consumo hacia la cola genérica de ventas.
class VentaSyncCola {
  VentaSyncCola(this._db);

  final AppDatabase _db;

  Future<void> procesarPendientes() async {
    try {
      final enviadas = await VentaSync(_db).pushPendientes();
      if (enviadas > 0) {
        debugPrint('VentaSyncCola: $enviadas movimiento(s) enviado(s)');
      }
    } catch (e, st) {
      debugPrint('VentaSyncCola.procesarPendientes: $e');
      debugPrint('$st');
    }
  }
}
