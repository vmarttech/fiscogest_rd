/// F1 · Plantillas de contrapartida editables (plano §7).
///
/// Modelo puro Dart: sin Flutter ni Drift. La plantilla referencia las cuentas
/// por codigo del plan (1.102, 4.101, ...); nunca guarda nombres visibles.
/// Los textos de UI viven en el ARB bajo la clave [nombreKey].
class LineaPlantillaF1 {
  const LineaPlantillaF1({
    required this.lado,
    required this.codigoCuenta,
    required this.regla,
    this.tasaBps,
  });

  factory LineaPlantillaF1.fromJson(Map<String, dynamic> json) {
    final tasa = json['tasa'];
    return LineaPlantillaF1(
      lado: json['lado'] as String? ?? '',
      codigoCuenta: json['cuenta'] as String? ?? '',
      regla: json['regla'] as String? ?? '',
      tasaBps: tasa is num ? tasa.toInt() : null,
    );
  }

  /// 'debe' | 'haber'.
  final String lado;

  /// Codigo de la cuenta hoja en el plan (p. ej. '1.102').
  final String codigoCuenta;

  /// total | base | itbis | neto | isr | fijo.
  final String regla;

  /// Tasa en basis points cuando la regla lo exige (p. ej. itbis 1800).
  final int? tasaBps;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'lado': lado,
        'cuenta': codigoCuenta,
        'regla': regla,
        if (tasaBps != null) 'tasa': tasaBps,
      };
}

class PlantillaContrapartidaF1 {
  const PlantillaContrapartidaF1({
    required this.codigo,
    required this.nombreKey,
    required this.evento,
    required this.lineas,
    this.requiereImpuesto = false,
    this.activa = true,
    this.esApertura = false,
    this.esReverso = false,
  });

  factory PlantillaContrapartidaF1.fromJson(Map<String, dynamic> json) {
    final lineasRaw = json['lineas'];
    final lineas = <LineaPlantillaF1>[
      if (lineasRaw is List)
        for (final elemento in lineasRaw)
          if (elemento is Map<String, dynamic>)
            LineaPlantillaF1.fromJson(elemento),
    ];
    return PlantillaContrapartidaF1(
      codigo: json['codigo'] as String? ?? '',
      nombreKey: json['nombre_key'] as String? ?? '',
      evento: json['evento'] as String? ?? '',
      lineas: lineas,
      requiereImpuesto: json['requiere_impuesto'] as bool? ?? false,
      activa: json['activa'] as bool? ?? true,
      esApertura: json['apertura'] as bool? ?? false,
      esReverso: json['reverso'] as bool? ?? false,
    );
  }

  final String codigo;
  final String nombreKey;
  final String evento;
  final List<LineaPlantillaF1> lineas;
  final bool requiereImpuesto;
  final bool activa;
  final bool esApertura;
  final bool esReverso;

  List<String> get codigosCuenta =>
      lineas.map((linea) => linea.codigoCuenta).toList();
}
