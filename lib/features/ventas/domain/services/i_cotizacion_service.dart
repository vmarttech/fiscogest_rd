import 'dart:typed_data';

import 'package:fiscogest_rd/features/configuracion/domain/entities/configuracion_entity.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/venta.dart';

abstract class ICotizacionService {
  Future<Uint8List> generarPdfBytes(
    Venta cotizacion, {
    ConfiguracionEntity? empresa,
  });

  Future<String> generarImpresion(
    Venta cotizacion, {
    ConfiguracionEntity? empresa,
  });

  Future<String> exportarPDF(Venta cotizacion, {ConfiguracionEntity? empresa});

  Future<void> imprimirPdf(Venta cotizacion, {ConfiguracionEntity? empresa});

  Future<void> enviarPorCorreo(
    Venta cotizacion,
    String correoDestinatario, {
    ConfiguracionEntity? empresa,
  });
}
