// F1 · Caja / banco de la empresa (plano §5 tabla `cajas`:
// id, nombre_key, tipo, cuenta_id, saldo_cents, activa).
// El saldo se guarda en centavos enteros; nunca double.
class CajaF1 {
  const CajaF1({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.cuentaCodigo,
    required this.saldoCents,
    this.activa = true,
    this.nombreKey = '',
  });

  factory CajaF1.fromJson(Map<String, dynamic> json) => CajaF1(
        id: json['id'] as String? ?? '',
        nombre: json['nombre'] as String? ?? '',
        tipo: json['tipo'] as String? ?? 'efectivo',
        cuentaCodigo: json['cuenta_codigo'] as String? ?? '',
        saldoCents: json['saldo_cents'] as int? ?? 0,
        activa: json['activa'] as bool? ?? true,
        nombreKey: json['nombre_key'] as String? ?? '',
      );

  final String id;
  final String nombre;
  final String tipo; // 'efectivo' | 'banco'
  final String cuentaCodigo;
  final int saldoCents;
  final bool activa;
  final String nombreKey;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'nombre': nombre,
        'tipo': tipo,
        'cuenta_codigo': cuentaCodigo,
        'saldo_cents': saldoCents,
        'activa': activa,
        'nombre_key': nombreKey,
      };

  // Validacion pura antes de dar de alta. Devuelve claves de texto de UI.
  static List<String> validar({
    required String nombre,
    required String cuentaCodigo,
    required int saldoCents,
  }) {
    final errores = <String>[];
    if (nombre.trim().isEmpty) {
      errores.add('acct_f1_error_required');
    }
    if (cuentaCodigo.trim().isEmpty) {
      errores.add('acct_f1_error_account');
    }
    if (saldoCents < 0) {
      errores.add('acct_f1_error_negative');
    }
    return errores;
  }
}
