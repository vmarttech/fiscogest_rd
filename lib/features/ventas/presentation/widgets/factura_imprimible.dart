import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';
import 'package:fiscogest_rd/core/ui/fisco_gest_notifications.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/features/impuestos/domain/services/resolver_tasa_itbis.dart';
import 'package:fiscogest_rd/core/i18n/servicio_idioma.dart';

/// Vista previa / copia de factura. Montos vía [formatRd] (país activo).
/// Cabecera y flags desde [empresa] (Configuración).
class FacturaImprimible extends StatelessWidget {
  const FacturaImprimible({
    super.key,
    required this.venta,
    required this.onCerrar,
    this.empresa,
  });

  final Venta venta;
  final VoidCallback onCerrar;
  final ConfiguracionEntity? empresa;

  String _m(double valor) => formatRd(valor);

  String _fecha(DateTime fecha) => DateFormat('dd/MM/yyyy HH:mm').format(fecha);

  double get _descuentoTotal =>
      venta.detalles.fold<double>(0.0, (s, e) => s + e.montoDescuento);

  double get _baseGravable => venta.subtotal;

  String get _nombreNegocio {
    final n = empresa?.nombreComercial.trim() ?? '';
    if (n.isNotEmpty) return n;
    final r = empresa?.razonSocial.trim() ?? '';
    if (r.isNotEmpty) return r;
    return 'Comprobante de venta';
  }

  bool get _showRnc =>
      empresa?.docMostrarRnc != false &&
      (empresa?.rnc.trim().isNotEmpty == true);

  bool get _showDir =>
      empresa?.docMostrarDireccion == true &&
      (empresa?.direccion.trim().isNotEmpty == true);

  bool get _showTel =>
      empresa?.docMostrarTelefono == true &&
      (empresa?.telefono.trim().isNotEmpty == true);

  bool get _showCliente => empresa?.docMostrarCliente != false;

  bool get _showItbis =>
      empresa?.docMostrarItbisDesglose != false && venta.itbis > 0.009;

  String get _pie {
    final p = empresa?.docPiePagina.trim() ?? '';
    return p.isNotEmpty ? p : '¡GRACIAS POR SU COMPRA!';
  }

  TextAlign get _alineacionPie => switch (empresa?.docAlineacionPie) {
    'left' => TextAlign.left,
    'right' => TextAlign.right,
    _ => TextAlign.center,
  };

  TextStyle get _mono => const TextStyle(fontFamily: 'Courier', fontSize: 12);

  @override
  Widget build(BuildContext context) {
    final esCredito = venta.esCredito;
    final descuentoTotal = _descuentoTotal;
    final baseGravable = _baseGravable;
    final tieneNumeroFactura =
        venta.numeroFactura != null && venta.numeroFactura!.isNotEmpty;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              '========================================',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              _nombreNegocio.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'Courier',
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            if (_showRnc)
              Text(
                'RNC: ${empresa!.rnc.trim()}',
                style: _mono,
                textAlign: TextAlign.center,
              ),
            if (_showDir)
              Text(
                empresa!.direccion.trim(),
                style: _mono,
                textAlign: TextAlign.center,
              ),
            if (_showTel)
              Text(
                'Tel: ${empresa!.telefono.trim()}',
                style: _mono,
                textAlign: TextAlign.center,
              ),
            const Text(
              '         FACTURA DE VENTA',
              style: TextStyle(fontFamily: 'Courier', fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              '========================================',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (tieneNumeroFactura) ...[
              Text('N° Factura: ${venta.numeroFactura}', style: _mono),
              Text('Ref. Cotización: ${venta.numeroCotizacion}', style: _mono),
            ] else
              Text('Cotización: ${venta.numeroCotizacion}', style: _mono),
            Text('Fecha:   ${_fecha(venta.fecha)}', style: _mono),
            if (_showCliente) ...[
              Text('Cliente ID: ${venta.clienteId}', style: _mono),
              if (venta.nombreCliente != null)
                Text('Cliente: ${venta.nombreCliente}', style: _mono),
            ],
            Text(
              'Forma de Pago: ${venta.tipoPago.toUpperCase()}',
              style: _mono,
            ),
            Text('Crédito: ${esCredito ? "SÍ" : "NO"}', style: _mono),
            const SizedBox(height: 8),
            const Text(
              '----------------------------------------',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
            ),
            const SizedBox(height: 8),
            const Text(
              'DETALLE DE PRODUCTOS',
              style: TextStyle(
                fontFamily: 'Courier',
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '----------------------------------------',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
            ),
            const SizedBox(height: 8),
            ...venta.detalles.asMap().entries.map((entry) {
              final i = entry.key;
              final linea = entry.value;
              final nombre = linea.nombreProducto ?? 'Producto';
              final sub = linea.subtotalLinea ?? linea.subtotal;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i + 1}. $nombre', style: _mono),
                  Text(
                    '   Cant: ${linea.cantidad}  x  ${_m(linea.precioUnitario)}',
                    style: _mono,
                  ),
                  Text(
                    '   Subtotal: ${_m(sub)}${sufijoTasaLinea(linea.tasaImpuesto, ceroEsExento: false)}',
                    style: _mono,
                  ),
                  if (linea.montoDescuento != 0.0)
                    Text(
                      '   Descuento: -${_m(linea.montoDescuento)}',
                      style: const TextStyle(
                        fontFamily: 'Courier',
                        fontSize: 12,
                        color: Colors.green,
                      ),
                    ),
                  const SizedBox(height: 4),
                ],
              );
            }),
            const SizedBox(height: 8),
            const Text(
              '----------------------------------------',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text('Subtotal:          ${_m(venta.subtotal)}', style: _mono),
            if (descuentoTotal != 0.0) ...[
              Text(
                'Descuento:         -${_m(descuentoTotal)}',
                style: const TextStyle(
                  fontFamily: 'Courier',
                  fontSize: 12,
                  color: Colors.green,
                ),
              ),
              Text('Base Gravable:     ${_m(baseGravable)}', style: _mono),
            ],
            if (_showItbis)
              Text(
                '${etiquetaItbisLineas(venta.detalles.map((d) => d.tasaImpuesto))}:       ${_m(venta.itbis)}',
                style: _mono,
              ),
            const SizedBox(height: 4),
            const Text(
              '========================================',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
            ),
            Text(
              'TOTAL A PAGAR:     ${_m(venta.total)}',
              style: const TextStyle(
                fontFamily: 'Courier',
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Text(
              '========================================',
              style: TextStyle(fontFamily: 'Courier', fontSize: 12),
            ),
            const SizedBox(height: 16),
            Text(_pie, style: _mono, textAlign: _alineacionPie),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(
                        text: _generarTexto(descuentoTotal, baseGravable),
                      ),
                    );
                    FiscoGestNotifications.show(
                      const SnackBar(
                        content: Text('Factura copiada al portapapeles'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(ServicioIdioma.t(context, 'Copiar')),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: onCerrar,
                  icon: const Icon(Icons.check_circle_outline, size: 16),
                  label: Text(ServicioIdioma.t(context, 'Cerrar')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _generarTexto(double descuentoTotal, double baseGravable) {
    final b = StringBuffer();
    b.writeln('========================================');
    b.writeln('           ${_nombreNegocio.toUpperCase()}');
    if (_showRnc) b.writeln('RNC: ${empresa!.rnc.trim()}');
    if (_showDir) b.writeln(empresa!.direccion.trim());
    if (_showTel) b.writeln('Tel: ${empresa!.telefono.trim()}');
    b.writeln('         FACTURA DE VENTA');
    b.writeln('========================================');
    if (venta.numeroFactura != null && venta.numeroFactura!.isNotEmpty) {
      b.writeln('N° Factura: ${venta.numeroFactura}');
      b.writeln('Ref. Cotización: ${venta.numeroCotizacion}');
    } else {
      b.writeln('Cotización: ${venta.numeroCotizacion}');
    }
    b.writeln('Fecha:   ${_fecha(venta.fecha)}');
    if (_showCliente) {
      b.writeln('Cliente ID: ${venta.clienteId}');
      if (venta.nombreCliente != null) {
        b.writeln('Cliente: ${venta.nombreCliente}');
      }
    }
    b.writeln('Forma de Pago: ${venta.tipoPago.toUpperCase()}');
    b.writeln('Crédito: ${venta.esCredito ? "SÍ" : "NO"}');
    b.writeln('----------------------------------------');
    b.writeln('DETALLE DE PRODUCTOS');
    b.writeln('----------------------------------------');
    for (var i = 0; i < venta.detalles.length; i++) {
      final linea = venta.detalles[i];
      final nombre = linea.nombreProducto ?? 'Producto';
      final sub = linea.subtotalLinea ?? linea.subtotal;
      b.writeln('${i + 1}. $nombre');
      b.writeln('   Cant: ${linea.cantidad}  x  ${_m(linea.precioUnitario)}');
      b.writeln(
        '   Subtotal: ${_m(sub)}${sufijoTasaLinea(linea.tasaImpuesto, ceroEsExento: false)}',
      );
      if (linea.montoDescuento != 0.0) {
        b.writeln('   Descuento: -${_m(linea.montoDescuento)}');
      }
    }
    b.writeln('----------------------------------------');
    b.writeln('Subtotal:          ${_m(venta.subtotal)}');
    if (descuentoTotal != 0.0) {
      b.writeln('Descuento:         -${_m(descuentoTotal)}');
      b.writeln('Base Gravable:     ${_m(baseGravable)}');
    }
    if (_showItbis) {
      b.writeln(
        '${etiquetaItbisLineas(venta.detalles.map((d) => d.tasaImpuesto))}:       ${_m(venta.itbis)}',
      );
    }
    b.writeln('========================================');
    b.writeln('TOTAL A PAGAR:     ${_m(venta.total)}');
    b.writeln('========================================');
    b.writeln('       $_pie');
    return b.toString();
  }
}
