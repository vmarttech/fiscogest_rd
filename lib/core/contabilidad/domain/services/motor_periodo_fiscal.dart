import 'package:fiscogest_rd/core/contabilidad/domain/entities/periodo_fiscal.dart';

/// Lanzada cuando una operacion contable no puede aplicarse a un periodo.
/// El codigo estable (acct_error_*) lo traduce la capa de presentacion.
class PeriodoNoOperativoException implements Exception {

  PeriodoNoOperativoException(this.codigoPeriodo, this.mensajeClave);
  final String codigoPeriodo;
  final String mensajeClave;

  @override
  String toString() => 'Periodo $codigoPeriodo: $mensajeClave';
}

/// Validaciones de dominio sobre periodos fiscales.
/// No persiste ni muta la entidad: el cierre lo ejecuta IPeriodoFiscalRepository.
class MotorPeriodoFiscal {
  /// Lanza [PeriodoNoOperativoException] si el periodo esta cerrado o la
  /// fecha de la operacion queda fuera del rango del periodo.
  void verificaPuedeOperar(
    PeriodoFiscal periodo, {
    DateTime? fechaOperacion,
  }) {
    if (!periodo.permiteAsientos) {
      throw PeriodoNoOperativoException(
        periodo.codigo,
        'acct_error_period_closed',
      );
    }
    if (fechaOperacion != null && !periodo.contiene(fechaOperacion)) {
      throw PeriodoNoOperativoException(
        periodo.codigo,
        'acct_error_date_out_of_period',
      );
    }
  }

  /// Predicado puro: el periodo cumple rango y estado para ser cerrado.
  /// La comprobacion de asientos descuadrados corresponde al caso de uso
  /// de aplicacion, que tiene acceso a ambos repositorios.
  bool puedeCerrar(PeriodoFiscal periodo) {
    return periodo.permiteAsientos &&
        !periodo.fechaFin.isBefore(periodo.fechaInicio);
  }

  /// Codigo anual sugerido para el periodo civil de un pais, p. ej. DO-FY2026.
  static String codigoAnual(String paisCodigo, int anio) {
    return '${paisCodigo.toUpperCase()}-FY$anio';
  }

  /// Clave de periodo mensual YYYYMM a partir de una fecha.
  static String periodoDesdeFecha(DateTime fecha) {
    return '${fecha.year}${fecha.month.toString().padLeft(2, '0')}';
  }

  static int ejercicioDesdeFecha(DateTime fecha) => fecha.year;
}
