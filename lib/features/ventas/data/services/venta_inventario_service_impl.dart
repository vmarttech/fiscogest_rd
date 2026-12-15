import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/productos_dao.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_dao.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/kardex.dart';
import 'package:fiscogest_rd/features/inventario/domain/enums/tipo_movimiento.dart';
import 'package:fiscogest_rd/features/inventario/domain/interfaces/ikardex_repository.dart';
import 'package:fiscogest_rd/features/inventario/domain/services/i_inventario_service.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/detalle_venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/resultado_venta_inventario.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/repositories/i_ventas_repository.dart';
import 'package:fiscogest_rd/features/ventas/domain/services/i_venta_inventario_service.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';

class VentaInventarioServiceImpl implements IVentaInventarioService {
  VentaInventarioServiceImpl({
    required this.ventasRepository,
    required this.kardexRepository,
    required this.inventarioService,
    required this.productosDao,
    required this.stockAlmacenDao,
  });

  final IVentasRepository ventasRepository;
  final IKardexRepository kardexRepository;
  final IInventarioService inventarioService;
  final ProductosDao productosDao;
  final StockAlmacenDao stockAlmacenDao;

  /// El último saldo de Kárdex gobierna las salidas del almacén principal.
  /// La ficha de producto y `stock_almacen` se usan como respaldo cuando aún
  /// no existe historial para ese artículo.
  /// Almacén de la venta: venta.almacenId; si es nulo (borradores viejos),
  /// se cae al almacén principal.
  Future<int> _almacenIdDeVenta(Venta venta) async {
    final id = venta.almacenId;
    if (id != null) return id;
    final principal = await stockAlmacenDao.idPrincipal();
    if (principal != null) return principal;
    throw StateError(
      'No hay almacén principal definido para registrar ventas.',
    );
  }

  /// Existencia en una sucursal específica (stock_almacen).
  Future<double> _stockEnAlmacen(int productoId, int almacenId) async {
    final cantidad = await stockAlmacenDao.cantidad(productoId, almacenId);
    final principal = await stockAlmacenDao.idPrincipal();
    if (principal != null && almacenId == principal) {
      final historial = await kardexRepository.obtenerHistorialPorProducto(
        productoId,
      );
      if (historial.isNotEmpty) return historial.first.saldoNuevo;
    }
    // FALLBACK_PRINCIPAL: fila ausente (seed pendiente o producto nuevo) en el
    // principal: no bloquear la venta; se cae al stock global (espejo).
    if (principal != null && almacenId == principal && cantidad <= 0) {
      final producto = await productosDao.obtenerPorId(productoId);
      final global = producto?.stock;
      if (global != null && global > 0) return global;
    }
    return cantidad;
  }

  Future<void> _descontarEnAlmacen(
    int productoId,
    int almacenId,
    double cantidad,
  ) async {
    final actual = await _stockEnAlmacen(productoId, almacenId);
    final principal = await stockAlmacenDao.idPrincipal();
    final nuevoStock = actual - cantidad;
    await stockAlmacenDao.setCantidad(productoId, almacenId, nuevoStock);
    if (principal != null && almacenId == principal) {
      await _alinearStockGlobal(productoId, nuevoStock);
    }
  }

  Future<void> _sumarEnAlmacen(
    int productoId,
    int almacenId,
    double cantidad,
  ) async {
    final actual = await _stockEnAlmacen(productoId, almacenId);
    await stockAlmacenDao.setCantidad(productoId, almacenId, actual + cantidad);
    final principal = await stockAlmacenDao.idPrincipal();
    if (principal != null && almacenId == principal) {
      await _alinearStockGlobal(productoId, actual + cantidad);
    }
  }

  /// El stock global de productos refleja el principal. Alinear con el saldo
  /// exacto evita que una divergencia previa entre tablas se perpetúe tras la
  /// siguiente venta o devolución.
  Future<void> _alinearStockGlobal(
    int productoId,
    double saldoPrincipal,
  ) async {
    final producto = await productosDao.obtenerPorId(productoId);
    if (producto == null) {
      throw StateError('No se encontró el producto $productoId');
    }
    final diferencia = (producto.stock ?? 0) - saldoPrincipal;
    if (diferencia > 0.0000001) {
      await inventarioService.restarStock(productoId, diferencia);
    } else if (diferencia < -0.0000001) {
      await inventarioService.sumarStock(productoId, -diferencia);
    }
  }

  Map<int, double> _agruparCantidades(List<DetalleVenta> detalles) {
    final cantidades = <int, double>{};
    for (final detalle in detalles) {
      cantidades.update(
        detalle.productoId,
        (actual) => actual + detalle.cantidad,
        ifAbsent: () => detalle.cantidad,
      );
    }
    return cantidades;
  }

  Future<void> _empujarStockActualizado(
    Iterable<int> productoIds,
  ) async {
    final sync = ProductoSync(productosDao.attachedDatabase);

    for (final productoId in productoIds) {
      try {
        await sync.encolarProducto(productoId, accion: 'upsert', origen: 'venta');
      } catch (e) {
        debugPrint('VentaInventario: no encoló producto #$productoId: $e');
      }
    }

    if (!SupabaseConfig.isConfigured) return;
    try {
      final jwt = await SesionNube.tokenVigente();
      if (jwt == null || jwt.isEmpty || !await SupabaseConfig.hayRed()) return;
      await sync.pushPendientes();
    } catch (e) {
      // La venta ya quedó aplicada localmente. El scheduler reintentará el push.
      debugPrint('VentaInventario: no se pudo sincronizar stock: $e');
    }
  }

  // ignore: unused_element
  Future<double> _stockActual(int productoId) async {
    final producto = await productosDao.obtenerPorId(productoId);
    if (producto == null) {
      throw StateError('No se encontró el producto $productoId');
    }
    final stock = producto.stock;
    if (stock != null) return stock;
    return kardexRepository.obtenerSaldoActual(productoId);
  }

  Future<void> _validarExistencias(
    List<DetalleVenta> detalles,
    int almacenId,
    Map<int, double> cantidades,
  ) async {
    final disponibles = <int, double>{};
    for (final entry in cantidades.entries) {
      final id = entry.key;
      disponibles[id] ??= await _stockEnAlmacen(id, almacenId);
      if (entry.value > disponibles[id]!) {
        final detalle = detalles.firstWhere((d) => d.productoId == id);
        throw StateError(
          'Stock insuficiente en esta sucursal (almacén $almacenId): '
          '${detalle.nombreProducto ?? 'producto'}, '
          'disponible=${disponibles[id]}, vendiendo=${entry.value}',
        );
      }
    }
  }

  @override
  Future<ResultadoVentaInventario> registrarVentaConInventario(
    Venta venta,
  ) async {
    final almacenId = await _almacenIdDeVenta(venta);
    final cantidades = _agruparCantidades(venta.detalles);

    // Validar contra la existencia de la sucursal activa (stock_almacen).
    await _validarExistencias(venta.detalles, almacenId, cantidades);
    final ventaRegistrada = await ventasRepository.registrarVenta(venta);

    if (ventaRegistrada.id == null) {
      throw Exception('No se pudo guardar la venta');
    }

    var costoTotalCents = 0;
    await productosDao.attachedDatabase.transaction(() async {
      for (final entry in cantidades.entries) {
        final detalle = venta.detalles.firstWhere(
          (d) => d.productoId == entry.key,
        );
        final cantidad = entry.value;
        final saldoAnterior = await _stockEnAlmacen(entry.key, almacenId);
        if (saldoAnterior < cantidad) {
          throw StateError(
            'Stock insuficiente en esta sucursal: '
            '${detalle.nombreProducto ?? "producto"}, '
            'disponible=$saldoAnterior, vendiendo=$cantidad',
          );
        }
        final producto = await productosDao.obtenerPorId(entry.key);
        final promedio = producto?.costoPromedio ?? 0.0;
        final costoUnitario = promedio > 0
            ? promedio
            : (producto?.precioCompra ?? 0.0);
        costoTotalCents += (costoUnitario * cantidad * 100).round();
        final movimientoKardex = Kardex(
          productoId: entry.key,
          tipoMovimiento: TipoMovimiento.salida,
          cantidad: cantidad,
          saldoAnterior: saldoAnterior,
          saldoNuevo: saldoAnterior - cantidad,
          costoUnitario: costoUnitario,
          totalMovimiento: costoUnitario * cantidad,
          fechaMovimiento: venta.fecha,
          documentoReferencia: 'Venta #${ventaRegistrada.numero}',
          observacion:
              'Venta de ${detalle.nombreProducto ?? "Producto"} — almacén $almacenId',
          usuarioId: venta.usuarioId,
        );
        await _descontarEnAlmacen(entry.key, almacenId, cantidad);
        await kardexRepository.registrarMovimiento(movimientoKardex);
      }
    });

    if (ventaRegistrada.id != null) {
      try {
        await ventasRepository.actualizarEnCascada(ventaRegistrada.id!);
      } catch (e) {
        debugPrint('[Venta] actualizarEnCascada sin implementar: $e');
      }
    }
    await _empujarStockActualizado(cantidades.keys);

    return ResultadoVentaInventario(
      venta: ventaRegistrada,
      costoCents: costoTotalCents,
    );
  }

  @override
  Future<void> aplicarSalidaInventario(Venta venta) async {
    final almacenId = await _almacenIdDeVenta(venta);
    if (venta.id == null) {
      throw Exception('La venta no tiene id');
    }
    if (venta.detalles.isEmpty) {
      throw Exception(
        'La venta no tiene líneas de detalle. No se puede descontar inventario.',
      );
    }
    final cantidades = _agruparCantidades(venta.detalles);
    final refDoc =
        (venta.numeroFactura != null && venta.numeroFactura!.isNotEmpty)
        ? 'Factura ${venta.numeroFactura}'
        : 'Venta #${venta.numeroCotizacion}';
    var cambioAplicado = false;
    final productosAfectados = <int>{};
    await productosDao.attachedDatabase.transaction(() async {
      for (final entry in cantidades.entries) {
        final historial = await kardexRepository.obtenerHistorialPorProducto(
          entry.key,
        );
        final yaRegistrada = historial.any(
          (m) =>
              m.tipoMovimiento == TipoMovimiento.salida &&
              m.documentoReferencia == refDoc,
        );
        if (yaRegistrada) continue;

        final detalle = venta.detalles.firstWhere(
          (d) => d.productoId == entry.key,
        );
        final producto = await productosDao.obtenerPorId(entry.key);
        final nombre =
            (detalle.nombreProducto != null &&
                detalle.nombreProducto!.trim().isNotEmpty)
            ? detalle.nombreProducto!.trim()
            : (producto?.nombre ?? 'Producto ${entry.key}');
        final saldoAnterior = await _stockEnAlmacen(entry.key, almacenId);
        final cantidad = entry.value;
        if (saldoAnterior < cantidad) {
          throw StateError(
            'Stock insuficiente: $nombre, disponible=$saldoAnterior, vendiendo=$cantidad',
          );
        }
        final promedio = producto?.costoPromedio ?? 0.0;
        final costoUnitario = promedio > 0
            ? promedio
            : (producto?.precioCompra ?? 0.0);
        final movimientoKardex = Kardex(
          productoId: entry.key,
          tipoMovimiento: TipoMovimiento.salida,
          cantidad: cantidad,
          saldoAnterior: saldoAnterior,
          saldoNuevo: saldoAnterior - cantidad,
          costoUnitario: costoUnitario,
          totalMovimiento: costoUnitario * cantidad,
          fechaMovimiento: venta.fecha,
          documentoReferencia: refDoc,
          observacion: 'Salida por cobro Caja — $nombre',
          usuarioId: venta.usuarioId,
        );
        await _descontarEnAlmacen(entry.key, almacenId, cantidad);
        await kardexRepository.registrarMovimiento(movimientoKardex);
        productosAfectados.add(entry.key);
        cambioAplicado = true;
      }
    });
    if (cambioAplicado) {
      await _empujarStockActualizado(productosAfectados);
    }
  }

  @override
  Future<void> aplicarEntradaInventarioPorNc(
    Venta venta, {
    required String ncfNc,
  }) async {
    final almacenId = await _almacenIdDeVenta(venta);
    if (venta.id == null) {
      throw Exception('La venta no tiene id');
    }
    if (venta.detalles.isEmpty) {
      throw Exception(
        'La venta no tiene líneas de detalle. No se puede devolver inventario.',
      );
    }
    final ncfFact = (venta.numeroFactura ?? venta.numeroCotizacion).trim();
    final refDoc = 'NC $ncfNc / Factura $ncfFact';
    final productosAfectados = <int>{};
    for (final detalle in venta.detalles) {
      final producto = await productosDao.obtenerPorId(detalle.productoId);
      final nombre =
          (detalle.nombreProducto != null &&
              detalle.nombreProducto!.trim().isNotEmpty)
          ? detalle.nombreProducto!.trim()
          : (producto?.nombre ?? 'Producto ${detalle.productoId}');
      final saldoAnterior = await _stockEnAlmacen(
        detalle.productoId,
        almacenId,
      );
      final cant = detalle.cantidad.toDouble();
      final promedio = producto?.costoPromedio ?? 0.0;
      final costoUnitario = promedio > 0
          ? promedio
          : (producto?.precioCompra ?? 0.0);
      final saldoNuevo = saldoAnterior + cant;
      final movimientoKardex = Kardex(
        productoId: detalle.productoId,
        tipoMovimiento: TipoMovimiento.entrada,
        cantidad: cant,
        saldoAnterior: saldoAnterior,
        saldoNuevo: saldoNuevo,
        costoUnitario: costoUnitario,
        totalMovimiento: costoUnitario * cant,
        fechaMovimiento: DateTime.now(),
        documentoReferencia: refDoc,
        observacion: 'Entrada por nota de crédito — $nombre',
        usuarioId: venta.usuarioId,
      );
      await _sumarEnAlmacen(detalle.productoId, almacenId, cant);
      await kardexRepository.registrarMovimiento(movimientoKardex);
      productosAfectados.add(detalle.productoId);
    }
    if (productosAfectados.isNotEmpty) {
      await _empujarStockActualizado(productosAfectados);
    }
  }
}
