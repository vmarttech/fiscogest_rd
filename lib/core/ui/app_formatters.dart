import 'package:intl/intl.dart';
import 'package:fiscogest_rd/core/config/pais_operacion.dart';

/// Formato unificado de montos según país de operación.
/// Ejemplo DO: RD$1.234.50 · MX: MX$1.234.50 · PR: US$1.234.50
final NumberFormat appRdFormat = NumberFormat('#,##0', 'de_DE');
final NumberFormat appEnteroFormat = NumberFormat('#,##0', 'es_DO');

String formatRd(num value) =>
    '${PaisOperacionConfig.simboloMoneda}${formatRdNumero(value)}';

/// Sin prefijo (campos de entrada, ejes de gráfico).
String formatRdNumero(num value) {
  final centavos = (value.abs() * 100).round();
  final entero = centavos ~/ 100;
  final decimal = (centavos % 100).toString().padLeft(2, '0');
  final signo = value < 0 ? '-' : '';
  return '$signo${appRdFormat.format(entero)}.$decimal';
}

String formatEntero(num value) => appEnteroFormat.format(value);
