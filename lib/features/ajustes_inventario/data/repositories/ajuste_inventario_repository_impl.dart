import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/features/ajustes_inventario/domain/entities/ajuste_inventario.dart';
import 'package:fiscogest_rd/features/ajustes_inventario/domain/repositories/ajuste_inventario_repository.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/kardex.dart';
import 'package:fiscogest_rd/features/inventario/domain/enums/tipo_movimiento.dart';
import 'package:fiscogest_rd/features/inventario/data/datasources/drift_kardex_datasource.dart';
import 'package:fiscogest_rd/features/inventario/data/repositories/kardex_repository_impl.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_dao.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';

class AjusteInventarioRepositoryImpl implements AjusteInventarioRepository {
  AjusteInventarioRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<void> registrarAjuste(AjusteInventario ajuste) async {
    await _db.transaction(() async {
      final ajusteId = await _db
          .into(_db.ajusteInventarioTable)
          .insert(
            AjusteInventarioTableCompanion(
              productoId: Value(ajuste.productoId),
              tipoAjuste: Value(ajuste.tipoAjuste),
              cantidad: Value(ajuste.cantidad),
              motivo: Value(ajuste.motivo),
              observaciones: Value(ajuste.observaciones),
              usuarioId: Value(ajuste.usuarioId),
              fechaCreacion: Value(ajuste.fechaCreacion.millisecondsSinceEpoch),
            ),
          );
      await _actualizarExistenciasEnTransaccion(
        ajuste.productoId,
        ajuste.cantidad,
        ajuste.tipoAjuste,
        usuarioId: ajuste.usuarioId,
        documentoReferencia: 'Ajuste inventario #$ajusteId',
        motivo: ajuste.motivo,
      );
    });
    await _encolarYEmpujarProducto(ajuste.productoId);
  }

  @override
  Future<List<AjusteInventario>> listarAjustes() async {
    final registros = await _db.select(_db.ajusteInventarioTable).get();
    return registros
        .map(
          (fila) => AjusteInventario(
            id: fila.id,
            productoId: fila.productoId,
            tipoAjuste: fila.tipoAjuste,
            cantidad: fila.cantidad,
            motivo: fila.motivo,
            observaciones: fila.observaciones ?? '',
            usuarioId: fila.usuarioId,
            fechaCreacion: DateTime.fromMillisecondsSinceEpoch(
              fila.fechaCreacion,
            ),
          ),
        )
        .toList();
  }

  @override
  Future<void> actualizarExistencias(
    int productoId,
    double cantidad,
    String tipo,
  ) async {
    await _db.transaction(
      () => _actualizarExistenciasEnTransaccion(
        productoId,
        cantidad,
        tipo,
        usuarioId: 0,
        documentoReferencia: 'Ajuste inventario',
        motivo: 'Ajuste de inventario',
      ),
    );
    await _encolarYEmpujarProducto(productoId);
  }

  Future<void> _actualizarExistenciasEnTransaccion(
    int productoId,
    double cantidad,
    String tipo, {
    required int usuarioId,
    required String documentoReferencia,
    required String motivo,
  }) async {
    if (tipo.toLowerCase() != 'entrada' && tipo.toLowerCase() != 'salida') {
      throw StateError('Tipo de ajuste no válido: $tipo');
    }
    final producto = await (_db.select(
      _db.productosTable,
    )..where((p) => p.id.equals(productoId))).getSingleOrNull();
    if (producto == null) {
      throw StateError('Producto no encontrado: $productoId');
    }

    final stockDao = StockAlmacenDao(_db);
    final almacenId = await stockDao.idPrincipal();
    if (almacenId == null) {
      throw StateError('No hay almacén principal para aplicar el ajuste.');
    }
    final filaAlmacen =
        await (_db.select(_db.stockAlmacenTable)..where(
              (s) =>
                  s.productoId.equals(productoId) &
                  s.almacenId.equals(almacenId),
            ))
            .getSingleOrNull();
    // Si todavía no existe la fila del almacén, se inicializa desde el stock
    // del producto una sola vez; un cero ya registrado sí se respeta.
    final ultimoKardex = await (_db.select(_db.kardexTable)
          ..where((k) => k.productoId.equals(productoId))
          ..orderBy([
            (k) => OrderingTerm.desc(k.fechaMovimiento),
            (k) => OrderingTerm.desc(k.id),
          ])
          ..limit(1))
        .getSingleOrNull();
    // Kárdex es el saldo operativo más reciente. Reconciliar las otras dos
    // vistas con él antes de aplicar un nuevo ajuste evita vender/ajustar
    // unidades que ya constan como agotadas.
    final stockAnterior =
        ultimoKardex?.saldoNuevo ?? filaAlmacen?.cantidad ?? producto.stock ?? 0.0;
    final delta = tipo.toLowerCase() == 'entrada' ? cantidad : -cantidad;
    final stockNuevo = stockAnterior + delta;
    if (stockNuevo < -0.0000001) {
      throw StateError(
        'Stock insuficiente para el ajuste. Disponible: $stockAnterior',
      );
    }
    final stockSeguro = stockNuevo < 0 ? 0.0 : stockNuevo;

    await stockDao.setCantidad(productoId, almacenId, stockSeguro);
    await (_db.update(_db.productosTable)
          ..where((p) => p.id.equals(productoId)))
        .write(ProductosTableCompanion(stock: Value(stockSeguro)));

    await registrarEnKardex(
      Kardex(
        productoId: productoId,
        tipoMovimiento: delta >= 0
            ? TipoMovimiento.entrada
            : TipoMovimiento.salida,
        cantidad: delta.abs(),
        saldoAnterior: stockAnterior,
        saldoNuevo: stockSeguro,
        costoUnitario: 0,
        totalMovimiento: 0,
        fechaMovimiento: DateTime.now(),
        documentoReferencia: documentoReferencia,
        observacion: motivo,
        usuarioId: usuarioId,
      ),
    );
  }

  Future<void> _encolarYEmpujarProducto(int productoId) async {
    try {
      await ProductoSync(_db).encolarProducto(
        productoId,
        accion: 'upsert',
        origen: 'ajuste_inventario',
      );
    } catch (e, st) {
      debugPrint('AjusteInventario: no se encoló producto #$productoId: $e');
      debugPrint('$st');
    }

    if (!SupabaseConfig.isConfigured) return;
    try {
      final jwt = await SesionNube.tokenVigente();
      if (jwt == null || jwt.isEmpty || !await SupabaseConfig.hayRed()) return;
      await ProductoSync(_db).pushPendientes();
    } catch (_) {
      // El ajuste local quedó aplicado; el scheduler drenará la cola luego.
    }
  }

  @override
  Future<void> registrarEnKardex(dynamic movimiento) async {
    if (movimiento is! Kardex) return;
    await KardexRepositoryImpl(
      DriftKardexDatasource(_db),
    ).registrarMovimiento(movimiento);
  }
}
