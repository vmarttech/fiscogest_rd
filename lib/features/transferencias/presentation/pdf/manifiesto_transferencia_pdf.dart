import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';
import 'package:fiscogest_rd/features/transferencias/domain/entities/transferencia.dart';

/// Manifiesto de transferencia inter-almacén + packing/batch list (A4).
/// Los valores globales de manifiesto_config_global tienen prioridad sobre
/// los campos legacy de ConfiguracionEntity; si faltan, usa los legacy.
class ManifiestoTransferenciaPdf {
  ManifiestoTransferenciaPdf._();

  static final _fmtFecha = DateFormat('dd/MM/yyyy');
  static final _fmtNum = NumberFormat('#,##0.00', 'es_DO');

  static Future<Uint8List> generar({
    required Transferencia t,
    required ConfiguracionEntity cfg,
    String? transportista,
    String? observaciones,
    Map<String, Object?>? globalCfg,
    String? numeroManifiesto,
  }) async {
    String g(String key, String fallback) {
      final v = globalCfg?[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
      return fallback;
    }

    bool gb(String key, bool fallback) {
      final v = globalCfg?[key];
      if (v is bool) return v;
      if (v is num) return v != 0;
      return fallback;
    }

    String orDash(String v) => v.trim().isEmpty ? '—' : v.trim();

    final doc = pw.Document();
    final nro = 'TR-${t.fecha.year}-${(t.id ?? 0).toString().padLeft(5, '0')}';
    final mnf = (numeroManifiesto ?? '').trim().isNotEmpty
        ? numeroManifiesto!.trim()
        : 'MNF-${(t.id ?? 0).toString().padLeft(6, '0')}';
    final codigo = (t.productoCodigo ?? '').trim().isEmpty
        ? 'PROD-${t.productoId}'
        : t.productoCodigo!.trim();
    final nombre = (t.productoNombre ?? 'Producto ${t.productoId}').trim();
    final origen = t.origenNombre ?? 'Almacén ${t.almacenOrigenId}';
    final destino = t.destinoNombre ?? 'Almacén ${t.almacenDestinoId}';
    final cant = t.cantidad;
    final nota = (observaciones ?? t.nota ?? '').trim();

    final titulo = g('titulo', cfg.transfTituloManifiesto);
    final subtitulo = g('subtitulo', cfg.transfSubtituloManifiesto);
    final transportistaFinal = g(
      'transportista',
      transportista ?? cfg.transfTransportistaDefault,
    );
    final observacionDefault = g(
      'observaciones',
      cfg.transfObservacionesDefault,
    );
    final mostrarFirmas = gb('mostrar_firmas', cfg.transfMostrarFirmas);
    final precaucion = g('texto_precaucion', '');

    final headerStyle = pw.TextStyle(
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
      color: PdfColors.blueGrey800,
    );
    const cellStyle = pw.TextStyle(fontSize: 8);
    const titleBlue = PdfColor.fromInt(0xFF1E3A5F);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 40),
        build: (ctx) => [
          pw.Center(
            child: pw.Text(
              titulo.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: titleBlue,
              ),
            ),
          ),
          if (subtitulo.trim().isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Center(
              child: pw.Text(
                subtitulo.trim(),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blueGrey700,
                ),
              ),
            ),
          ],
          if (cfg.docMostrarLogo || cfg.nombreComercial.trim().isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Center(
              child: pw.Text(
                cfg.nombreComercial.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            if (cfg.docMostrarRnc && cfg.rnc.trim().isNotEmpty)
              pw.Center(
                child: pw.Text(
                  'RNC: ${cfg.rnc}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
          ],
          pw.SizedBox(height: 14),

          // Cabecera de custodia y datos del transporte
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.blueGrey200),
              borderRadius: pw.BorderRadius.circular(4),
              color: PdfColors.blueGrey50,
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _kv('N° Documento', nro, headerStyle),
                      _kv('Almacén Origen', origen, headerStyle),
                      _kv('Almacén Destino', destino, headerStyle),
                      _kv(
                        'Tipo Movimiento',
                        'Transferencia de Producto',
                        headerStyle,
                      ),
                      _kv('Nº Manifiesto Ruta', mnf, headerStyle),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _kv(
                        'Fecha Emisión',
                        _fmtFecha.format(t.fecha),
                        headerStyle,
                      ),
                      _kv(
                        'Fecha Envío',
                        _fmtFecha.format(t.fecha),
                        headerStyle,
                      ),
                      if (gb('mostrar_transporte', true))
                        _kv(
                          'Transportista / Operador',
                          orDash(transportistaFinal),
                          headerStyle,
                        ),
                      if (gb('mostrar_conductor', true)) ...[
                        _kv(
                          'Conductor',
                          orDash(g('conductor', '')),
                          headerStyle,
                        ),
                        _kv(
                          'Cédula / ID',
                          orDash(g('conductor_documento', '')),
                          headerStyle,
                        ),
                        _kv(
                          'Licencia',
                          orDash(g('conductor_licencia', '')),
                          headerStyle,
                        ),
                        _kv(
                          'Teléfono',
                          orDash(g('conductor_telefono', '')),
                          headerStyle,
                        ),
                      ],
                      if (gb('mostrar_vehiculo', true)) ...[
                        _kv('Vehículo', orDash(g('vehiculo', '')), headerStyle),
                        _kv('Placa', orDash(g('placa', '')), headerStyle),
                      ],
                      if (gb('mostrar_precinto', true))
                        _kv(
                          'Precinto / Sello',
                          orDash(g('precinto', '')),
                          headerStyle,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          pw.Text(
            'Detalle de Carga y Desglose de Lotes (Packing & Batch List)',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: titleBlue,
            ),
          ),
          pw.SizedBox(height: 8),

          pw.Table(
            border: pw.TableBorder.all(
              color: PdfColors.blueGrey300,
              width: 0.5,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.3),
              1: const pw.FlexColumnWidth(2.4),
              2: const pw.FlexColumnWidth(1.2),
              3: const pw.FlexColumnWidth(0.9),
              4: const pw.FlexColumnWidth(0.9),
              5: const pw.FlexColumnWidth(0.8),
              6: const pw.FlexColumnWidth(1.2),
              7: const pw.FlexColumnWidth(0.9),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFF1E3A5F),
                ),
                children: [
                  _th('Código / EAN'),
                  _th('Descripción Producto'),
                  _th('Nº Lote (Batch)'),
                  _th('F. Caducidad'),
                  _th('Cant. (Uds)'),
                  _th('Bultos'),
                  _th('P. Neto (Kg)'),
                  _th('P. Bruto (Kg)'),
                ],
              ),
              pw.TableRow(
                children: [
                  _td(codigo, cellStyle),
                  _td(nombre, cellStyle),
                  _td('—', cellStyle),
                  _td('—', cellStyle),
                  _td(
                    _fmtNum.format(cant),
                    cellStyle,
                    align: pw.TextAlign.right,
                  ),
                  _td('—', cellStyle),
                  _td('—', cellStyle, align: pw.TextAlign.right),
                  _td('—', cellStyle, align: pw.TextAlign.right),
                ],
              ),
              pw.TableRow(
                decoration: const pw.BoxDecoration(
                  color: PdfColors.blueGrey100,
                ),
                children: [
                  _td('TOTALES', cellStyle, bold: true),
                  _td('', cellStyle),
                  _td('', cellStyle),
                  _td('', cellStyle),
                  _td(
                    _fmtNum.format(cant),
                    cellStyle,
                    bold: true,
                    align: pw.TextAlign.right,
                  ),
                  _td('—', cellStyle, bold: true),
                  _td('—', cellStyle, bold: true, align: pw.TextAlign.right),
                  _td('—', cellStyle, bold: true, align: pw.TextAlign.right),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          pw.Text(
            'Observaciones / Instrucciones de Carga',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: titleBlue,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.blueGrey200),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              nota.isEmpty ? observacionDefault.trim() : nota,
              style: const pw.TextStyle(fontSize: 9, lineSpacing: 1.3),
            ),
          ),
          if (precaucion.trim().isNotEmpty) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              precaucion.trim(),
              style: pw.TextStyle(
                fontSize: 7.5,
                fontStyle: pw.FontStyle.italic,
                color: PdfColors.grey700,
              ),
            ),
          ],

          if (mostrarFirmas) ...[
            pw.SizedBox(height: 36),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _firma('Despachado por (Origen)', 'Firma y Sello'),
                _firma('Transportista (Ruta)', 'Firma y Cédula'),
                _firma('Recibido por (Destino)', 'Firma y Sello'),
              ],
            ),
          ],

          if (cfg.docPiePagina.trim().isNotEmpty) ...[
            pw.SizedBox(height: 28),
            pw.Center(
              child: pw.Text(
                cfg.docPiePagina,
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey600,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static Future<void> imprimir({
    required Transferencia t,
    required ConfiguracionEntity cfg,
    String? transportista,
    String? observaciones,
    Map<String, Object?>? globalCfg,
    String? numeroManifiesto,
  }) async {
    final bytes = await generar(
      t: t,
      cfg: cfg,
      transportista: transportista,
      observaciones: observaciones,
      numeroManifiesto: numeroManifiesto,
      globalCfg: globalCfg,
    );
    final name =
        'Manifiesto_TR_${t.fecha.year}_${(t.id ?? 0).toString().padLeft(5, '0')}.pdf';
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
  }

  static pw.Widget _kv(String k, String v, pw.TextStyle style) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(text: '$k: ', style: style),
            pw.TextSpan(text: v, style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _th(String t) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Text(
      t,
      style: pw.TextStyle(
        fontSize: 7,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
    ),
  );

  static pw.Widget _td(
    String t,
    pw.TextStyle style, {
    bool bold = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Text(
      t,
      textAlign: align,
      style: bold ? style.copyWith(fontWeight: pw.FontWeight.bold) : style,
    ),
  );

  static pw.Widget _firma(String titulo, String sub) {
    return pw.Column(
      children: [
        pw.Container(
          width: 140,
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: PdfColors.grey700)),
          ),
          padding: const pw.EdgeInsets.only(top: 4),
          child: pw.Column(
            children: [
              pw.Text(
                titulo,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                sub,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(
                  fontSize: 7,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
