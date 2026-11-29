// F1 · Carga de saldos de apertura (plano §7 plantilla `ajuste_apertura`,
// §14 prueba P11). Regla pura: el asiento de apertura debe cuadrar
// debe = haber antes de pasar a contabilidad corriente.
enum LadoSaldoF1 { debe, haber }

class LineaSaldoAperturaF1 {
  const LineaSaldoAperturaF1({
    required this.codigoCuenta,
    required this.lado,
    required this.centavos,
    this.nombre = '',
  });

  final String codigoCuenta;
  final LadoSaldoF1 lado;
  final int centavos;
  final String nombre;
}

class ResultadoValidacionF1 {
  const ResultadoValidacionF1({
    required this.esValido,
    required this.codigosError,
  });

  factory ResultadoValidacionF1.valido() => const ResultadoValidacionF1(
        esValido: true,
        codigosError: <String>[],
      );

  final bool esValido;
  final List<String> codigosError;
}

class ValidadorSaldoAperturaF1 {
  const ValidadorSaldoAperturaF1();

  /// P11: solo se acepta la apertura cuando no hay lineas invalidas y la
  /// suma debida iguala la suma acreedora.
  ResultadoValidacionF1 validar(List<LineaSaldoAperturaF1> lineas) {
    final errores = <String>[];
    var totalDebe = 0;
    var totalHaber = 0;

    if (lineas.isEmpty) {
      errores.add('acct_error_missing_line');
    }

    for (final linea in lineas) {
      if (linea.codigoCuenta.trim().isEmpty || linea.centavos <= 0) {
        errores.add('acct_error_missing_line');
        continue;
      }
      if (linea.lado == LadoSaldoF1.debe) {
        totalDebe += linea.centavos;
      } else {
        totalHaber += linea.centavos;
      }
    }

    if (totalDebe != totalHaber) {
      errores.add('acct_error_unbalanced');
    }

    return ResultadoValidacionF1(
      esValido: errores.isEmpty,
      codigosError: errores,
    );
  }
}

class BorradorSaldoAperturaF1 {
  const BorradorSaldoAperturaF1({
    required this.ejercicio,
    required this.fechaIso,
    required this.lineas,
  });

  static const ValidadorSaldoAperturaF1 _validador =
      ValidadorSaldoAperturaF1();

  final int ejercicio;
  final String fechaIso;
  final List<LineaSaldoAperturaF1> lineas;

  int get totalDebe => lineas
      .where((linea) => linea.lado == LadoSaldoF1.debe)
      .fold<int>(0, (acum, linea) => acum + linea.centavos);

  int get totalHaber => lineas
      .where((linea) => linea.lado == LadoSaldoF1.haber)
      .fold<int>(0, (acum, linea) => acum + linea.centavos);

  ResultadoValidacionF1 validar() => _validador.validar(lineas);
}
