enum TipoRetencionIsr {
  honorariosPF,
  alquilerPF,
  serviciosPJ,
  dividendos,
  intereses,
  serviciosExterior,
}

class CalculadoraIsrRetenciones {
  static const int tasaRetencionGeneralBps = 1000; // 10% DGII

  static int calcularRetencion({
    required int baseCents,
    required TipoRetencionIsr tipo,
  }) {
    if (baseCents <= 0) return 0;
    return (baseCents * tasaRetencionGeneralBps + 5000) ~/ 10000;
  }

  static ({int baseCents, int retenidoCents, int tasaBps}) detalleRetencion({
    required int montoBrutoCents,
    required TipoRetencionIsr tipo,
  }) {
    final retenido = calcularRetencion(
      baseCents: montoBrutoCents,
      tipo: tipo,
    );
    return (
      baseCents: montoBrutoCents,
      retenidoCents: retenido,
      tasaBps: tasaRetencionGeneralBps,
    );
  }

  static bool esCreditoFiscalCompleto(TipoRetencionIsr tipo) =>
      tipo != TipoRetencionIsr.serviciosExterior;
}
