class KpiPeriodo {
  const KpiPeriodo({
    required this.ventas,
    required this.numFacturas,
    required this.ganancia,
    required this.ventasAnterior,
    required this.gananciaAnterior,
    this.gastos = 0,
    this.gastosAnterior = 0,
    this.baseVenta = 0,
    this.baseVentaAnterior = 0,
  });

  /// Total cobrado facturado (incluye ITBIS; para caja y ticket promedio).
  final double ventas;

  /// Base de venta sin ITBIS (subtotal − descuento global): denominador real
  /// de margen y de la ganancia bruta.
  final double baseVenta;
  final double baseVentaAnterior;

  final int numFacturas;
  final double ganancia;
  final double ventasAnterior;
  final double gananciaAnterior;
  final double gastos;
  final double gastosAnterior;

  double get _baseActual => baseVenta > 0 ? baseVenta : ventas;

  double get gananciaNeta => ganancia - gastos;
  double get ticketPromedio => numFacturas == 0 ? 0.0 : ventas / numFacturas;

  /// Margen bruta sobre la base gravada (sin ITBIS).
  double get margenPct =>
      _baseActual <= 0 ? 0.0 : (ganancia / _baseActual) * 100.0;

  double get margenNetoPct =>
      _baseActual <= 0 ? 0.0 : (gananciaNeta / _baseActual) * 100.0;

  double get deltaVentasPct {
    if (ventasAnterior <= 0) return ventas > 0 ? 100.0 : 0.0;
    return ((ventas - ventasAnterior) / ventasAnterior) * 100.0;
  }

  double get deltaGananciaPct {
    if (gananciaAnterior <= 0) return ganancia > 0 ? 100.0 : 0.0;
    return ((ganancia - gananciaAnterior) / gananciaAnterior) * 100.0;
  }

  double get deltaGastosPct {
    if (gastosAnterior <= 0) return gastos > 0 ? 100.0 : 0.0;
    return ((gastos - gastosAnterior) / gastosAnterior) * 100.0;
  }

  double get deltaGananciaNetaPct {
    final ant = gananciaAnterior - gastosAnterior;
    if (ant <= 0) return gananciaNeta > 0 ? 100.0 : 0.0;
    return ((gananciaNeta - ant) / ant) * 100.0;
  }

  static const empty = KpiPeriodo(
    ventas: 0,
    numFacturas: 0,
    ganancia: 0,
    ventasAnterior: 0,
    gananciaAnterior: 0,
    gastos: 0,
    gastosAnterior: 0,
    baseVenta: 0,
    baseVentaAnterior: 0,
  );
}

class SeriePunto {
  const SeriePunto(this.label, this.valor, {this.fecha, this.margenPct});
  final String label;
  final double valor;
  final DateTime? fecha;
  final double? margenPct;
}

class TopProducto {
  const TopProducto({
    required this.nombre,
    required this.cantidad,
    required this.monto,
    this.costo = 0,
  });
  final String nombre;
  final double cantidad;
  final double monto;
  final double costo;

  double get ganancia => monto - costo;
}

class DashboardSnapshot {
  const DashboardSnapshot({
    required this.hoy,
    required this.semana,
    required this.mes,
    required this.anio,
    required this.serie30Dias,
    required this.porFormaPago,
    required this.topProductos,
  });

  final KpiPeriodo hoy;
  final KpiPeriodo semana;
  final KpiPeriodo mes;
  final KpiPeriodo anio;
  final List<SeriePunto> serie30Dias;
  final Map<String, double> porFormaPago;
  final List<TopProducto> topProductos;

  static const empty = DashboardSnapshot(
    hoy: KpiPeriodo.empty,
    semana: KpiPeriodo.empty,
    mes: KpiPeriodo.empty,
    anio: KpiPeriodo.empty,
    serie30Dias: [],
    porFormaPago: {},
    topProductos: [],
  );
}

enum PeriodoDash { hoy, semana, mes, anio }
