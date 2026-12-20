import 'package:fiscogest_rd/features/licencias/domain/licencia_limites_guard.dart';
import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/cuentas_cobrar_dao.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/ventas_dao.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/productos_dao.dart';
import 'package:fiscogest_rd/features/comercial/data/dao/ofertas_dao.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/detalle_venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/apartado.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/devolucion.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/pago.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/descuento.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/oferta.dart';
import 'package:fiscogest_rd/features/ventas/domain/repositories/i_ventas_repository.dart';
import 'package:fiscogest_rd/features/ventas/domain/enums/estado_documento.dart';
import 'package:fiscogest_rd/features/impuestos/domain/services/resolver_tasa_itbis.dart';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/venta_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/producto_sync.dart';

class VentasRepositoryImpl implements IVentasRepository {
  VentasRepositoryImpl(
    this._ventasDao, [
    CuentasCobrarDao? _,
    ProductosDao? productosDao,
    OfertasDao? ofertasDao,
  ]) : _productosDao = productosDao,
       _ofertasDao = ofertasDao;

  final VentasDao _ventasDao;
  final ProductosDao? _productosDao;
  final OfertasDao? _ofertasDao;
  OfertasDao get _ofertasDaoSeguro => _ofertasDao ?? OfertasDao(_ventasDao.db);

  /// Sube ventas (+ productos por stock) a Supabase al instante si hay red.
  /// Nunca rompe el flujo local: errores solo se loguean.
  Future<void> _pushVentaAhora() async {
    if (!SupabaseConfig.isConfigured) return;
    try {
      if (!await SupabaseConfig.hayRed()) {
        debugPrint('VentaSync: sin red — queda para el scheduler');
        return;
      }
      await VentaSync(_ventasDao.db).pushPendientes();
      // Stock ya cambió en local → alinear inventario en la nube
      await ProductoSync(_ventasDao.db).pushPendientes();
    } catch (e, st) {
      debugPrint('VentaSync inmediato: $e');
      debugPrint('$st');
    }
  }

  ColaMovimientosSync get _colaSync => ColaMovimientosSync(_ventasDao.db);

  /// Registra un movimiento de venta en la cola global por negocio.
  /// Nunca debe bloquear la operación local si la nube no está disponible.
  Future<void> _encolarVenta(int ventaId, String accion) async {
    try {
      final negocioId = await NegocioLocal.getId();
      if (negocioId == null || negocioId.trim().isEmpty) return;

      final registro = await _ventasDao.obtenerVentaPorId(ventaId);
      await _colaSync.encolar(
        negocioId: negocioId.trim(),
        entidad: 'venta',
        entidadId: ventaId,
        accion: accion,
        payload: {
          'numeroCotizacion': registro?.numeroCotizacion,
          'numeroFactura': registro?.numeroFactura,
          'estadoDocumento': registro?.estadoDocumento,
          'montoTotal': registro?.montoTotal,
          'formaPago': registro?.formaPago,
          'clienteId': registro?.clienteId,
        },
      );
    } catch (e, st) {
      debugPrint('Cola movimientos venta #$ventaId: $e');
      debugPrint('$st');
    }
  }

  ({double sub, double itbis, double total}) _totalesDesdeLineas(
    List<DetalleVenta> lineas, {
    required double costoEnvio,
    required double montoDescuento,
  }) {
    // El subtotal de cada línea ya incluye su descuento. El encabezado puede
    // guardar la suma de esos descuentos para mostrarla en el documento.
    final descuentoEnLineas = lineas.fold<double>(
      0,
      (total, linea) => total + linea.montoDescuento,
    );
    final descuentoPendiente = (montoDescuento - descuentoEnLineas).clamp(
      0.0,
      double.infinity,
    );
    final sub = double.parse(
      lineas
          .fold<double>(0.0, (sum, d) => sum + (d.subtotalLinea ?? d.subtotal))
          .toStringAsFixed(2),
    );
    final itbis = double.parse(
      itbisDeLineas(
        subtotales: lineas.map((d) => d.subtotalLinea ?? d.subtotal),
        tasas: lineas.map((d) => d.tasaImpuesto),
        descuentoGeneral: descuentoPendiente,
      ).toStringAsFixed(2),
    );
    final total = double.parse(
      (sub + itbis + costoEnvio - descuentoPendiente).toStringAsFixed(2),
    );
    return (sub: sub, itbis: itbis, total: total < 0.0 ? 0.0 : total);
  }

  Future<List<DetalleVenta>> _mapearDetalles(
    List<VentaDetalleData> filas,
  ) async {
    final out = <DetalleVenta>[];
    for (final d in filas) {
      String? nombre;
      final dao = _productosDao;
      if (dao != null && d.productoId > 0) {
        try {
          final p = await dao.obtenerPorId(d.productoId);
          final n = p?.nombre.trim();
          if (n != null && n.isNotEmpty) nombre = n;
        } catch (_) {}
      }
      out.add(
        DetalleVenta(
          id: d.id,
          productoId: d.productoId,
          cantidad: d.cantidad <= 0 ? 0.0 : d.cantidad,
          precioUnitario: d.precioUnitario,
          subtotal: d.subtotal,
          nombreProducto: nombre,
          montoDescuento: d.descuentoLinea,
          tasaImpuesto: d.impuesto,
          subtotalLinea: d.subtotal,
        ),
      );
    }
    return out;
  }

  Future<void> _guardarDetalles(
    int ventaId,
    List<DetalleVenta> detalles,
  ) async {
    await _ventasDao.eliminarDetallesDeVenta(ventaId);
    for (final d in detalles) {
      if (d.productoId <= 0) {
        throw Exception('Detalle inválido: productoId vacío');
      }
      if (d.cantidad <= 0) {
        throw Exception('Detalle inválido: cantidad debe ser > 0');
      }
      await _ventasDao.insertarDetalle(
        ventaId: ventaId,
        productoId: d.productoId,
        cantidad: d.cantidad.toDouble(),
        precioUnitario: d.precioUnitario,
        subtotal: d.subtotal,
        descuentoLinea: d.montoDescuento,
        impuesto: d.tasaImpuesto,
      );
    }

    // El detalle cambió; el padre debe subirse como movimiento pendiente.
    await _encolarVenta(ventaId, 'upsert');
  }

  EstadoDocumento _parsearEstado(String valor) => switch (valor) {
    'borrador' => EstadoDocumento.borrador,
    'cotizado' => EstadoDocumento.cotizado,
    'enCredito' => EstadoDocumento.enCredito,
    'aprobado' => EstadoDocumento.aprobado,
    'anulado' => EstadoDocumento.anulado,
    'facturado' => EstadoDocumento.facturado,
    _ => EstadoDocumento.borrador,
  };

  Venta _mapearDesdeVentaConCliente(
    VentaConCliente registro, {
    bool esCotizacion = false,
  }) {
    final datos = registro.venta;
    return Venta(
      id: datos.id,
      numeroCotizacion: datos.numeroCotizacion,
      numeroFactura: datos.numeroFactura,
      clienteId: datos.clienteId,
      nombreCliente: registro.nombreCliente ?? '',
      fecha: datos.fecha,
      detalles: const [],
      montoSubtotal: datos.montoSubtotal,
      descuentoGlobal: datos.descuentoGlobal,
      itbis: datos.itbis,
      montoTotal: datos.montoTotal,
      formaPago: datos.formaPago,
      efectivoRecibido: datos.efectivoRecibido,
      costoEnvio: datos.costoEnvio,
      abonoInicial: datos.abonoInicial,
      numeroCuotas: datos.numeroCuotas,
      plazoDias: datos.plazoDias,
      tasaInteres: datos.tasaInteres,
      montoInteres: datos.montoInteres,
      vencimiento: datos.vencimiento,
      estadoDocumento: _parsearEstado(datos.estadoDocumento),
      usuarioId: datos.usuarioId,
      fechaRegistro: datos.fechaRegistro,
      descuentoId: datos.descuentoId,
      descuentoNombre: datos.descuentoNombre,
      montoDescuento: datos.montoDescuento,
      comprobanteEntregaImpreso: datos.comprobanteEntregaImpreso,
      fechaComprobanteEntrega: datos.fechaComprobanteEntrega,
    );
  }

  Venta _mapearDesdeVentasTableData(
    VentasTableData datos, {
    String? nombreCliente,
    bool esCotizacion = false,
    List<DetalleVenta> detalles = const [],
  }) {
    final tot = detalles.isEmpty
        ? null
        : _totalesDesdeLineas(
            detalles,
            costoEnvio: datos.costoEnvio,
            montoDescuento: datos.montoDescuento,
          );
    return Venta(
      id: datos.id,
      numeroCotizacion: datos.numeroCotizacion,
      numeroFactura: datos.numeroFactura,
      clienteId: datos.clienteId,
      nombreCliente: nombreCliente ?? datos.nombreCliente ?? '',
      clienteTelefono: datos.clienteTelefono,
      clienteWhatsapp: datos.clienteWhatsapp,
      clienteDireccion: datos.clienteDireccion,
      fecha: datos.fecha,
      detalles: detalles,
      montoSubtotal: tot?.sub ?? datos.montoSubtotal,
      descuentoGlobal: datos.descuentoGlobal,
      itbis: tot?.itbis ?? datos.itbis,
      montoTotal: tot?.total ?? datos.montoTotal,
      formaPago: datos.formaPago,
      efectivoRecibido: datos.efectivoRecibido,
      costoEnvio: datos.costoEnvio,
      abonoInicial: datos.abonoInicial,
      numeroCuotas: datos.numeroCuotas,
      plazoDias: datos.plazoDias,
      tasaInteres: datos.tasaInteres,
      montoInteres: datos.montoInteres,
      vencimiento: datos.vencimiento,
      estadoDocumento: _parsearEstado(datos.estadoDocumento),
      usuarioId: datos.usuarioId,
      fechaRegistro: datos.fechaRegistro,
      descuentoId: datos.descuentoId,
      descuentoNombre: datos.descuentoNombre,
      montoDescuento: datos.montoDescuento,
      almacenId: datos.almacenId,
    );
  }

  @override
  Future<List<Venta>> listarVentas({
    DateTime? desde,
    DateTime? hasta,
    int? clienteId,
    int? usuarioId,
  }) async {
    final resultados = await _ventasDao.listarVentas(
      desde: desde,
      hasta: hasta,
      clienteId: clienteId,
      usuarioId: usuarioId,
    );
    return resultados.map((r) => _mapearDesdeVentaConCliente(r)).toList();
  }

  @override
  Future<List<Venta>> listarCotizaciones({
    DateTime? desde,
    DateTime? hasta,
    int? clienteId,
    int? usuarioId,
  }) async {
    final resultados = await _ventasDao.listarCotizaciones(
      desde: desde,
      hasta: hasta,
      clienteId: clienteId,
      usuarioId: usuarioId,
    );
    return resultados
        .map((r) => _mapearDesdeVentaConCliente(r, esCotizacion: true))
        .toList();
  }

  @override
  Future<Venta?> obtenerVentaPorId(int ventaId) async {
    final registro = await _ventasDao.obtenerVentaPorId(ventaId);
    if (registro == null) return null;
    final dets = await _mapearDetalles(
      await _ventasDao.listarDetalles(ventaId),
    );
    return _mapearDesdeVentasTableData(registro, detalles: dets);
  }

  @override
  Future<Venta?> obtenerVentaBorradorPorId(int cotizacionId) async {
    final registro = await _ventasDao.obtenerVentaPorId(cotizacionId);
    if (registro == null) return null;
    final dets = await _mapearDetalles(
      await _ventasDao.listarDetalles(cotizacionId),
    );
    return _mapearDesdeVentasTableData(
      registro,
      esCotizacion: true,
      detalles: dets,
    );
  }

  @override
  Future<Venta?> buscarPorNumeroCotizacion(String numero) async {
    final registro = await _ventasDao.buscarPorNumeroCotizacion(numero);
    if (registro == null) return null;
    return _mapearDesdeVentasTableData(registro, esCotizacion: true);
  }

  @override
  Future<Venta?> buscarPorNumeroFactura(String ncf) async {
    final registro = await _ventasDao.buscarPorNumeroFactura(ncf);
    if (registro == null) return null;
    final dets = await _mapearDetalles(
      await _ventasDao.listarDetalles(registro.id),
    );
    return _mapearDesdeVentasTableData(registro, detalles: dets);
  }

  @override
  Future<List<Venta>> buscarPorNombreCliente(String texto) async {
    final resultados = await _ventasDao.buscarPorNombreCliente(texto);
    return resultados
        .map((r) => _mapearDesdeVentasTableData(r.venta, esCotizacion: true))
        .toList();
  }

  @override
  Future<List<Venta>> listarPendientesCobro({
    DateTime? desde,
    DateTime? hasta,
  }) async {
    final resultados = await _ventasDao.listarPendientesCobro(
      desde: desde,
      hasta: hasta,
    );
    return resultados
        .map((r) => _mapearDesdeVentasTableData(r.venta, esCotizacion: true))
        .toList();
  }

  @override
  Future<String> siguienteNumeroCotizacion({
    bool esCredito = false,
    String prefijoContado = 'C',
    String prefijoCredito = 'CR',
  }) async {
    // Prefijo 100% desde configuración global (cualquier valor).
    final p = (esCredito ? prefijoCredito : prefijoContado).trim();
    final pref = p.isEmpty ? (esCredito ? 'CR' : 'C') : p;
    final ultimo = await _ventasDao.obtenerUltimoCorrelativoCotizacion(
      prefijo: pref,
    );
    final siguiente = ultimo + 1;
    final digitos = siguiente.toString().padLeft(6, '0');
    return '$pref-$digitos';
  }

  Future<String> _numeroCotizacionLibre({
    required String preferido,
    required bool esCredito,
  }) async {
    final solicitado = preferido.trim();

    // Si el número recibido está libre, conservarlo exactamente.
    if (solicitado.isNotEmpty &&
        !await _ventasDao.existeNumeroCotizacion(solicitado)) {
      return solicitado;
    }

    // Usar el prefijo del número solicitado para respetar la configuración.
    String prefijo;
    if (solicitado.contains('-')) {
      prefijo = solicitado.substring(0, solicitado.lastIndexOf('-')).trim();
    } else {
      prefijo = esCredito ? 'CR' : 'C';
    }
    if (prefijo.isEmpty) prefijo = esCredito ? 'CR' : 'C';

    var correlativo = await _ventasDao.obtenerUltimoCorrelativoCotizacion(
      prefijo: prefijo,
    );

    // Buscar el siguiente número disponible.
    for (var intento = 0; intento < 1000; intento++) {
      correlativo++;
      final candidato = '$prefijo-${correlativo.toString().padLeft(6, '0')}';
      if (!await _ventasDao.existeNumeroCotizacion(candidato)) {
        return candidato;
      }
    }

    throw StateError('No se encontró un número de cotización disponible.');
  }

  @override
  Future<String> siguienteNumeroFactura() async {
    final ultimo = await _ventasDao.obtenerUltimoCorrelativoFactura();
    final siguiente = ultimo + 1;
    final digitos = siguiente.toString().padLeft(8, '0');
    return 'B03-$digitos';
  }

  @override
  Future<Venta> cambiarEstadoDocumento(
    int ventaId,
    EstadoDocumento nuevoEstado,
  ) async {
    final actual = await _ventasDao.obtenerVentaPorId(ventaId);
    if (actual == null) throw StateError('Venta $ventaId no encontrada');
    await _ventasDao.actualizarVenta(
      ventaId,
      VentasTableCompanion(
        estadoDocumento: Value(nuevoEstado.name),
        fechaRegistro:
            nuevoEstado == EstadoDocumento.facturado &&
                actual.estadoDocumento != EstadoDocumento.facturado.name
            ? Value(DateTime.now())
            : const Value.absent(),
      ),
    );
    final registro = await _ventasDao.obtenerVentaPorId(ventaId);
    final mapped = _mapearDesdeVentasTableData(registro!);
    await _encolarVenta(ventaId, 'upsert');
    return mapped;
  }

  @override
  Future<Venta> registrarVenta(Venta venta) async {
    final numero = await _numeroCotizacionLibre(
      preferido: venta.numeroCotizacion,
      esCredito: venta.numeroCotizacion.trim().toUpperCase().startsWith('CR'),
    );
    final id = await _ventasDao.db.transaction(() async {
      await LicenciaLimitesGuard(_ventasDao.db).assertPuedeRegistrarVenta();
      final idNueva = await _ventasDao.insertarVenta(
        VentasTableCompanion(
          numeroCotizacion: Value(numero),
          numeroFactura: Value(venta.numeroFactura),
          clienteId: Value(venta.clienteId),
          fecha: Value(venta.fecha),
          montoSubtotal: Value(venta.montoSubtotal),
          descuentoGlobal: Value(venta.descuentoGlobal),
          itbis: Value(venta.itbis),
          montoTotal: Value(venta.montoTotal),
          formaPago: Value(venta.formaPago),
          costoEnvio: Value(venta.costoEnvio),
          abonoInicial: Value(venta.abonoInicial),
          numeroCuotas: Value(venta.numeroCuotas),
          plazoDias: Value(venta.plazoDias),
          tasaInteres: Value(venta.tasaInteres),
          montoInteres: Value(venta.montoInteres),
          vencimiento: Value(venta.vencimiento),
          estadoDocumento: Value(venta.estadoDocumento.name),
          usuarioId: Value(venta.usuarioId),
          fechaRegistro: Value(venta.fechaRegistro),
          descuentoId: Value(venta.descuentoId),
          descuentoNombre: Value(venta.descuentoNombre),
          montoDescuento: Value(venta.montoDescuento),
          almacenId: Value(venta.almacenId),
        ),
      );
      await _guardarDetalles(idNueva, venta.detalles);
      return idNueva;
    });
    LicenciaUsoSignals.notificarCambio();
    final registro = await _ventasDao.obtenerVentaPorId(id);
    final dets = await _mapearDetalles(await _ventasDao.listarDetalles(id));
    final mapped = _mapearDesdeVentasTableData(registro!, detalles: dets);
    await _encolarVenta(id, 'upsert');
    await _pushVentaAhora();
    return mapped;
  }

  @override
  Future<Venta> registrarVentaBorrador(Venta cotizacion) async {
    // Si el flujo se reintenta después de guardar (por ejemplo, falló Caja o
    // la salida de inventario), reutilizar la cotización original. Nunca crear
    // otra factura por volver a pulsar Guardar sobre el mismo borrador.
    if (cotizacion.id != null) {
      final existente = await obtenerVentaPorId(cotizacion.id!);
      if (existente == null) {
        throw StateError('No se encontró el borrador ${cotizacion.id}.');
      }
      if (existente.estadoDocumento == EstadoDocumento.facturado) {
        return existente;
      }
      return actualizarVentaBorrador(cotizacion);
    }

    final numero = await _numeroCotizacionLibre(
      preferido: cotizacion.numeroCotizacion,
      esCredito: cotizacion.numeroCotizacion.trim().toUpperCase().startsWith(
        'CR',
      ),
    );
    final tot = _totalesDesdeLineas(
      cotizacion.detalles,
      costoEnvio: cotizacion.costoEnvio,
      montoDescuento: cotizacion.montoDescuento,
    );

    final id = await _ventasDao.insertarVenta(
      VentasTableCompanion(
        numeroCotizacion: Value(numero),
        numeroFactura: Value(cotizacion.numeroFactura),
        clienteId: Value(cotizacion.clienteId),
        nombreCliente: Value(cotizacion.nombreCliente),
        clienteTelefono: Value(cotizacion.clienteTelefono),
        clienteWhatsapp: Value(cotizacion.clienteWhatsapp),
        clienteDireccion: Value(cotizacion.clienteDireccion),
        fecha: Value(cotizacion.fecha),
        montoSubtotal: Value(tot.sub),
        descuentoGlobal: Value(cotizacion.descuentoGlobal),
        itbis: Value(tot.itbis),
        montoTotal: Value(tot.total),
        formaPago: Value(cotizacion.formaPago),
        costoEnvio: Value(cotizacion.costoEnvio),
        abonoInicial: Value(cotizacion.abonoInicial),
        numeroCuotas: Value(cotizacion.numeroCuotas),
        plazoDias: Value(cotizacion.plazoDias),
        tasaInteres: Value(cotizacion.tasaInteres),
        montoInteres: Value(cotizacion.montoInteres),
        vencimiento: Value(cotizacion.vencimiento),
        estadoDocumento: Value(cotizacion.estadoDocumento.name),
        usuarioId: Value(cotizacion.usuarioId),
        fechaRegistro: Value(cotizacion.fechaRegistro),
        descuentoId: Value(cotizacion.descuentoId),
        descuentoNombre: Value(cotizacion.descuentoNombre),
        almacenId: Value(cotizacion.almacenId),
        montoDescuento: Value(cotizacion.montoDescuento),
      ),
    );
    if (cotizacion.detalles.isEmpty) {
      throw Exception(
        'No se puede guardar la cotización sin productos. Agregue líneas e intente de nuevo.',
      );
    }
    await _guardarDetalles(id, cotizacion.detalles);
    final registro = await _ventasDao.obtenerVentaPorId(id);
    final dets = await _mapearDetalles(await _ventasDao.listarDetalles(id));
    if (dets.isEmpty) {
      throw Exception(
        'La cotización se guardó pero no se persistieron los productos. '
        'Revise la tabla ventas_detalle / permisos de BD.',
      );
    }
    return _mapearDesdeVentasTableData(
      registro!,
      esCotizacion: true,
      detalles: dets,
    );
  }

  @override
  Future<Venta> actualizarVentaBorrador(Venta cotizacion) async {
    final tot = cotizacion.detalles.isEmpty
        ? null
        : _totalesDesdeLineas(
            cotizacion.detalles,
            costoEnvio: cotizacion.costoEnvio,
            montoDescuento: cotizacion.montoDescuento,
          );

    await _ventasDao.actualizarVenta(
      cotizacion.id!,
      VentasTableCompanion(
        numeroCotizacion: Value(cotizacion.numeroCotizacion),
        numeroFactura: Value(cotizacion.numeroFactura),
        clienteId: Value(cotizacion.clienteId),
        nombreCliente: Value(cotizacion.nombreCliente),
        fecha: Value(cotizacion.fecha),
        montoSubtotal: Value(tot?.sub ?? cotizacion.montoSubtotal),
        descuentoGlobal: Value(cotizacion.descuentoGlobal),
        itbis: Value(tot?.itbis ?? cotizacion.itbis),
        montoTotal: Value(tot?.total ?? cotizacion.montoTotal),
        formaPago: Value(cotizacion.formaPago),
        costoEnvio: Value(cotizacion.costoEnvio),
        abonoInicial: Value(cotizacion.abonoInicial),
        numeroCuotas: Value(cotizacion.numeroCuotas),
        plazoDias: Value(cotizacion.plazoDias),
        tasaInteres: Value(cotizacion.tasaInteres),
        montoInteres: Value(cotizacion.montoInteres),
        vencimiento: Value(cotizacion.vencimiento),
        estadoDocumento: Value(cotizacion.estadoDocumento.name),
        usuarioId: Value(cotizacion.usuarioId),
        fechaRegistro: Value(cotizacion.fechaRegistro),
        descuentoId: Value(cotizacion.descuentoId),
        descuentoNombre: Value(cotizacion.descuentoNombre),
        montoDescuento: Value(cotizacion.montoDescuento),
      ),
    );
    LicenciaUsoSignals.notificarCambio();

    await _guardarDetalles(cotizacion.id!, cotizacion.detalles);

    final registro = await _ventasDao.obtenerVentaPorId(cotizacion.id!);
    final dets = await _mapearDetalles(
      await _ventasDao.listarDetalles(cotizacion.id!),
    );

    return _mapearDesdeVentasTableData(
      registro!,
      esCotizacion: true,
      detalles: dets,
    );
  }

  /// Solo Caja: asigna numeroFactura fiscal y estado FACTURADO.
  @override
  Future<Venta> confirmarVentaBorrador(
    int cotizacionId, {
    String? formaPago,
    double? efectivoRecibido,
  }) async {
    final actual = await _ventasDao.obtenerVentaPorId(cotizacionId);
    if (actual == null) {
      throw StateError('Cotización $cotizacionId no encontrada');
    }
    final ya = (actual.numeroFactura ?? '').trim();
    /* NCF lo emite Caja con emitirNcfFiscal antes/durante cobro */
    final numeroFactura = ya;
    final lineas = await _mapearDetalles(
      await _ventasDao.listarDetalles(cotizacionId),
    );
    final tot = lineas.isEmpty
        ? null
        : _totalesDesdeLineas(
            lineas,
            costoEnvio: actual.costoEnvio,
            montoDescuento: actual.montoDescuento,
          );

    if (efectivoRecibido != null &&
        (!efectivoRecibido.isFinite ||
            efectivoRecibido < (tot?.total ?? actual.montoTotal) - 0.005 ||
            formaPago?.toLowerCase() != 'efectivo')) {
      throw StateError('El efectivo recibido debe cubrir el total de la venta');
    }
    await _ventasDao.db.transaction(() async {
      await LicenciaLimitesGuard(
        _ventasDao.db,
      ).assertPuedeRegistrarVenta(excluirVentaId: cotizacionId);
      await _ventasDao.actualizarVenta(
        cotizacionId,
        VentasTableCompanion(
          estadoDocumento: Value(EstadoDocumento.facturado.name),
          fechaRegistro:
              actual.estadoDocumento == EstadoDocumento.facturado.name
              ? const Value.absent()
              : Value(DateTime.now()),
          numeroFactura: Value(numeroFactura),
          formaPago: formaPago != null
              ? Value(formaPago)
              : const Value.absent(),
          efectivoRecibido: Value(efectivoRecibido),
          montoSubtotal: tot != null ? Value(tot.sub) : const Value.absent(),
          itbis: tot != null ? Value(tot.itbis) : const Value.absent(),
          montoTotal: tot != null ? Value(tot.total) : const Value.absent(),
        ),
      );
    });
    LicenciaUsoSignals.notificarCambio();
    final registro = await _ventasDao.obtenerVentaPorId(cotizacionId);
    final mapped = _mapearDesdeVentasTableData(registro!, detalles: lineas);
    await _encolarVenta(cotizacionId, 'upsert');
    await _pushVentaAhora();
    return mapped;
  }

  /// Cotización crédito: solo abono + venc. SIN factura fiscal.
  @override
  Future<Venta> actualizarAbonoInicial(int ventaId, double montoAbono) async {
    await _ventasDao.actualizarVenta(
      ventaId,
      VentasTableCompanion(abonoInicial: Value(montoAbono)),
    );
    final registro = await _ventasDao.obtenerVentaPorId(ventaId);
    final mapped = _mapearDesdeVentasTableData(registro!);
    await _encolarVenta(ventaId, 'upsert');
    return mapped;
  }

  @override
  Future<Venta> actualizarCondicionesCredito({
    required int ventaId,
    required double abonoInicial,
    required int numeroCuotas,
    required int plazoDias,
    required double tasaInteres,
    double montoInteres = 0.0,
  }) async {
    await _ventasDao.actualizarVenta(
      ventaId,
      VentasTableCompanion(
        abonoInicial: Value(abonoInicial),
        numeroCuotas: Value(numeroCuotas < 1 ? 1 : numeroCuotas),
        plazoDias: Value(plazoDias < 1 ? 30 : plazoDias),
        tasaInteres: Value(tasaInteres),
        montoInteres: Value(montoInteres),
      ),
    );
    LicenciaUsoSignals.notificarCambio();
    final registro = await _ventasDao.obtenerVentaPorId(ventaId);
    final mapped = _mapearDesdeVentasTableData(registro!);
    await _encolarVenta(ventaId, 'upsert');
    return mapped;
  }

  /// Solo Caja (crédito): asigna numeroFactura, abono y estado FACTURADO.
  @override
  Future<Venta> registrarVentaConAbono(
    int ventaId,
    double montoAbono,
    String referencia, {
    String? formaPago,
  }) async {
    final actual = await _ventasDao.obtenerVentaPorId(ventaId);
    if (actual == null) throw StateError('Venta $ventaId no encontrada');
    final ya = (actual.numeroFactura ?? '').trim();
    /* NCF lo emite Caja con emitirNcfFiscal antes/durante cobro */
    final numeroFactura = ya;
    await _ventasDao.db.transaction(() async {
      await LicenciaLimitesGuard(
        _ventasDao.db,
      ).assertPuedeRegistrarVenta(excluirVentaId: ventaId);
      await _ventasDao.actualizarVenta(
        ventaId,
        VentasTableCompanion(
          estadoDocumento: Value(EstadoDocumento.facturado.name),
          fechaRegistro:
              actual.estadoDocumento == EstadoDocumento.facturado.name
              ? const Value.absent()
              : Value(DateTime.now()),
          numeroFactura: Value(numeroFactura),
          abonoInicial: Value(montoAbono),
          formaPago: formaPago != null
              ? Value(formaPago)
              : const Value.absent(),
        ),
      );
    });
    final registro = await _ventasDao.obtenerVentaPorId(ventaId);
    final mapped = _mapearDesdeVentasTableData(registro!);
    await _encolarVenta(ventaId, 'upsert');
    return mapped;
  }

  /// Facturación: asigna NCF (B01/B02…) ya generado y marca FACTURADO.
  /// No genera secuencia interna B03; el NCF viene de SecuenciasNcfDao.
  @override
  Future<Venta> emitirNcfFiscal(
    int ventaId,
    String ncf, {
    String? formaPago,
  }) async {
    final actual = await _ventasDao.obtenerVentaPorId(ventaId);
    if (actual == null) {
      throw StateError('Documento $ventaId no encontrado');
    }
    final ya = (actual.numeroFactura ?? '').trim();
    final yaFiscal =
        ya.startsWith('B01') || ya.startsWith('B02') || ya.startsWith('B14');
    if (yaFiscal) {
      throw StateError('Ya tiene NCF fiscal: $ya');
    }
    // Si tenía B03-… u otro correlativo interno, se reemplaza por B01/B02
    await _ventasDao.actualizarVenta(
      ventaId,
      VentasTableCompanion(
        estadoDocumento: Value(EstadoDocumento.facturado.name),
        fechaRegistro: actual.estadoDocumento == EstadoDocumento.facturado.name
            ? const Value.absent()
            : Value(DateTime.now()),
        numeroFactura: Value(ncf),
        formaPago: formaPago != null ? Value(formaPago) : const Value.absent(),
      ),
    );
    final registro = await _ventasDao.obtenerVentaPorId(ventaId);
    final mapped = _mapearDesdeVentasTableData(registro!);
    await _encolarVenta(ventaId, 'upsert');
    return mapped;
  }

  @override
  Future<Apartado> registrarApartado(Apartado apartado) async =>
      throw UnimplementedError();

  @override
  Future<Devolucion> registrarDevolucion(Devolucion devolucion) async =>
      throw UnimplementedError();

  @override
  Future<Pago> registrarPago(Pago pago) async => throw UnimplementedError();

  @override
  Future<double> consultarSaldoCliente(int clienteId) async =>
      throw UnimplementedError();

  @override
  Future<List<Descuento>> obtenerDescuentosActivos() async =>
      throw UnimplementedError();

  @override
  Future<List<Oferta>> obtenerOfertasActivas() async {
    final dao = _ofertasDaoSeguro;

    final registros = await dao.listarOfertasActivas();

    return registros
        .map(
          (r) => Oferta(
            id: r.id,
            nombre: r.nombre,
            productoId: r.productoId,
            cantidadMinima: r.cantidadMinima,
            precioOferta: r.precioOferta,
            vigenciaDesde: r.vigenciaDesde,
            vigenciaHasta: r.vigenciaHasta,
            estado: r.estado.name,
          ),
        )
        .toList();
  }

  @override
  Future<bool> aplicarDescuento(int ofertaId, double montoCompra) async =>
      throw UnimplementedError();

  @override
  Future<bool> validarOferta(int ofertaId, double montoCompra) async {
    final dao = _ofertasDaoSeguro;
    return dao.validarOferta(ofertaId, montoCompra);
  }

  @override
  Future<void> actualizarEnCascada(int ventaId) async =>
      throw UnimplementedError();

  @override
  Future<bool> marcarComprobanteEntregaImpreso(int ventaId) async {
    final reg = await _ventasDao.obtenerVentaPorId(ventaId);
    if (reg == null) return false;
    if (reg.comprobanteEntregaImpreso) return false;
    final ncf = (reg.numeroFactura ?? '').trim();
    final facturado =
        ncf.isNotEmpty || reg.estadoDocumento == EstadoDocumento.facturado.name;
    if (!facturado) return false;
    return _ventasDao.actualizarVenta(
      ventaId,
      VentasTableCompanion(
        comprobanteEntregaImpreso: const Value(true),
        fechaComprobanteEntrega: Value(DateTime.now()),
      ),
    );
  }

  /// Uso lateral (e-CF, reportes). No altera la venta.
  Future<List<DetalleVenta>> listarDetallesVenta(int ventaId) async {
    return _mapearDetalles(await _ventasDao.listarDetalles(ventaId));
  }
}
