import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';
import 'package:fiscogest_rd/features/impuestos/domain/services/resolver_tasa_itbis.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/services/i_cotizacion_service.dart';

class CotizacionServiceImpl implements ICotizacionService {
  CotizacionServiceImpl();

  static final _formatoFecha = DateFormat('dd/MM/yyyy HH:mm');

  String _monto(double valor) => formatRd(valor);

  @override
  Future<Uint8List> generarPdfBytes(
    Venta cotizacion, {
    ConfiguracionEntity? empresa,
  }) async {
    final doc = pw.Document(
      title: 'Cotización ${cotizacion.numeroCotizacion}',
      author: empresa?.nombreComercial.trim().isNotEmpty == true
          ? empresa!.nombreComercial.trim()
          : 'FiscoGest RD',
    );
    final nombreEmpresa = empresa?.nombreComercial.trim().isNotEmpty == true
        ? empresa!.nombreComercial.trim()
        : empresa?.razonSocial.trim().isNotEmpty == true
        ? empresa!.razonSocial.trim()
        : 'FiscoGest RD';
    final filas = cotizacion.detalles
        .map(
          (detalle) => [
            detalle.nombreProducto?.trim().isNotEmpty == true
                ? detalle.nombreProducto!.trim()
                : 'Producto',
            detalle.cantidad.toString(),
            _monto(detalle.precioUnitario),
            _monto(detalle.subtotalLinea ?? detalle.subtotal),
          ],
        )
        .toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => [
          pw.Center(
            child: pw.Text(
              nombreEmpresa.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          if ((empresa?.rnc ?? '').trim().isNotEmpty &&
              (empresa?.docMostrarRnc ?? true))
            pw.Center(child: pw.Text('RNC: ${empresa!.rnc.trim()}')),
          if ((empresa?.telefono ?? '').trim().isNotEmpty &&
              (empresa?.docMostrarTelefono ?? true))
            pw.Center(child: pw.Text('Tel: ${empresa!.telefono.trim()}')),
          if ((empresa?.direccion ?? '').trim().isNotEmpty &&
              (empresa?.docMostrarDireccion ?? true))
            pw.Center(
              child: pw.Text(
                empresa!.direccion.trim(),
                textAlign: pw.TextAlign.center,
              ),
            ),
          pw.SizedBox(height: 12),
          pw.Center(
            child: pw.Text(
              'COTIZACIÓN',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Divider(),
          _fila('Número', cotizacion.numeroCotizacion),
          _fila('Fecha', _formatoFecha.format(cotizacion.fecha)),
          _fila(
            'Cliente',
            cotizacion.nombreCliente?.trim().isNotEmpty == true
                ? cotizacion.nombreCliente!.trim()
                : 'Consumidor Final',
          ),
          if ((cotizacion.clienteTelefono ?? '').trim().isNotEmpty)
            _fila('Teléfono', cotizacion.clienteTelefono!.trim()),
          if ((cotizacion.clienteDireccion ?? '').trim().isNotEmpty)
            _fila('Dirección', cotizacion.clienteDireccion!.trim()),
          _fila('Forma de pago', cotizacion.formaPago.toUpperCase()),
          pw.SizedBox(height: 14),
          pw.Text(
            'Detalle de productos',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
          ),
          pw.SizedBox(height: 6),
          if (filas.isEmpty)
            pw.Text('Esta cotización no tiene productos registrados.')
          else
            pw.TableHelper.fromTextArray(
              headers: ['Producto', 'Cant.', 'Precio unitario', 'Importe'],
              data: filas,
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFE8EEF5),
              ),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
            ),
          pw.SizedBox(height: 14),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: 250,
              child: pw.Column(
                children: [
                  _total('Subtotal', cotizacion.subtotal),
                  if (cotizacion.montoDescuento > 0)
                    _total('Descuento', -cotizacion.montoDescuento),
                  if (cotizacion.itbis > 0)
                    _total(
                      etiquetaItbisLineas(
                        cotizacion.detalles.map((d) => d.tasaImpuesto),
                      ),
                      cotizacion.itbis,
                    ),
                  if (cotizacion.costoEnvio > 0)
                    _total('Envío', cotizacion.costoEnvio),
                  pw.Divider(),
                  _total('TOTAL COTIZADO', cotizacion.total, destacado: true),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Center(
            child: pw.Text(
              (empresa?.docPiePagina.trim().isNotEmpty == true)
                  ? empresa!.docPiePagina.trim()
                  : 'Cotización válida como propuesta comercial; no representa una factura.',
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 9),
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  pw.Widget _fila(String etiqueta, String valor) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 4),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 100,
          child: pw.Text(
            etiqueta,
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Expanded(child: pw.Text(valor)),
      ],
    ),
  );

  pw.Widget _total(
    String etiqueta,
    double valor, {
    bool destacado = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          etiqueta,
          style: pw.TextStyle(
            fontSize: destacado ? 12 : 10,
            fontWeight: destacado ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.Text(
          _monto(valor),
          style: pw.TextStyle(
            fontSize: destacado ? 12 : 10,
            fontWeight: destacado ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ],
    ),
  );

  String _nombreArchivo(Venta cotizacion) {
    final safe = cotizacion.numeroCotizacion.replaceAll(
      RegExp(r'[^A-Za-z0-9_-]'),
      '_',
    );
    return 'cotizacion_$safe.pdf';
  }

  @override
  Future<String> generarImpresion(
    Venta cotizacion, {
    ConfiguracionEntity? empresa,
  }) async {
    final bytes = await generarPdfBytes(cotizacion, empresa: empresa);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _nombreArchivo(cotizacion),
      format: PdfPageFormat.a4,
    );
    return 'Vista de impresión abierta para ${cotizacion.numeroCotizacion}.';
  }

  @override
  Future<String> exportarPDF(
    Venta cotizacion, {
    ConfiguracionEntity? empresa,
  }) async {
    final bytes = await generarPdfBytes(cotizacion, empresa: empresa);
    final directorio = await getTemporaryDirectory();
    final archivo = File('${directorio.path}/${_nombreArchivo(cotizacion)}');
    await archivo.writeAsBytes(bytes, flush: true);
    return archivo.path;
  }

  @override
  Future<void> enviarPorCorreo(
    Venta cotizacion,
    String correoDestinatario, {
    ConfiguracionEntity? empresa,
  }) async {
    final bytes = await generarPdfBytes(cotizacion, empresa: empresa);
    final nombre = _nombreArchivo(cotizacion);
    final directorio = await getTemporaryDirectory();
    final archivo = File('${directorio.path}/$nombre');
    await archivo.writeAsBytes(bytes, flush: true);
    final nombreEmpresa = empresa?.nombreComercial.trim().isNotEmpty == true
        ? empresa!.nombreComercial.trim()
        : 'FiscoGest RD';
    await Share.shareXFiles(
      [XFile(archivo.path, mimeType: 'application/pdf', name: nombre)],
      text: correoDestinatario.trim().isEmpty
          ? 'Adjunto cotización ${cotizacion.numeroCotizacion}.'
          : 'Para: ${correoDestinatario.trim()}\n'
                'Adjunto cotización ${cotizacion.numeroCotizacion}.',
      subject: 'Cotización ${cotizacion.numeroCotizacion} — $nombreEmpresa',
    );
  }

  @override
  Future<void> imprimirPdf(
    Venta cotizacion, {
    ConfiguracionEntity? empresa,
  }) async {
    final bytes = await generarPdfBytes(cotizacion, empresa: empresa);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _nombreArchivo(cotizacion),
      format: PdfPageFormat.a4,
    );
  }
}
