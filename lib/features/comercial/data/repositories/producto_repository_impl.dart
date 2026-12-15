import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/features/comercial/domain/repositories/i_producto_repository.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';
import 'package:fiscogest_rd/features/licencias/domain/licencia_limites_guard.dart';

/// Escrituras de ficha de producto (módulo comercial).
/// Solo encola entidad `producto` (§4.2). No toca kardex.
class ProductoRepositoryImpl extends IProductoRepository {
  ProductoRepositoryImpl(this.db);

  final AppDatabase db;

    Future<void> _encolarProducto(
    int productoId,
    String accion, {
    String origen = 'manual',
  }) async {
    try {
      await ProductoSync(db).encolarProducto(
        productoId,
        accion: accion,
        origen: origen,
      );
    } catch (e, st) {
      debugPrint('Cola comercial #$productoId: $e');
      debugPrint('$st');
    }
  }



  @override
  Future<void> actualizarCostoProducto({
    required int productoId,
    required double costoUnitario,
    required double cantidadAnterior,
    required double cantidadMovimiento,
  }) async {}

  @override
  Future<List<Producto>> obtenerProductos() async {
    final filas = await (db.select(
      db.productosTable,
    )..where((tbl) => tbl.activo.equals(1))).get();
    return filas
        .map(
          (p) => Producto(
            id: p.id,
            codigo: p.codigo,
            codigoBarras: p.codigoBarras,
            nombre: p.nombre,
            descripcion: p.descripcion,
            precioCompra: p.precioCompra ?? 0.0,
            gastosAsociados: p.gastosAsociados ?? 0.0,
            costoPromedio: p.costoPromedio ?? 0.0,
            precioVenta: p.precioVenta ?? 0.0,
            margenGanancia: p.margenGanancia,
            precioMinimo: p.precioMinimo,
            precioMayorista: p.precioMayorista,
            precioEspecial: p.precioEspecial,
            fechaInicioOferta: null,
            fechaFinOferta: null,
            stock: p.stock,
            stockMinimo: p.stockMinimo,
            stockMaximo: p.stockMaximo,
            categoriaId: p.categoriaId,
            marcaId: p.marcaId,
            unidadMedidaId: p.unidadMedidaId,
            activo: p.activo == 1,
          ),
        )
        .toList();
  }

  @override
  Future<int> guardarProducto(Producto producto, int idUsuario) async {
    final id = await db.transaction(() async {
      await LicenciaLimitesGuard(db).registrarProductoNuevo();
      return db.into(db.productosTable).insert(
            ProductosTableCompanion.insert(
              codigo: producto.codigo,
              codigoBarras: Value(producto.codigoBarras),
              nombre: producto.nombre,
              descripcion: Value(producto.descripcion),
              precioCompra: Value(producto.precioCompra),
              gastosAsociados: Value(producto.gastosAsociados),
              costoPromedio: Value(producto.costoPromedio),
              precioVenta: Value(producto.precioVenta),
              margenGanancia: Value(producto.margenGanancia),
              precioMinimo: Value(producto.precioMinimo),
              precioMayorista: Value(producto.precioMayorista),
              precioEspecial: Value(producto.precioEspecial),
              stock: Value(producto.stock),
              stockMinimo: Value(producto.stockMinimo),
              stockMaximo: Value(producto.stockMaximo),
              categoriaId: producto.categoriaId,
              marcaId: producto.marcaId,
              unidadMedidaId: producto.unidadMedidaId,
              activo: Value(producto.activo ? 1 : 0),
            ),
          );
    });
    if (id > 0) {
      await _encolarProducto(id, 'upsert', origen: 'producto_guardado_legacy');
    }
    return id;
  }

  @override
  Future<void> actualizarProducto(Producto producto) async {
    final pid = producto.id;
    if (pid == null) return;
    await (db.update(db.productosTable)..where((p) => p.id.equals(pid))).replace(
      ProductosTableCompanion(
        id: Value(pid),
        codigo: Value(producto.codigo),
        codigoBarras: Value(producto.codigoBarras),
        nombre: Value(producto.nombre),
        descripcion: Value(producto.descripcion),
        precioCompra: Value(producto.precioCompra),
        gastosAsociados: Value(producto.gastosAsociados),
        costoPromedio: Value(producto.costoPromedio),
        precioVenta: Value(producto.precioVenta),
        margenGanancia: Value(producto.margenGanancia),
        precioMinimo: Value(producto.precioMinimo),
        precioMayorista: Value(producto.precioMayorista),
        precioEspecial: Value(producto.precioEspecial),
        stock: Value(producto.stock),
        stockMinimo: Value(producto.stockMinimo),
        stockMaximo: Value(producto.stockMaximo),
        categoriaId: Value(producto.categoriaId),
        marcaId: Value(producto.marcaId),
        unidadMedidaId: Value(producto.unidadMedidaId),
        activo: Value(producto.activo ? 1 : 0),
      ),
    );
    await _encolarProducto(pid, 'upsert', origen: 'producto_actualizado_legacy');
  }

  @override
  Future<void> eliminarProducto(int id) async {
    await (db.update(db.productosTable)..where((t) => t.id.equals(id))).write(
      const ProductosTableCompanion(activo: Value(0)),
    );
    // Soft-delete: sincroniza ficha con upsert (activo=false).
    await _encolarProducto(id, 'upsert', origen: 'producto_eliminado_legacy');
  }
}
