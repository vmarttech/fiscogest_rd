import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/features/comercial/data/enums/comercial_enums.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/compra.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/detalle_compra.dart';
import 'package:fiscogest_rd/features/comercial/domain/repositories/i_compra_repository.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/compra_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_dao.dart';
import 'package:fiscogest_rd/features/inventario/data/datasources/drift_kardex_datasource.dart';

int _extraerId(dynamic valor) {
  if (valor == null) return 0;
  final texto = valor.toString().replaceAll(RegExp(r'[^0-9]'), '');
  return int.tryParse(texto) ?? 0;
}

double _seguro(dynamic v) {
  if (v == null) return 0.0;
  if (v is double) return v;
  if (v is int) return v.toDouble();
  return (num.tryParse(v.toString()) ?? 0).toDouble();
}

String _str(dynamic v, [String def = '']) {
  if (v == null) return def;
  return v.toString();
}

String _firmaCompraSincronizada(Compra compra) {
  final rapida = compra.esCompraRapida;
  return [
    compra.proveedorId,
    compra.fechaEmision.millisecondsSinceEpoch,
    rapida ? '' : compra.creadoEn.millisecondsSinceEpoch,
    rapida ? '' : compra.numeroComprobante.trim(),
    compra.ncf.trim(),
    compra.totalCompra.toStringAsFixed(2),
    compra.observaciones?.trim() ?? '',
  ].join('|');
}

EstadoCompra _estadoSeguro(dynamic v) {
  if (v == null) return EstadoCompra.borrador;
  if (v is EstadoCompra) return v;
  final nombre = v.toString().toLowerCase().trim();
  for (final e in EstadoCompra.values) {
    if (e.name.toLowerCase() == nombre) return e;
  }
  return EstadoCompra.borrador;
}

ComprasTableCompanion _compraToCompanion(Compra compra) {
  final ahora = DateTime.now();
  final compraRapida = compra.esCompraRapida;
  return ComprasTableCompanion(
    id: Value(compra.id),
    proveedorId: Value(compra.proveedorId),
    nombreProveedor: Value(compra.nombreProveedor),
    almacenId: Value(compra.almacenId),
    fechaEmision: Value(compra.fechaEmision),
    fechaVencimiento: Value(compra.fechaVencimiento ?? ahora),
    fechaRecepcion: Value(compra.fechaRecepcion),
    fechaPago: Value(compra.fechaPago),
    fechaConfirmacion: Value(compra.fechaConfirmacion ?? ahora),
    numeroComprobante: Value(compra.numeroComprobante),
    tipoComprobante: Value(compra.tipoComprobante),
    condicionPago: Value(compraRapida ? 'contado' : compra.condicionPago),
    ncf: Value(compra.ncf),
    formaPago: Value(compraRapida ? 'contado' : compra.formaPago),
    diasCredito: Value(compraRapida ? 0 : compra.diasCredito),
    subtotalSinImpuestos: Value(compra.subtotalSinImpuestos),
    montoDescuentoGlobal: Value(compra.montoDescuentoGlobal),
    tasaImpuesto: Value(compra.tasaImpuesto),
    montoImpuesto: Value(compra.montoImpuesto),
    totalCompra: Value(compra.totalCompra),
    observaciones: Value(compra.observaciones),
    estado: Value(compra.estado),
    creadoEn: Value(compra.creadoEn),
    actualizadoEn: Value(compra.actualizadoEn),
  );
}

Compra _filaToCompra(ComprasTableData fila) {
  final compraRapida = esRegistroCompraRapida(
    observaciones: fila.observaciones,
    nombreProveedor: fila.nombreProveedor,
  );
  return Compra(
    id: fila.id,
    proveedorId: fila.proveedorId,
    nombreProveedor: _str(fila.nombreProveedor, 'Sin nombre'),
    almacenId: fila.almacenId,
    fechaEmision: fila.fechaEmision,
    fechaVencimiento: fila.fechaVencimiento,
    fechaRecepcion: fila.fechaRecepcion,
    fechaPago: fila.fechaPago,
    fechaConfirmacion: fila.fechaConfirmacion,
    numeroComprobante: _str(fila.numeroComprobante),
    tipoComprobante: _str(fila.tipoComprobante, '01'),
    condicionPago: compraRapida
        ? 'contado'
        : _str(fila.condicionPago, 'contado'),
    ncf: _str(fila.ncf),
    formaPago: compraRapida ? 'contado' : _str(fila.formaPago, 'contado'),
    diasCredito: compraRapida ? 0 : fila.diasCredito,
    subtotalSinImpuestos: fila.subtotalSinImpuestos,
    montoDescuentoGlobal: fila.montoDescuentoGlobal,
    tasaImpuesto: fila.tasaImpuesto,
    montoImpuesto: fila.montoImpuesto,
    totalCompra: fila.totalCompra,
    estado: _estadoSeguro(fila.estado),
    observaciones: fila.observaciones,
    creadoEn: fila.creadoEn,
    actualizadoEn: fila.actualizadoEn,
  );
}

DetalleCompraTableCompanion _detalleToCompanion(DetalleCompra detalle) {
  return DetalleCompraTableCompanion(
    id: Value(detalle.id.toString()),
    compraId: Value(detalle.compraId),
    productoId: Value(detalle.productoId),
    nombreProducto: Value(detalle.nombreProducto),
    cantidad: Value(detalle.cantidad),
    costoUnitario: Value(detalle.costoUnitario),
    fleteUnitario: Value(detalle.fleteUnitario),
    seguroUnitario: Value(detalle.seguroUnitario),
    arancelesUnitario: Value(detalle.arancelesUnitario),
    gastosUnitario: Value(detalle.gastosUnitario),
    costoAdquisicion: Value(detalle.costoAdquisicion),
    descuentoPorcentaje: Value(detalle.descuentoPorcentaje),
    montoDescuentoLinea: Value(detalle.montoDescuentoLinea),
    subtotalLinea: Value(detalle.subtotalLinea),
    baseImponibleLinea: Value(detalle.baseImponibleLinea),
    itbisLinea: Value(detalle.itbisLinea),
    totalLinea: Value(detalle.totalLinea),
  );
}

DetalleCompra _filaToDetalle(DetalleCompraTableData fila) {
  final datos = fila.toJson();
  return DetalleCompra(
    id: _extraerId(datos['id']),
    compraId: _extraerId(datos['compraId']),
    productoId: _extraerId(datos['productoId']),
    nombreProducto: (datos['nombreProducto'] as String?) ?? '',
    cantidad: _seguro(datos['cantidad']),
    costoUnitario: _seguro(datos['costoUnitario']),
    fleteUnitario: _seguro(datos['fleteUnitario']),
    seguroUnitario: _seguro(datos['seguroUnitario']),
    arancelesUnitario: _seguro(datos['arancelesUnitario']),
    gastosUnitario: _seguro(datos['gastosUnitario']),
    costoAdquisicion: _seguro(datos['costoAdquisicion']),
    descuentoPorcentaje: _seguro(datos['descuentoPorcentaje']),
    montoDescuentoLinea: _seguro(datos['montoDescuentoLinea']),
    subtotalLinea: _seguro(datos['subtotalLinea']),
    baseImponibleLinea: _seguro(datos['baseImponibleLinea']),
    itbisLinea: _seguro(datos['itbisLinea']),
    totalLinea: _seguro(datos['totalLinea']),
  );
}

class CompraRepositoryImpl implements ICompraRepository {
  CompraRepositoryImpl(this.db);
  final AppDatabase db;

  @override
  Future<Compra?> obtenerCompraPorId(int compraId) async {
    final fila = await (db.select(
      db.comprasTable,
    )..where((t) => t.id.equals(compraId))).getSingleOrNull();
    if (fila == null) return null;
    try {
      return _filaToCompra(fila);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Compra>> listarCompras() async {
    final filas = await (db.select(
      db.comprasTable,
    )..orderBy([(t) => OrderingTerm.desc(t.fechaEmision)])).get();
    final porFirma = <String, Compra>{};
    for (final f in filas) {
      try {
        final compra = _filaToCompra(f);
        final firma = _firmaCompraSincronizada(compra);
        final anterior = porFirma[firma];
        final actualizado = compra.actualizadoEn;
        final anteriorActualizado = anterior?.actualizadoEn;
        if (anterior == null ||
            (actualizado != null &&
                (anteriorActualizado == null ||
                    actualizado.isAfter(anteriorActualizado)))) {
          porFirma[firma] = compra;
        }
      } catch (e, st) {
        debugPrint('Compra id=${f.id} omitida por error de mapeo: $e\n$st');
      }
    }
    final resultado = porFirma.values.toList()
      ..sort((a, b) => b.fechaEmision.compareTo(a.fechaEmision));
    return resultado;
  }

  @override
  Future<List<DetalleCompra>> listarDetallesDeCompra(int compraId) async {
    final filas = await (db.select(
      db.detalleCompraTable,
    )..where((t) => t.compraId.equals(compraId))).get();
    return filas.map((DetalleCompraTableData f) => _filaToDetalle(f)).toList();
  }

  /// Encola movimiento de compra. Nunca bloquea la operación local.
  Future<void> _encolarCompra(int compraId, String accion) async {
    try {
      final negocioId = await NegocioLocal.getId();
      if (negocioId == null || negocioId.trim().isEmpty) return;
      final compra = await obtenerCompraPorId(compraId);
      await ColaMovimientosSync(db).encolar(
        negocioId: negocioId.trim(),
        entidad: 'compra',
        entidadId: compraId,
        accion: accion,
        payload: {
          'numeroComprobante': compra?.numeroComprobante,
          'estado': compra?.estado.name,
          'totalCompra': compra?.totalCompra,
          'proveedorId': compra?.proveedorId,
        },
      );
    } catch (e, st) {
      debugPrint('Cola movimientos compra #$compraId: $e');
      debugPrint('$st');
    }
  }

  /// Sube solo pendientes de cola (+ productos si aplica). No rompe el flujo local.
  Future<void> _pushCompraAhora({bool incluirProductos = true}) async {
    if (!SupabaseConfig.isConfigured) return;
    try {
      if (!await SupabaseConfig.hayRed()) {
        debugPrint('CompraSync: sin red — queda para el scheduler');
        return;
      }
      await CompraSync(db).pushPendientes();
      if (incluirProductos) {
        await ProductoSync(db).pushPendientes();
      }
    } catch (e, st) {
      debugPrint('CompraSync inmediato: $e');
      debugPrint('$st');
    }
  }

  @override
  Future<Compra> registrarCompra({
    required Compra compra,
    required List<DetalleCompra> detalles,
  }) async {
    int idCabecera = compra.id;
    await db.transaction(() async {
      if (compra.esCompraRapida) {
        final existente = await (db.select(
          db.comprasTable,
        )..where((t) => t.id.equals(compra.id))).getSingleOrNull();
        if (existente != null) {
          final anterior = _filaToCompra(existente);
          final mismaOperacion =
              anterior.esCompraRapida &&
              anterior.creadoEn == compra.creadoEn &&
              anterior.proveedorId == compra.proveedorId &&
              (anterior.totalCompra - compra.totalCompra).abs() < 0.005;
          if (!mismaOperacion) {
            throw StateError(
              'La clave de esta compra ya pertenece a otra operación',
            );
          }
          idCabecera = anterior.id;
          return;
        }
      }
      idCabecera = await db
          .into(db.comprasTable)
          .insert(_compraToCompanion(compra));
      await db.batch((batch) {
        for (final detalle in detalles) {
          batch.insert(
            db.detalleCompraTable,
            _detalleToCompanion(detalle.copyWith(compraId: idCabecera)),
          );
        }
      });
    });
    final registrada = compra.copyWith(id: idCabecera);
    await _encolarCompra(idCabecera, 'upsert');
    await _pushCompraAhora(incluirProductos: false);
    return registrada;
  }

  @override
  Future<Compra> confirmarCompra(int compraId) async {
    final compraConfirmada = await db.transaction(() async {
      final compra = await obtenerCompraPorId(compraId);
      if (compra == null) throw StateError('Compra no encontrada: $compraId');
      if (compra.estado == EstadoCompra.confirmada) return compra;
      if (compra.estado != EstadoCompra.borrador &&
          compra.estado != EstadoCompra.registrada) {
        throw StateError(
          'Solo se puede confirmar compras en estado Borrador o Registrada',
        );
      }
      final confirmada = compra.copyWith(
        estado: EstadoCompra.confirmada,
        fechaConfirmacion: DateTime.now(),
        actualizadoEn: DateTime.now(),
      );
      await (db.update(db.comprasTable)..where((t) => t.id.equals(compraId)))
          .write(_compraToCompanion(confirmada));

      // Compra rápida del modelo simplificado: impactar también el stock del
      // almacén principal dentro de la misma confirmación local.
      if (compra.esCompraRapida && compra.almacenId != null) {
        final stockDao = StockAlmacenDao(db);
        final detalles = await listarDetallesDeCompra(compraId);
        for (final linea in detalles) {
          await stockDao.sumarCantidad(
            linea.productoId,
            compra.almacenId!,
            linea.cantidad,
          );
        }
      }
      return confirmada;
    });
    await _encolarCompra(compraId, 'upsert');
    await _pushCompraAhora(incluirProductos: true);
    return compraConfirmada;
  }

  @override
  Future<Compra> marcarComoRecibida(int compraId) async {
    final productosAfectados = <int>{};
    final resultado = await db.transaction(() async {
      final compra = await obtenerCompraPorId(compraId);
      if (compra == null) throw StateError('Compra no encontrada: $compraId');
      if (compra.estado != EstadoCompra.confirmada) {
        throw StateError(
          'Solo se puede marcar como Recibida una compra en estado Confirmada',
        );
      }

      // --- INICIO: Actualizar inventario al recibir compra ---
      final almacenDestinoId = compra.almacenId;
      if (almacenDestinoId == null) {
        throw StateError('La compra no tiene un almacén de destino asignado');
      }

      // Obtener el almacén principal para saber si debemos actualizar el stock global
      final almacenPrincipalId = await StockAlmacenDao(db).idPrincipal();
      final esAlmacenPrincipal = (almacenDestinoId == almacenPrincipalId);

      // Obtener líneas de detalle de la compra
      final detalles = await listarDetallesDeCompra(compraId);

      final stockDao = StockAlmacenDao(db);
      final kardexDao = DriftKardexDatasource(db);

      for (final linea in detalles) {
        // 1. Sumar cantidad al stock del almacén destino
        final stockAnterior = await stockDao.cantidad(
          linea.productoId,
          almacenDestinoId,
        );
        final nuevaCantidad = stockAnterior + linea.cantidad;
        await stockDao.setCantidad(
          linea.productoId,
          almacenDestinoId,
          nuevaCantidad,
        );

        // 2. Si es el almacén principal, actualizar también el stock global en productos_table
        if (esAlmacenPrincipal) {
          final productoActual = await (db.select(
            db.productosTable,
          )..where((t) => t.id.equals(linea.productoId))).getSingleOrNull();
          if (productoActual != null) {
            final stockGlobalAnterior = productoActual.stock ?? 0.0;
            final nuevoStockGlobal = stockGlobalAnterior + linea.cantidad;
            await (db.update(db.productosTable)
                  ..where((t) => t.id.equals(linea.productoId)))
                .write(ProductosTableCompanion(stock: Value(nuevoStockGlobal)));
            productosAfectados.add(linea.productoId);
          }
        }

        // 3. Registrar movimiento en kardex con el almacén
        await kardexDao.insertar(
          KardexTableCompanion(
            productoId: Value(linea.productoId),
            fechaMovimiento: Value(DateTime.now().millisecondsSinceEpoch),
            tipoMovimiento: const Value('ENTRADA_COMPRA'),
            cantidad: Value(linea.cantidad),
            costoUnitario: Value(linea.costoUnitario),
            saldoAnterior: Value(stockAnterior),
            saldoNuevo: Value(nuevaCantidad),
            referenciaId: Value(compraId),
            documentoReferencia: Value('Compra #$compraId'),
            observacion: Value(
              'Entrada por compra desde ${compra.nombreProveedor} '
              '(almacén $almacenDestinoId)',
            ),
          ),
        );
      }
      // --- FIN: Actualizar inventario ---

      final compraRecibida = compra.copyWith(
        estado: EstadoCompra.recibida,
        fechaRecepcion: DateTime.now(),
        actualizadoEn: DateTime.now(),
      );
      await (db.update(db.comprasTable)..where((t) => t.id.equals(compraId)))
          .write(_compraToCompanion(compraRecibida));
      return compraRecibida;
    });
    for (final productoId in productosAfectados) {
      await ProductoSync(db).encolarProducto(
        productoId,
        accion: 'upsert',
        origen: 'compra_recibida',
      );
    }
    await _encolarCompra(compraId, 'upsert');
    await _pushCompraAhora(incluirProductos: true);
    return resultado;
  }

  @override
  Future<Compra> marcarComoPagada(int compraId) async {
    final resultado = await db.transaction(() async {
      final compra = await obtenerCompraPorId(compraId);
      if (compra == null) throw StateError('Compra no encontrada: $compraId');
      if (compra.estado != EstadoCompra.recibida &&
          compra.estado != EstadoCompra.confirmada) {
        throw StateError(
          'Solo se puede marcar como Pagada una compra en estado Confirmada o Recibida',
        );
      }
      final compraPagada = compra.copyWith(
        estado: EstadoCompra.pagada,
        fechaPago: DateTime.now(),
        actualizadoEn: DateTime.now(),
      );
      await (db.update(db.comprasTable)..where((t) => t.id.equals(compraId)))
          .write(_compraToCompanion(compraPagada));
      return compraPagada;
    });
    await _encolarCompra(compraId, 'upsert');
    await _pushCompraAhora(incluirProductos: false);
    return resultado;
  }

  @override
  Future<Compra> anularCompra(int compraId) async {
    final resultado = await db.transaction(() async {
      final compra = await obtenerCompraPorId(compraId);
      if (compra == null) throw StateError('Compra no encontrada: $compraId');
      if (compra.estado == EstadoCompra.anulada) {
        throw StateError('La compra ya se encuentra anulada');
      }
      if (compra.estado == EstadoCompra.borrador) {
        throw StateError('No se anulan borradores — elimine directamente');
      }
      final compraAnulada = compra.copyWith(
        estado: EstadoCompra.anulada,
        actualizadoEn: DateTime.now(),
      );
      await (db.update(db.comprasTable)..where((t) => t.id.equals(compraId)))
          .write(_compraToCompanion(compraAnulada));
      return compraAnulada;
    });
    await _encolarCompra(compraId, 'upsert');
    await _pushCompraAhora(incluirProductos: false);
    return resultado;
  }
}
