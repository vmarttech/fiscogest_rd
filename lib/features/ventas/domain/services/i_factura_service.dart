import 'dart:typed_data';

import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';
import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';

abstract class IFacturaService {
  /// Texto del ticket. [empresa] = Configuración (cabecera / flags / pie).
  String generarTextoFactura(Venta venta, {ConfiguracionEntity? empresa});

  Future<Uint8List> generarPdfBytes(Venta venta, {ConfiguracionEntity? empresa});

  Future<void> imprimirFactura(Venta venta, {ConfiguracionEntity? empresa});

  Future<void> imprimirPdf(Venta venta, {ConfiguracionEntity? empresa});

  Future<String> exportarPDF(Venta venta, {ConfiguracionEntity? empresa});

  Future<void> enviarPorCorreo(
    Venta venta,
    String correoDestinatario, {
    ConfiguracionEntity? empresa,
  });
}
