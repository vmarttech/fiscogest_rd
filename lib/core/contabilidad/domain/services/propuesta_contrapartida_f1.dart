// F1 · Motor de propuesta de contrapartida (plano §6 firma
// `proponerContrapartida(plantilla, datos)` y §7 reglas por plantilla).
//
// Pure Dart: no toca Drift ni Flutter. La propuesta es editable antes de
// contabilizarse; el motor solo arma lineas con centavos enteros.
import 'package:fiscogest_rd/core/contabilidad/domain/models/plantilla_contrapartida_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/calculadora_isr_retenciones.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/calculadora_itbis.dart';

class LineaPropuestaF1 {
  const LineaPropuestaF1({
    required this.lado,
    required this.codigoCuenta,
    required this.debeCents,
    required this.haberCents,
    required this.regla,
  });

  final String lado;
  final String codigoCuenta;
  final int debeCents;
  final int haberCents;
  final String regla;
}

class PropuestaContrapartidaF1 {
  const PropuestaContrapartidaF1({
    required this.codigoPlantilla,
    required this.lineas,
  });

  final String codigoPlantilla;
  final List<LineaPropuestaF1> lineas;

  int get totalDebe =>
      lineas.fold<int>(0, (acum, linea) => acum + linea.debeCents);

  int get totalHaber =>
      lineas.fold<int>(0, (acum, linea) => acum + linea.haberCents);

  /// R1: la propuesta cierra balance antes de la edicion manual (P9).
  bool get cuadra => lineas.isNotEmpty && totalDebe == totalHaber;
}

class MotorPropuestaF1 {
  const MotorPropuestaF1();

  /// Arma la cara operativa de la plantilla a partir del monto bruto cobrado
  /// o pagado [montoTotalCents]. Las reglas existentes:
  ///
  /// - `total`: monto bruto completo.
  /// - `base`: monto antes de ITBIS (desglose del bruto).
  /// - `itbis`: ITBIS desglosado del bruto.
  /// - `isr`: retencion ISR sobre el bruto (10% general, RD).
  /// - `neto`: bruto menos retencion (cuenta bancaria del pago).
  /// - `fijo`: valor externo de [importesFijos] por codigo de cuenta.
  PropuestaContrapartidaF1 proponer({
    required PlantillaContrapartidaF1 plantilla,
    required int montoTotalCents,
    int tasaItbisBps = 1800,
    Map<String, int> importesFijos = const <String, int>{},
  }) {
    final desglose = CalculadoraItbis.desgloseDesdeBruto(
      brutoCents: montoTotalCents,
      tasaBps: tasaItbisBps,
    );
    final retencionIsr = CalculadoraIsrRetenciones.calcularRetencion(
      baseCents: montoTotalCents,
      tipo: TipoRetencionIsr.honorariosPF,
    );

    final lineas = <LineaPropuestaF1>[
      for (final linea in plantilla.lineas)
        LineaPropuestaF1(
          lado: linea.lado,
          codigoCuenta: linea.codigoCuenta,
          regla: linea.regla,
          debeCents: linea.lado == 'debe'
              ? _valor(linea, montoTotalCents, desglose.baseCents,
                  desglose.impuestoCents, retencionIsr, importesFijos)
              : 0,
          haberCents: linea.lado == 'haber'
              ? _valor(linea, montoTotalCents, desglose.baseCents,
                  desglose.impuestoCents, retencionIsr, importesFijos)
              : 0,
        ),
    ];

    return PropuestaContrapartidaF1(
      codigoPlantilla: plantilla.codigo,
      lineas: lineas,
    );
  }

  int _valor(
    LineaPlantillaF1 linea,
    int totalCents,
    int baseCents,
    int itbisCents,
    int isrCents,
    Map<String, int> fijos,
  ) {
    switch (linea.regla) {
      case 'total':
        return totalCents;
      case 'base':
        return baseCents;
      case 'itbis':
        return itbisCents;
      case 'isr':
        return isrCents;
      case 'neto':
        return totalCents - isrCents;
      case 'fijo':
        return fijos[linea.codigoCuenta] ?? fijos['fijo'] ?? 0;
      default:
        return 0;
    }
  }
}
