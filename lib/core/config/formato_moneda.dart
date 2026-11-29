import 'package:fiscogest_rd/core/config/pais_operacion.dart';

/// Formato de montos según país de operación (reemplazo gradual de formatRd).
class FormatoMoneda {
  FormatoMoneda._();

  static String simbolo() => PaisOperacionConfig.simboloMoneda;

  /// Ej: RD$1,234.56 | MX$1,234.56 | US$1,234.56
  static String format(num monto, {int? decimales}) {
    final d = decimales ?? PaisOperacionConfig.perfil.decimales;
    final neg = monto < 0;
    final v = monto.abs().toDouble();
    final fixed = v.toStringAsFixed(d);
    final parts = fixed.split('.');
    final enteros = _miles(parts[0]);
    final frac = parts.length > 1 ? parts[1] : ''.padRight(d, '0');
    final cuerpo = d > 0 ? '$enteros.$frac' : enteros;
    final s = '${simbolo()}$cuerpo';
    return neg ? '-$s' : s;
  }

  static String _miles(String digits) {
    final buf = StringBuffer();
    final n = digits.length;
    for (var i = 0; i < n; i++) {
      if (i > 0 && (n - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return buf.toString();
  }
}

/// Alias de transición: mismo contrato que formatRd antiguo.
String formatMonto(num monto) => FormatoMoneda.format(monto);
