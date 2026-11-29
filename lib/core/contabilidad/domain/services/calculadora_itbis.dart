import 'package:fiscogest_rd/core/contabilidad/data/seed/tasas_impuesto_seed.dart';

class CalculadoraItbis {
  static int calcularMonto({
    required int baseCents,
    required int tasaBps,
  }) {
    if (baseCents <= 0 || tasaBps <= 0) return 0;
    return TasasImpuestoSeedCatalogo.montoCents(baseCents, tasaBps);
  }

  static ({int baseCents, int impuestoCents}) desgloseDesdeBruto({
    required int brutoCents,
    required int tasaBps,
  }) {
    if (brutoCents <= 0 || tasaBps <= 0) {
      return (baseCents: brutoCents, impuestoCents: 0);
    }
    final denominador = 10000 + tasaBps;
    final baseCents = (brutoCents * 10000 + denominador ~/ 2) ~/ denominador;
    final impuestoCents = brutoCents - baseCents;
    return (baseCents: baseCents, impuestoCents: impuestoCents);
  }

  static int tasaBpsPorCodigo(String codigo, String paisCodigo) {
    final tasas = TasasImpuestoSeedCatalogo.porPais(paisCodigo);
    TasaImpuestoSeed matchFor(TasaImpuestoSeed t) => t;
    final match = tasas.firstWhere(
      (TasaImpuestoSeed t) => t.codigo == codigo,
      orElse: () => tasas.firstWhere(
        (TasaImpuestoSeed t) => t.codigo == 'ITBIS_GEN',
      ),
    );
    return matchFor(match).tasaBps;
  }

  static int porcentajeABps(double porcentaje) => (porcentaje * 100).round();
  static double bpsAFraccion(int tasaBps) => tasaBps / 10000.0;
}
