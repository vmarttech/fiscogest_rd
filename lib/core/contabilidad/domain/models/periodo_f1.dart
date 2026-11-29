// F1 · Registro de un mes fiscal (plano §5 `periodos_fiscales`: ejercicio,
// periodo_yyyymm, estado, cerrado_por, cerrado_en). El estado y las reglas
// R4/R6 viven en ReglasPeriodoF1.
import 'package:fiscogest_rd/core/contabilidad/domain/services/reglas_periodo_f1.dart';

class PeriodoF1 {
  const PeriodoF1({
    required this.yyyymm,
    required this.estado,
    required this.ejercicio,
    this.motivo = '',
    this.cerradoPor = '',
    this.cerradoEnIso = '',
  });

  factory PeriodoF1.abierto(String yyyymm, int ejercicio) => PeriodoF1(
        yyyymm: yyyymm,
        estado: EstadoPeriodoF1.abierto,
        ejercicio: ejercicio,
      );

  factory PeriodoF1.fromJson(Map<String, dynamic> json) {
    final estadoRaw = json['estado'] as String? ?? 'abierto';
    EstadoPeriodoF1 estado = EstadoPeriodoF1.abierto;
    for (final valor in EstadoPeriodoF1.values) {
      if (valor.name == estadoRaw) {
        estado = valor;
      }
    }
    return PeriodoF1(
      yyyymm: json['yyyymm'] as String? ?? '',
      estado: estado,
      ejercicio: json['ejercicio'] as int? ?? 0,
      motivo: json['motivo'] as String? ?? '',
      cerradoPor: json['cerrado_por'] as String? ?? '',
      cerradoEnIso: json['cerrado_en'] as String? ?? '',
    );
  }

  final String yyyymm;
  final EstadoPeriodoF1 estado;
  final int ejercicio;
  final String motivo;
  final String cerradoPor;
  final String cerradoEnIso;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'yyyymm': yyyymm,
        'estado': estado.name,
        'ejercicio': ejercicio,
        'motivo': motivo,
        'cerrado_por': cerradoPor,
        'cerrado_en': cerradoEnIso,
      };
}
