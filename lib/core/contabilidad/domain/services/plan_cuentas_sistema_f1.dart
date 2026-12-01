// F1 · Proteccion de cuentas de sistema (plano §9): las raices y el
// resultado del ejercicio no se renombran, mueven ni desactivan. Las hojas
// editables (ultimo nivel) no pertenecen a este conjunto.
class PlanCuentasSistemaF1 {
  const PlanCuentasSistemaF1._();

  /// Codigos del plano RD que pertenecen a la estructura de sistema.
  static const Set<String> codigosSistema = <String>{
    '1',
    '2',
    '3',
    '3.990',
    '4',
    '5',
    '6',
    '7',
  };

  static bool esSistema(String codigo) =>
      codigosSistema.contains(codigo.trim());
}
