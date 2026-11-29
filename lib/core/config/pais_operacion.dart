import 'package:fiscogest_rd/core/contabilidad/domain/config/contabilidad_pais_config.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/config/plantilla_contrapartida.dart';
import 'package:fiscogest_rd/core/contabilidad/data/config/plantilla_json_loader.dart';

/// Perfil de operación por país (fase 1: DO, MX, PR).
/// Ampliar [PaisesOperacion.todos] y plantillas JSON al sumar países.
class PerfilPais {
  const PerfilPais({
    required this.codigo,
    required this.nombre,
    required this.monedaCodigo,
    required this.simboloMoneda,
    required this.locale,
    required this.decimales,
  });

  final String codigo; // DO | MX | PR
  final String nombre;
  final String monedaCodigo; // DOP | MXN | USD
  final String simboloMoneda; // RD$ | MX$ | US$
  final String locale; // es_DO | es_MX | en_US
  final int decimales;
}

class PaisesOperacion {
  PaisesOperacion._();

  static const doRd = PerfilPais(
    codigo: 'DO',
    nombre: 'República Dominicana',
    monedaCodigo: 'DOP',
    simboloMoneda: r'RD$',
    locale: 'es_DO',
    decimales: 2,
  );

  static const mx = PerfilPais(
    codigo: 'MX',
    nombre: 'México',
    monedaCodigo: 'MXN',
    simboloMoneda: r'MX$',
    locale: 'es_MX',
    decimales: 2,
  );

  static const pr = PerfilPais(
    codigo: 'PR',
    nombre: 'Puerto Rico',
    monedaCodigo: 'USD',
    simboloMoneda: r'US$',
    locale: 'es_PR',
    decimales: 2,
  );

  static const List<PerfilPais> todos = [doRd, mx, pr];

  static PerfilPais porCodigo(String codigo) {
    final c = codigo.trim().toUpperCase();
    for (final p in todos) {
      if (p.codigo == c) return p;
    }
    return doRd;
  }
}

/// Fuente única de país de la instalación.
/// Contabilidad, impuestos UI y moneda leen de aquí.
class PaisOperacionConfig {
  PaisOperacionConfig._();

  static PerfilPais _perfil = PaisesOperacion.doRd;

  static PerfilPais get perfil => _perfil;
  static String get codigo => _perfil.codigo;
  static String get monedaCodigo => _perfil.monedaCodigo;
  static String get simboloMoneda => _perfil.simboloMoneda;
  static String get locale => _perfil.locale;

  /// Impuesto del país (vía plantilla contable ya cargada).
  static String get etiquetaImpuesto =>
      ContabilidadPaisConfig.plantilla.etiquetaImpuesto;

  /// Cambia país: actualiza perfil + plantilla contable.
  /// [onAfter] puede resear plan de cuentas / tasas (UI o bootstrap).
  static Future<void> setPais(
    String codigo, {
    Future<void> Function(PerfilPais perfil)? onAfter,
  }) async {
    final p = PaisesOperacion.porCodigo(codigo);
    _perfil = p;

    ContabilidadPaisConfig.setPais(p.codigo);
    try {
      final plantilla = await PlantillaJsonLoader.cargar(p.codigo);
      ContabilidadPaisConfig.setPlantilla(plantilla);
    } catch (_) {
      ContabilidadPaisConfig.setPlantilla(
        PlantillasContrapartida.porPais(p.codigo),
      );
    }

    if (onAfter != null) await onAfter(p);
  }

  static void setPerfilForTests(PerfilPais p) {
    _perfil = p;
    ContabilidadPaisConfig.setPais(p.codigo);
  }

  static String codigoDesdeMoneda(String moneda) {
    switch (moneda.trim().toUpperCase()) {
      case 'MXN':
        return 'MX';
      case 'USD':
        return 'PR'; // fase 1
      case 'DOP':
      default:
        return 'DO';
    }
  }

  static String monedaDesdeCodigo(String codigo) =>
      PaisesOperacion.porCodigo(codigo).monedaCodigo;
}
