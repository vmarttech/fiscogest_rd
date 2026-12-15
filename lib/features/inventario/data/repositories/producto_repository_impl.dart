import 'package:fiscogest_rd/features/licencias/domain/licencia_limites_guard.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/features/inventario/domain/enums/tipo_movimiento.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/kardex.dart';
import 'package:fiscogest_rd/features/inventario/domain/interfaces/i_producto_repository.dart';
import 'package:fiscogest_rd/features/inventario/domain/interfaces/ikardex_repository.dart';
import 'package:fiscogest_rd/features/inventario/data/mappers/producto_mapper.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_dao.dart';

class ProductoRepositoryImpl implements IProductoRepository {
  ProductoRepositoryImpl(this._db, this._kardexRepo);
  final AppDatabase _db;
  final IKardexRepository _kardexRepo;

  /// Encola ficha de producto. No toca kardex. Nunca bloquea lo local.
    Future<void> _encolarProducto(
    int productoId,
    String accion, {
    String origen = 'manual',
  }) async {
    try {
      await ProductoSync(_db).encolarProducto(
        productoId,
        accion: accion,
        origen: origen,
      );
    } catch (e, st) {
      debugPrint('Cola movimientos producto #$productoId: $e');
      debugPrint('$st');
    }
  }

  @override
  Future<void> encolarFichaProducto(
    int productoId, {
    String origen = 'manual',
  }) async {
    await _encolarProducto(productoId, 'upsert', origen: origen);
  }

  @override
  Future<void> empujarProductosPendientes() async {
    await _pushProductoPendientesSiHayRed();
  }



  Future<void> _pushProductoPendientesSiHayRed() async {
    try {
      if (SupabaseConfig.isConfigured && await SupabaseConfig.hayRed()) {
        await ProductoSync(_db).pushPendientes();
      }
    } catch (e) {
      debugPrint('ProductoSync pushPendientes: $e');
    }
  }

  @override
  Future<List<Producto>> obtenerProductos() async {
    return _db.transaction(() async {
      final results = await (_db.select(
        _db.productosTable,
      )..where((t) => t.activo.equals(1))).get();
      if (results.isEmpty) return <Producto>[];

      final ids = results.map((p) => p.id).toList();
      final idsReconciliados = <int>{};
      final movimientos = await (_db.select(_db.kardexTable)
            ..where((k) => k.productoId.isIn(ids))
            ..orderBy([
              (k) => OrderingTerm.desc(k.fechaMovimiento),
              (k) => OrderingTerm.desc(k.id),
            ]))
          .get();
      final ultimoSaldoPorProducto = <int, double>{};
      for (final movimiento in movimientos) {
        ultimoSaldoPorProducto.putIfAbsent(
          movimiento.productoId,
          () => movimiento.saldoNuevo,
        );
      }

      final stockAlmacenDao = StockAlmacenDao(_db);
      final almacenPrincipalId = await stockAlmacenDao.idPrincipal();
      for (final producto in results) {
        final saldoKardex = ultimoSaldoPorProducto[producto.id];
        if (saldoKardex == null || producto.stock == saldoKardex) continue;
        await (_db.update(_db.productosTable)
              ..where((p) => p.id.equals(producto.id)))
            .write(ProductosTableCompanion(stock: Value(saldoKardex)));
        idsReconciliados.add(producto.id);
        if (almacenPrincipalId != null) {
          await stockAlmacenDao.setCantidad(
            producto.id,
            almacenPrincipalId,
            saldoKardex,
          );
        }
      }

      for (final productoId in idsReconciliados) {
        await _encolarProducto(
            productoId,
            'upsert',
            origen: 'reconciliacion_stock',
          );
      }

      final reconciliados = await (_db.select(
        _db.productosTable,
      )..where((t) => t.activo.equals(1))).get();
      return reconciliados.map(ProductoDataMapper.toDomain).toList();
    });
  }

  @override
  Future<Producto?> obtenerProductoPorId(int id) async {
    final query = _db.select(_db.productosTable)..where((t) => t.id.equals(id));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return ProductoDataMapper.toDomain(row);
  }

  @override
  Future<Producto?> obtenerProductoPorCodigo(String codigo) async {
    final query = _db.select(_db.productosTable)
      ..where((t) => t.codigo.equals(codigo));
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return ProductoDataMapper.toDomain(row);
  }

  @override
  Future<int> guardarProducto(
    Producto producto,
    int idUsuario, {
    bool encolar = true,
    bool empujarAhora = true,
  }) async {
    final id = await _db.transaction(() async {
      final companion = ProductoDataMapper.toCompanion(producto);

      // ✅ DECISIÓN: INSERT si es nuevo, UPDATE si ya existe
      if (producto.id == null) {
        // PRODUCTO NUEVO → tope de plan + INSERT
        await LicenciaLimitesGuard(_db).registrarProductoNuevo();
        final idGenerado = await _db.into(_db.productosTable).insert(companion);
        await _kardexRepo.registrarMovimiento(
          Kardex(
            id: null,
            productoId: idGenerado,
            tipoMovimiento: TipoMovimiento.entrada,
            cantidad: producto.stock ?? 0.0,
            saldoAnterior: 0,
            saldoNuevo: producto.stock ?? 0.0,
            costoUnitario: producto.precioCompra,
            totalMovimiento: producto.precioCompra * (producto.stock ?? 0.0),
            fechaMovimiento: DateTime.now(),
            documentoReferencia: 'INGRESO INICIAL',
            observacion: 'Registro al crear producto',
            usuarioId: idUsuario,
          ),
        );
        return idGenerado;
      } else {
        // PRODUCTO EXISTENTE → SOLO UPDATE, SIN movimiento
        await (_db.update(
          _db.productosTable,
        )..where((t) => t.id.equals(producto.id!))).write(companion);
        return producto.id!;
      }
    });
        if (id > 0) {
      if (encolar) {
        await _encolarProducto(id, 'upsert', origen: 'producto_guardado');
        if (empujarAhora) {
          await _pushProductoPendientesSiHayRed();
        }
      }
    }

    return id;
  }

  @override
  Future<bool> actualizarProducto(
    Producto producto, {
    bool encolar = true,
    bool empujarAhora = true,
  }) async {
    if (producto.id == null) return false;
    final rowsAffected =
        await (_db.update(_db.productosTable)
              ..where((t) => t.id.equals(producto.id!)))
            .write(ProductoDataMapper.toCompanion(producto));
        if (rowsAffected > 0) {
      if (encolar) {
        await _encolarProducto(
          producto.id!,
          'upsert',
          origen: 'producto_actualizado',
        );
        if (empujarAhora) {
          await _pushProductoPendientesSiHayRed();
        }
      }
    }

    return rowsAffected > 0;
  }

  @override
  Future<bool> eliminarProducto(int id) async {
    final rowsAffected =
        await (_db.update(_db.productosTable)..where((t) => t.id.equals(id)))
            .write(const ProductosTableCompanion(activo: Value(0)));
    if (rowsAffected > 0) {
      // Soft-delete local (activo=0): sincroniza ficha con upsert.
      await _encolarProducto(id, 'upsert', origen: 'producto_eliminado');
      await _pushProductoPendientesSiHayRed();
    }
    return rowsAffected > 0;
  }
}
