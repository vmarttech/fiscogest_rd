import 'package:intl/intl.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/detalle_venta.dart';
import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';
import 'package:fiscogest_rd/core/ui/app_formatters.dart';
import 'package:fiscogest_rd/core/fiscal/fiscal_ui_labels.dart';

/// Recibo de texto (WhatsApp / redes). Datos fiscales desde Configuración.
String generarReciboDigital({
  required Venta venta,
  required ConfiguracionEntity? empresa,
  String? mensajeCierre,
}) {
  final buffer = StringBuffer();
  final nombreNegocio = (empresa?.nombreComercial.trim().isNotEmpty == true)
      ? empresa!.nombreComercial.trim()
      : (empresa?.razonSocial.trim().isNotEmpty == true
            ? empresa!.razonSocial.trim()
            : 'Nuestro negocio');

  final numero = (venta.numeroFactura?.trim().isNotEmpty == true)
      ? venta.numeroFactura!.trim()
      : venta.numeroCotizacion;

  final tipo = (venta.numeroFactura?.trim().isNotEmpty == true)
      ? 'Factura'
      : 'Consumo';

  final fechaStr = DateFormat('dd/MM/yyyy HH:mm').format(venta.fecha);
  final pie = (mensajeCierre != null && mensajeCierre.trim().isNotEmpty)
      ? mensajeCierre.trim()
      : ((empresa?.docPiePagina.trim().isNotEmpty == true)
            ? empresa!.docPiePagina.trim()
            : '¡Gracias por su preferencia!');

  buffer.writeln('🛍️ ¡Gracias por tu compra en $nombreNegocio!');
  if (empresa?.modoSimplificadoActivo != true &&
      empresa?.docMostrarRnc == true &&
      (empresa?.rnc.trim().isNotEmpty == true)) {
    buffer.writeln('RNC: ${empresa!.rnc.trim()}');
  }
  if (empresa?.docMostrarDireccion == true &&
      (empresa?.direccion.trim().isNotEmpty == true)) {
    buffer.writeln(empresa!.direccion.trim());
  }
  if (empresa?.docMostrarTelefono == true &&
      (empresa?.telefono.trim().isNotEmpty == true)) {
    buffer.writeln('Tel: ${empresa!.telefono.trim()}');
  }
  if (empresa?.docMostrarCorreo == true &&
      (empresa?.correo.trim().isNotEmpty == true)) {
    buffer.writeln(empresa!.correo.trim());
  }
  buffer.writeln('----------------------------------');
  buffer.writeln('Doc: #$numero ($tipo)');
  buffer.writeln('Fecha: $fechaStr');
  if (empresa?.docMostrarCliente != false &&
      venta.nombreCliente != null &&
      venta.nombreCliente!.trim().isNotEmpty) {
    buffer.writeln('Cliente: ${venta.nombreCliente!.trim()}');
  }
  buffer.writeln('----------------------------------');

  for (final DetalleVenta d in venta.detalles) {
    final nombre = (d.nombreProducto ?? 'Ítem').trim();
    final nombreCorto = nombre.length > 20
        ? '${nombre.substring(0, 17)}...'
        : nombre.padRight(20);
    final subtotal = d.subtotalLinea ?? d.subtotal;
    buffer.writeln('${d.cantidad}x $nombreCorto - ${formatRd(subtotal)}');
  }

  buffer.writeln('----------------------------------');

  if (venta.montoDescuento > 0.009) {
    buffer.writeln('Descuento: -${formatRd(venta.montoDescuento)}');
  }
  if (empresa?.docMostrarItbisDesglose != false && venta.itbis > 0.009) {
    buffer.writeln('${FiscalUiLabels.impuesto}: ${formatRd(venta.itbis)}');
  }
  if (venta.costoEnvio > 0.009) {
    buffer.writeln('Envío: ${formatRd(venta.costoEnvio)}');
  }

  buffer.writeln('TOTAL: ${formatRd(venta.montoTotal)}');
  buffer.writeln('Forma de Pago: ${venta.formaPago}');
  if (venta.efectivoRecibido != null) {
    buffer.writeln('Efectivo recibido: ${formatRd(venta.efectivoRecibido!)}');
    buffer.writeln('Cambio: ${formatRd(venta.cambio!)}');
  }
  buffer.writeln('----------------------------------');
  buffer.writeln(pie);

  return buffer.toString();
}
