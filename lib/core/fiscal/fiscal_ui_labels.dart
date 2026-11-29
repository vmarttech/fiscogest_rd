import 'package:fiscogest_rd/core/contabilidad/domain/config/contabilidad_pais_config.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/config/plantilla_contrapartida.dart';

/// Textos del impuesto del país activo (DO→ITBIS, MX→IVA, PR→IVU).
/// Solo UI en flujos CON impuestos (no modo simplificado).
class FiscalUiLabels {
  FiscalUiLabels._();

  static String get impuesto =>
      ContabilidadPaisConfig.plantilla.etiquetaImpuesto;

  /// Etiqueta para formularios que permiten elegir país antes de guardar la
  /// configuración global activa.
  static String impuestoParaPais(String codigoPais) =>
      PlantillasContrapartida.porPais(codigoPais).etiquetaImpuesto;

  static String get impuestoOImpuesto => '$impuesto / Impuesto';

  static String get impuestoSlashImpuestoLower => '$impuesto / impuesto';

  static String baseEImpuesto(String baseFmt, String impFmt) =>
      'Base: $baseFmt · $impuesto: $impFmt';

  static String impuestoPct(String pctFmt) => '$impuesto ($pctFmt%)';

  static String get configTributaria => 'Configuración tributaria e $impuesto';

  static String get soloUnoDefaultCaja =>
      'Solo un $impuesto puede ser el de la caja';

  static String get noDesactivarDefault =>
      'No puedes desactivar el $impuesto predeterminado.';

  static String get noEliminarDefault =>
      'No puedes eliminar el $impuesto predeterminado. '
      'Marca otro como predeterminado primero.';

  static String nombreEjemplo(String pct) => '$impuesto $pct';

  static String codigoEjemplo(String pct) => '$impuesto-$pct';
}
