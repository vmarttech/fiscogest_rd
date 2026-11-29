// F1 · R4 (periodo cerrado/bloqueado) y R6 (numeracion continua), plano §14.
import 'package:flutter_test/flutter_test.dart';

import 'package:fiscogest_rd/core/contabilidad/domain/services/reglas_periodo_f1.dart';

void main() {
  const ReglasPeriodoF1 reglas = ReglasPeriodoF1();

  group('R4 · admision de asientos por estado de periodo', () {
    test('abierto admite cualquier asiento', () {
      expect(reglas.admiteAsiento(EstadoPeriodoF1.abierto), isTrue);
    });

    test('cerrado rechaza sin autorizacion senior', () {
      expect(reglas.admiteAsiento(EstadoPeriodoF1.cerrado), isFalse);
    });

    test('cerrado admite solo con autorizacion senior (reversa P8)', () {
      expect(
        reglas.admiteAsiento(EstadoPeriodoF1.cerrado, autorizadoPorSenior: true),
        isTrue,
      );
    });

    test('bloqueado nunca admite asientos', () {
      expect(reglas.admiteAsiento(EstadoPeriodoF1.bloqueado), isFalse);
      expect(
        reglas.admiteAsiento(EstadoPeriodoF1.bloqueado, autorizadoPorSenior: true),
        isFalse,
      );
    });
  });

  group('R6 · numeracion continua sin huecos', () {
    test('siguiente numero es ultimo + 1', () {
      expect(reglas.proximoNumeroContable(0), 1);
      expect(reglas.proximoNumeroContable(12), 13);
    });
  });
}
