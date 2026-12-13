import 'package:fiscogest_rd/features/facturacion/presentation/pdf/comprobante_pdf.dart';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';
import 'package:fiscogest_rd/features/ventas/domain/services/i_factura_service.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/features/impuestos/domain/services/resolver_tasa_itbis.dart';

class FacturaServiceImpl implements IFacturaService {
  FacturaServiceImpl();

  static final _fmtFecha = DateFormat('dd/MM/yyyy HH:mm');
  String _monto(double v) => formatRd(v);

  @override
  String generarTextoFactura(Venta venta, {ConfiguracionEntity? empresa}) {
    final b = StringBuffer();
    final nombre = (empresa?.nombreComercial.trim().isNotEmpty == true)
        ? empresa!.nombreComercial.trim()
        : (empresa?.razonSocial.trim().isNotEmpty == true
              ? empresa!.razonSocial.trim()
              : 'Comprobante de venta');
    b.writeln('========================================');
    b.writeln('           ${nombre.toUpperCase()}');
    if (empresa?.docMostrarRnc != false &&
        (empresa?.rnc.trim().isNotEmpty == true)) {
      b.writeln('RNC: ${empresa!.rnc.trim()}');
    }
    if (empresa?.docMostrarDireccion == true &&
        (empresa?.direccion.trim().isNotEmpty == true)) {
      b.writeln(empresa!.direccion.trim());
    }
    if (empresa?.docMostrarTelefono == true &&
        (empresa?.telefono.trim().isNotEmpty == true)) {
      b.writeln('Tel: ${empresa!.telefono.trim()}');
    }
    b.writeln('         FACTURA DE VENTA');
    b.writeln('========================================');
    b.writeln('');
    if (venta.numeroFactura != null && venta.numeroFactura!.isNotEmpty) {
      b.writeln('N° Factura: ${venta.numeroFactura}');
      b.writeln('Ref. Cotización: ${venta.numeroCotizacion}');
    } else {
      b.writeln('Cotización: ${venta.numeroCotizacion}');
    }
    b.writeln('Fecha:  ${_fmtFecha.format(venta.fecha)}');
    b.writeln('Cliente ID: ${venta.clienteId}');
    if (venta.nombreCliente != null && venta.nombreCliente!.isNotEmpty) {
      b.writeln('Cliente: ${venta.nombreCliente}');
    }
    b.writeln('Forma de Pago: ${venta.tipoPago.toUpperCase()}');
    b.writeln(venta.esCredito ? 'Crédito: SÍ' : 'Crédito: NO');
    if (venta.costoEnvio > 0) {
      b.writeln('Envío: ${_monto(venta.costoEnvio)}');
    }
    if (venta.abonoInicial > 0) {
      b.writeln('Abono: ${_monto(venta.abonoInicial)}');
    }
    b.writeln('');
    b.writeln('----------------------------------------');
    b.writeln('DETALLE DE PRODUCTOS');
    b.writeln('----------------------------------------');
    for (var i = 0; i < venta.detalles.length; i++) {
      final d = venta.detalles[i];
      b.writeln('${i + 1}. ${d.nombreProducto ?? "Producto"}');
      b.writeln('   Cant: ${d.cantidad}  x  ${_monto(d.precioUnitario)}');
      final sub = d.subtotalLinea ?? d.subtotal;
      b.writeln(
        '   Subtotal: ${_monto(sub)}${sufijoTasaLinea(d.tasaImpuesto, ceroEsExento: false)}',
      );
      b.writeln('');
    }
    b.writeln('----------------------------------------');
    b.writeln('Subtotal:          ${_monto(venta.subtotal)}');
    if (venta.montoDescuento > 0) {
      b.writeln('Descuento:         ${_monto(venta.montoDescuento)}');
    }
    if (empresa?.docMostrarItbisDesglose != false && venta.itbis > 0.009) {
      b.writeln(
        '${etiquetaItbisLineas(venta.detalles.map((d) => d.tasaImpuesto))}:       ${_monto(venta.itbis)}',
      );
    }
    if (venta.costoEnvio > 0) {
      b.writeln('Envío:             ${_monto(venta.costoEnvio)}');
    }
    b.writeln('========================================');
    b.writeln('TOTAL A PAGAR:     ${_monto(venta.total)}');
    b.writeln('========================================');
    b.writeln('');
    final pie = (empresa?.docPiePagina.trim().isNotEmpty == true)
        ? empresa!.docPiePagina.trim()
        : '¡GRACIAS POR SU COMPRA!';
    b.writeln('       $pie');
    b.writeln('========================================');
    return b.toString();
  }

  @override
  Future<Uint8List> generarPdfBytes(
    Venta venta, {
    ConfiguracionEntity? empresa,
  }) async {
    return ComprobantePdf.generarBytes(venta, empresa: empresa);
  }

  @override
  Future<void> imprimirFactura(
    Venta venta, {
    ConfiguracionEntity? empresa,
  }) async {
    final texto = generarTextoFactura(venta, empresa: empresa);
    await Clipboard.setData(ClipboardData(text: texto));
  }

  @override
  Future<void> imprimirPdf(Venta venta, {ConfiguracionEntity? empresa}) async {
    await ComprobantePdf.imprimirFactura(
      venta,
      empresa: empresa,
      compartir: false,
    );
  }

  @override
  Future<String> exportarPDF(
    Venta venta, {
    ConfiguracionEntity? empresa,
  }) async {
    final bytes = await generarPdfBytes(venta, empresa: empresa);
    final directorio = await getTemporaryDirectory();
    final ref = (venta.numeroFactura ?? venta.numeroCotizacion)
        .replaceAll('/', '_')
        .replaceAll(' ', '_');
    final ruta = '${directorio.path}/factura_$ref.pdf';
    await File(ruta).writeAsBytes(bytes, flush: true);
    return ruta;
  }

  @override
  Future<void> enviarPorCorreo(
    Venta venta,
    String correoDestinatario, {
    ConfiguracionEntity? empresa,
  }) async {
    final ruta = await exportarPDF(venta, empresa: empresa);
    final nro = venta.numeroFactura ?? venta.numeroCotizacion;
    await Share.shareXFiles(
      [XFile(ruta, mimeType: 'application/pdf')],
      text: correoDestinatario.isNotEmpty
          ? 'Destinatario: $correoDestinatario\nAdjunto factura $nro'
          : 'Adjunto factura $nro',
      subject: 'Factura $nro — FiscoGest RD',
    );
  }
}
