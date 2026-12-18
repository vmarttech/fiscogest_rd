import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/core/sync/supabase/licencia_sync_policy.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';

class VentaSync {
  VentaSync(this._db);
  final AppDatabase _db;

  Future<void> pushTodos() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return;
    if (!SupabaseConfig.isConfigured) return;
    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('VentaSync: sin negocio_id');
      return;
    }

    final excluidosIds = <int>{};
    try {
      final filasExcluidas = await _db.customSelect(
        'SELECT venta_id FROM venta_exclusion_raiz',
      ).get();
      for (final fila in filasExcluidas) {
        final id = fila.data['venta_id'];
        if (id is int) excluidosIds.add(id);
      }
    } catch (_) {
      // La tabla puede no existir en instalaciones antiguas.
    }

    final ventas = await _db.select(_db.ventasTable).get();
    final activas = ventas
        .where((v) => !excluidosIds.contains(v.id))
        .toList();
    final idsActivas = activas.map((v) => v.id).toSet();
    if (activas.isEmpty) {
      debugPrint('VentaSync: no hay ventas activas para subir');
    } else {
      activas.sort((a, b) {
        final cmpEstado = a.estadoDocumento.compareTo(b.estadoDocumento);
        if (cmpEstado != 0) return cmpEstado;
        final cmpPago = a.formaPago.compareTo(b.formaPago);
        if (cmpPago != 0) return cmpPago;
        return a.fecha.compareTo(b.fecha);
      });

      const lote = 20;
      var enviadas = 0;
      for (var i = 0; i < activas.length; i += lote) {
        final fin = i + lote > activas.length ? activas.length : i + lote;
        final chunk = activas.sublist(i, fin);
        final payload = chunk
            .map(
              (v) => <String, dynamic>{
                'negocio_id': negocioId,
                'id_local': v.id,
                'cliente_id_local': v.clienteId,
                'nombre_cliente': v.nombreCliente,
                'cliente_telefono': v.clienteTelefono,
                'cliente_whatsapp': v.clienteWhatsapp,
                'cliente_direccion': v.clienteDireccion,
                'fecha': v.fecha.toUtc().toIso8601String(),
                'monto_subtotal': v.montoSubtotal,
                'descuento_global': v.descuentoGlobal,
                'itbis': v.itbis,
                'monto_total': v.montoTotal,
                'forma_pago': v.formaPago,
                'efectivo_recibido': v.efectivoRecibido,
                'costo_envio': v.costoEnvio,
                'abono_inicial': v.abonoInicial,
                'numero_cuotas': v.numeroCuotas,
                'plazo_dias': v.plazoDias,
                'tasa_interes': v.tasaInteres,
                'monto_interes': v.montoInteres,
                'vencimiento': v.vencimiento?.toUtc().toIso8601String(),
                'numero_cotizacion': v.numeroCotizacion,
                'numero_factura': v.numeroFactura,
                'estado_documento': v.estadoDocumento,
                'usuario_id_local': v.usuarioId,
                'fecha_registro': v.fechaRegistro.toUtc().toIso8601String(),
                'descuento_id': v.descuentoId,
                'descuento_nombre': v.descuentoNombre,
                'monto_descuento': v.montoDescuento,
                'comprobante_entrega_impreso': v.comprobanteEntregaImpreso,
                'fecha_comprobante_entrega': v.fechaComprobanteEntrega
                    ?.toUtc()
                    .toIso8601String(),
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              },
            )
            .toList();
        await SupabaseRestClient().upsert(
          table: 'ventas',
          rows: payload,
          onConflict: 'negocio_id,id_local',
        );
        enviadas += payload.length;
        debugPrint('VentaSync: lote ${i + 1} → ${payload.length} venta(s)');
      }
      debugPrint('VentaSync: OK total → $enviadas venta(s)');
    }

    final dets = (await _db.select(_db.ventasDetalleTable).get())
        .where((d) => idsActivas.contains(d.ventaId))
        .toList();
    if (dets.isEmpty) {
      debugPrint('VentaSync: no hay detalle local');
      return;
    }
    const loteDet = 20;
    var enviadosDet = 0;
    for (var i = 0; i < dets.length; i += loteDet) {
      final fin = i + loteDet > dets.length ? dets.length : i + loteDet;
      final chunk = dets.sublist(i, fin);
      final detPayload = chunk
          .map(
            (d) => <String, dynamic>{
              'negocio_id': negocioId,
              'id_local': d.id,
              'venta_id_local': d.ventaId,
              'producto_id_local': d.productoId,
              'cantidad': d.cantidad,
              'precio_unitario': d.precioUnitario,
              'descuento_linea': d.descuentoLinea,
              'subtotal': d.subtotal,
              'impuesto': d.impuesto,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
          )
          .toList();
      await SupabaseRestClient().upsert(
        table: 'ventas_detalle',
        rows: detPayload,
        onConflict: 'negocio_id,id_local',
      );
      enviadosDet += detPayload.length;
      debugPrint('VentaSync: lote detalle ${i + 1} → ${detPayload.length}');
    }
    debugPrint('VentaSync: OK total detalle → $enviadosDet');

    // Limpieza de mantenimiento: elimina solo IDs locales en venta_exclusion_raiz.
    // Un error de RLS/red no debe interrumpir el push de los documentos activos.
    try {
      final borradas = await limpiarExcluidasRemotas();
      if (borradas > 0) {
        debugPrint(
          'VentaSync: $borradas venta(s) excluida(s) eliminada(s) en remoto',
        );
      }
    } catch (e) {
      debugPrint('VentaSync: limpieza remota omitida por error: $e');
    }
  }

  /// Sube únicamente movimientos pendientes de la cola genérica.
  /// No recorre toda la tabla: eventos `upsert` de ventas locales y sus detalles.
  Future<int> pushPendientes() async {
    if (!await LicenciaSyncPolicy.puedeSincronizarDatosOperativos(_db)) return 0;
    if (!SupabaseConfig.isConfigured) return 0;

    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.trim().isEmpty) {
      debugPrint('VentaSync: sin negocio_id para cola');
      return 0;
    }

    final cola = ColaMovimientosSync(_db);
    final eventos = await cola.pendientes(
      negocioId: negocioId.trim(),
      entidad: 'venta',
      limite: 200,
    );
    if (eventos.isEmpty) {
      debugPrint('VentaSync: sin movimientos pendientes de venta');
      return 0;
    }

    final excluidosIds = <int>{};
    final excluidosCotiz = <String>{};
    final excluidosNcf = <String>{};
    try {
      final filas = await _db.customSelect(
        'SELECT venta_id, documento FROM venta_exclusion_raiz',
      ).get();
      for (final fila in filas) {
        final id = fila.data['venta_id'];
        final documento = ((fila.data['documento'] as String?) ?? '').trim();
        if (id is int) excluidosIds.add(id);
        if (documento.startsWith('C-') ||
            documento.startsWith('V-') ||
            documento.startsWith('CR-')) {
          excluidosCotiz.add(documento);
        }
        if (documento.startsWith('B0') || documento.startsWith('B1')) {
          excluidosNcf.add(documento);
        }
      }
    } catch (_) {
      // La tabla de exclusión puede no existir en instalaciones antiguas.
    }

    final locales = await _db.select(_db.ventasTable).get();
    final porId = <int, VentasTableData>{};
    for (final v in locales) {
      final cotizacion = v.numeroCotizacion.trim();
      final ncf = (v.numeroFactura ?? '').trim();
      if (excluidosIds.contains(v.id) ||
          excluidosCotiz.contains(cotizacion) ||
          excluidosNcf.contains(ncf)) {
        continue;
      }
      porId[v.id] = v;
    }

    final pendientes = <VentasTableData>[];
    final eventosPorVenta = <int, List<int>>{};

    for (final evento in eventos) {
      final idEvento = evento['id'];
      final entidadId = evento['entidad_id'];
      final accion = ((evento['accion'] as String?) ?? '').trim();

      if (accion == 'delete') {
        if (entidadId is! int || idEvento is! int) continue;
        try {
          await SupabaseRestClient().delete(
            table: 'ventas',
            filters: {
              'negocio_id': 'eq.${negocioId.trim()}',
              'id_local': 'eq.$entidadId',
            },
          );
          await cola.marcarCompleto(idEvento);
        } catch (e, st) {
          await cola.registrarFallo(idEvento, e.toString());
          debugPrint('VentaSync cola delete #$entidadId: $e');
          debugPrint('$st');
        }
        continue;
      }

      if (entidadId is! int) continue;
      final venta = porId[entidadId];
      if (venta == null) {
        // La fila local ya no existe; evitamos que el evento quede atascado.
        final int? id = idEvento is int ? idEvento : null;
        if (id != null) await cola.marcarCompleto(id);
        continue;
      }

      pendientes.add(venta);
      if (idEvento is int) {
        eventosPorVenta.putIfAbsent(entidadId, () => []).add(idEvento);
      }
    }

    final unicos = <int, VentasTableData>{};
    for (final v in pendientes) {
      unicos[v.id] = v;
    }
    final lista = unicos.values.toList();
    if (lista.isEmpty) {
      debugPrint('VentaSync: cola sin ventas activas por enviar');
      return 0;
    }

    lista.sort((a, b) {
      final cmpPago = _prioridadGrupoPago(a.formaPago)
          .compareTo(_prioridadGrupoPago(b.formaPago));
      if (cmpPago != 0) return cmpPago;

      final cmpEstado = _prioridadEstadoVenta(a.estadoDocumento)
          .compareTo(_prioridadEstadoVenta(b.estadoDocumento));
      if (cmpEstado != 0) return cmpEstado;

      final cmpFecha = a.fecha.compareTo(b.fecha);
      if (cmpFecha != 0) return cmpFecha;
      return a.id.compareTo(b.id);
    });

    const lote = 20;
    final enviadosIds = <int>{};
    var enviadas = 0;

    for (var i = 0; i < lista.length; i += lote) {
      final fin = i + lote > lista.length ? lista.length : i + lote;
      final chunk = lista.sublist(i, fin);
      final payload = chunk
          .map((v) => _payloadVentaMovimiento(v, negocioId.trim()))
          .toList();

      try {
        await SupabaseRestClient().upsert(
          table: 'ventas',
          rows: payload,
          onConflict: 'negocio_id,id_local',
        );
      } catch (e, st) {
        for (final v in chunk) {
          for (final idEvento in eventosPorVenta[v.id] ?? <int>[]) {
            await cola.registrarFallo(idEvento, e.toString());
          }
        }
        debugPrint('VentaSync cola lote ${i + 1}: $e');
        debugPrint('$st');
        rethrow;
      }

      enviadosIds.addAll(chunk.map((v) => v.id));
      enviadas += chunk.length;
      debugPrint(
        'VentaSync cola: lote ${i ~/ lote + 1} → ${payload.length} movimiento(s)',
      );
    }

    final detalles = (await _db.select(_db.ventasDetalleTable).get())
        .where((d) => enviadosIds.contains(d.ventaId))
        .toList()
      ..sort((a, b) {
        final cmp = a.ventaId.compareTo(b.ventaId);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });

    var enviadosDetalles = 0;
    const loteDet = 20;
    for (var i = 0; i < detalles.length; i += loteDet) {
      final fin = i + loteDet > detalles.length ? detalles.length : i + loteDet;
      final chunk = detalles.sublist(i, fin);
      final detPayload = chunk
          .map((d) => _payloadDetalleMovimiento(d, negocioId.trim()))
          .toList();
      await SupabaseRestClient().upsert(
        table: 'ventas_detalle',
        rows: detPayload,
        onConflict: 'negocio_id,id_local',
      );
      enviadosDetalles += chunk.length;
      debugPrint('VentaSync cola detalle lote ${i ~/ loteDet + 1} → ${chunk.length}');
    }

    for (final entrada in eventosPorVenta.entries) {
      if (!enviadosIds.contains(entrada.key)) continue;
      for (final idEvento in entrada.value) {
        await cola.marcarCompleto(idEvento);
      }
    }

    try {
      final borradas = await limpiarExcluidasRemotas();
      if (borradas > 0) {
        debugPrint(
          'VentaSync cola: $borradas venta(s) excluida(s) eliminada(s) en remoto',
        );
      }
    } catch (e) {
      debugPrint('VentaSync cola: limpieza remota omitida por error: $e');
    }

    debugPrint(
      'VentaSync cola: OK → $enviadas venta(s), $enviadosDetalles detalle(s)',
    );
    return enviadas;
  }

  /// Grupo de forma de pago para ordenar el envío:
  /// 0 contado/efectivo/transferencia, 1 crédito, 2 otros.
  int _prioridadGrupoPago(String formaPago) {
    final valor = formaPago.trim().toLowerCase();
    if (valor.contains('contado') ||
        valor.contains('efectivo') ||
        valor.contains('transferencia')) {
      return 0;
    }
    if (valor.contains('credito') || valor.contains('crédito')) {
      return 1;
    }
    return 2;
  }

  /// Prioridad de documento: facturado, aprobado, crédito, cotización, borrador.
  int _prioridadEstadoVenta(String estadoDocumento) {
    return switch (estadoDocumento) {
      'facturado' => 0,
      'aprobado' => 1,
      'enCredito' => 2,
      'cotizado' => 3,
      'borrador' => 4,
      _ => 5,
    };
  }

  Map<String, dynamic> _payloadVentaMovimiento(
    VentasTableData v,
    String negocioId,
  ) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': v.id,
      'cliente_id_local': v.clienteId,
      'nombre_cliente': v.nombreCliente,
      'cliente_telefono': v.clienteTelefono,
      'cliente_whatsapp': v.clienteWhatsapp,
      'cliente_direccion': v.clienteDireccion,
      'fecha': v.fecha.toUtc().toIso8601String(),
      'monto_subtotal': v.montoSubtotal,
      'descuento_global': v.descuentoGlobal,
      'itbis': v.itbis,
      'monto_total': v.montoTotal,
      'forma_pago': v.formaPago,
      'efectivo_recibido': v.efectivoRecibido,
      'costo_envio': v.costoEnvio,
      'abono_inicial': v.abonoInicial,
      'numero_cuotas': v.numeroCuotas,
      'plazo_dias': v.plazoDias,
      'tasa_interes': v.tasaInteres,
      'monto_interes': v.montoInteres,
      'vencimiento': v.vencimiento?.toUtc().toIso8601String(),
      'numero_cotizacion': v.numeroCotizacion,
      'numero_factura': v.numeroFactura,
      'estado_documento': v.estadoDocumento,
      'usuario_id_local': v.usuarioId,
      'fecha_registro': v.fechaRegistro.toUtc().toIso8601String(),
      'descuento_id': v.descuentoId,
      'descuento_nombre': v.descuentoNombre,
      'monto_descuento': v.montoDescuento,
      'comprobante_entrega_impreso': v.comprobanteEntregaImpreso,
      'fecha_comprobante_entrega': v.fechaComprobanteEntrega
          ?.toUtc()
          .toIso8601String(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> _payloadDetalleMovimiento(
    VentaDetalleData d,
    String negocioId,
  ) {
    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': d.id,
      'venta_id_local': d.ventaId,
      'producto_id_local': d.productoId,
      'cantidad': d.cantidad,
      'precio_unitario': d.precioUnitario,
      'descuento_linea': d.descuentoLinea,
      'subtotal': d.subtotal,
      'impuesto': d.impuesto,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  /// Elimina en Supabase las ventas excluidas por tres criterios:
  /// id_local, cotización y NCF. Así una copia remota que reaparezca con
  /// otro id_local también se elimina. No toca documentos no incluidos.
  Future<int> limpiarExcluidasRemotas() async {
    if (!SupabaseConfig.isConfigured) return 0;
    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) return 0;

    final excluidosIds = <int>{};
    final excluidosCotiz = <String>{};
    final excluidosNcf = <String>{};
    try {
      final filas = await _db.customSelect(
        'SELECT venta_id, documento FROM venta_exclusion_raiz',
      ).get();
      for (final fila in filas) {
        final id = fila.data['venta_id'];
        final documento = ((fila.data['documento'] as String?) ?? '').trim();
        if (id is int) excluidosIds.add(id);
        if (documento.startsWith('C-') ||
            documento.startsWith('V-') ||
            documento.startsWith('CR-')) {
          excluidosCotiz.add(documento);
        }
        if (documento.startsWith('B0') || documento.startsWith('B1')) {
          excluidosNcf.add(documento);
        }
      }
    } catch (_) {
      return 0;
    }

    if (excluidosIds.isEmpty &&
        excluidosCotiz.isEmpty &&
        excluidosNcf.isEmpty) {
      return 0;
    }

    final cliente = SupabaseRestClient();
    final remotas = await cliente.select(
      table: 'ventas',
      filters: {'negocio_id': 'eq.$negocioId'},
    );

    final locales = await _db.select(_db.ventasTable).get();
    final activosLocales = locales
        .where((v) => !excluidosIds.contains(v.id))
        .toList();
    final activosIds = activosLocales.map((v) => v.id).toSet();
    final activasCotizaciones = activosLocales
        .map((v) => v.numeroCotizacion.trim())
        .where((valor) => valor.isNotEmpty)
        .toSet();
    final activasNcf = activosLocales
        .map((v) => (v.numeroFactura ?? '').trim())
        .where((valor) => valor.isNotEmpty)
        .toSet();

    final candidatos = <int>{};
    for (final r in remotas) {
      final id = r['id_local'];
      final cotizacion = ((r['numero_cotizacion'] as String?) ?? '').trim();
      final ncf = ((r['numero_factura'] as String?) ?? '').trim();

      final coincideId = id is int && excluidosIds.contains(id);
      final coincideCotiz = id is int &&
          cotizacion.isNotEmpty &&
          excluidosCotiz.contains(cotizacion) &&
          (!activasCotizaciones.contains(cotizacion) ||
              !activosIds.contains(id));
      final coincideNcf = id is int &&
          ncf.isNotEmpty &&
          excluidosNcf.contains(ncf) &&
          (!activasNcf.contains(ncf) || !activosIds.contains(id));

      if (id is int && (coincideId || coincideCotiz || coincideNcf)) {
        candidatos.add(id);
      }
    }

    final lista = candidatos.toList();
    var borradas = 0;
    for (var i = 0; i < lista.length; i += 20) {
      final fin = i + 20 > lista.length ? lista.length : i + 20;
      final chunk = lista.sublist(i, fin);
      await cliente.delete(
        table: 'ventas',
        filters: {
          'negocio_id': 'eq.$negocioId',
          'id_local': 'in.(${chunk.join(',')})',
        },
      );
      borradas += chunk.length;
    }

    final detallesRemotos = await cliente.select(
      table: 'ventas_detalle',
      filters: {'negocio_id': 'eq.$negocioId'},
    );
    final detallesExcluidos = <int>{};
    for (final r in detallesRemotos) {
      final ventaId = r['venta_id_local'];
      final detalleId = r['id_local'];
      if (ventaId is int &&
          candidatos.contains(ventaId) &&
          detalleId is int) {
        detallesExcluidos.add(detalleId);
      }
    }

    final detalles = detallesExcluidos.toList();
    for (var i = 0; i < detalles.length; i += 20) {
      final fin = i + 20 > detalles.length ? detalles.length : i + 20;
      final chunk = detalles.sublist(i, fin);
      await cliente.delete(
        table: 'ventas_detalle',
        filters: {
          'negocio_id': 'eq.$negocioId',
          'id_local': 'in.(${chunk.join(',')})',
        },
      );
    }

    debugPrint(
      'VentaSync limpieza remota: ventas=$borradas detalles=${detalles.length}',
    );
    return borradas;
  }
}
