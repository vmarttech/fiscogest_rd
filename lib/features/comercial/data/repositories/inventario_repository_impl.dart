import 'dart:async';

import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/features/comercial/domain/repositories/i_inventario_repository.dart';

class InventarioRepositoryImpl implements IInventarioRepository {
  InventarioRepositoryImpl(this._db);
  final AppDatabase _db;

  Future<void> _sincronizarStockProducto(int productoId) async {
    try {
      final sync = ProductoSync(_db);
      await sync.encolarProducto(
        productoId,
        accion: 'upsert',
        origen: 'ajuste_stock_legacy',
      );
      // Guardado local inmediato. La subida queda en segundo plano;
      // SyncEngine/Scheduler la drena cuando haya red.
      Future<void>(() async {
        try {
          if (SupabaseConfig.isConfigured && await SupabaseConfig.hayRed()) {
            await sync.pushPendientes();
          }
        } catch (_) {
          // La cola SQLite conserva el evento para un próximo drenaje.
        }
      }).ignore();
    } catch (e) {
      debugPrint('InventarioRepository cola producto #$productoId: $e');
    }
  }

  @override
  Future<double?> obtenerStockActual(int productoId) async {
    final registro =
        await (_db.select(_db.productosTable)
              ..where((fila) => fila.id.equals(productoId))
              ..limit(1))
            .getSingleOrNull();
    return registro?.stock;
  }

  @override
  Future<void> aumentarExistencias({
    required int productoId,
    required double cantidad,
  }) async {
    final registro =
        await (_db.select(_db.productosTable)
              ..where((fila) => fila.id.equals(productoId))
              ..limit(1))
            .getSingleOrNull();
    final actual = registro?.stock ?? 0.0;
    final nuevoStock = actual + cantidad;
    await (_db.update(_db.productosTable)
          ..where((fila) => fila.id.equals(productoId)))
        .write(ProductosTableCompanion(stock: Value(nuevoStock)));
    await _sincronizarStockProducto(productoId);
  }

  @override
  Future<void> descontarExistencias({
    required int productoId,
    required double cantidad,
  }) async {
    final registro =
        await (_db.select(_db.productosTable)
              ..where((fila) => fila.id.equals(productoId))
              ..limit(1))
            .getSingleOrNull();
    final actual = registro?.stock ?? 0.0;
    if (actual < cantidad) {
      throw StateError('Existencias insuficientes para producto: $productoId');
    }
    final nuevoStock = actual - cantidad;
    await (_db.update(_db.productosTable)
          ..where((fila) => fila.id.equals(productoId)))
        .write(ProductosTableCompanion(stock: Value(nuevoStock)));
    await _sincronizarStockProducto(productoId);
  }
}
