/// F2 · Entidad plena de caja contable persistida en Drift (tabla "cajas").
class CajaContable {
  const CajaContable({
    required this.id,
    required this.nombreKey,
    required this.tipo,
    this.nombreUsuario,
    this.cuentaCodigo,
    this.cuentaId,
    required this.saldoCents,
    required this.activa,
  });

  final int id;
  final String nombreKey;
  final String tipo;
  final String? nombreUsuario;
  final String? cuentaCodigo;
  final int? cuentaId;
  final int saldoCents;
  final bool activa;

  bool get esEfectivo => tipo == 'efectivo';
  bool get esBanco => tipo == 'banco';
}
