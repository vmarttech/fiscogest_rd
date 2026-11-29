// F1 · P11: los saldos de apertura cuadran debe = haber antes de contabilizar.
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/saldo_apertura_f1.dart';

void main() {
  const ValidadorSaldoAperturaF1 validador = ValidadorSaldoAperturaF1();

  group('P11 · validacion del borrador de apertura', () {
    test('apertura balanceada (debe = haber) es valida', () {
      final resultado = validador.validar(const <LineaSaldoAperturaF1>[
        LineaSaldoAperturaF1(
          codigoCuenta: '1.101',
          lado: LadoSaldoF1.debe,
          centavos: 50000,
        ),
        LineaSaldoAperturaF1(
          codigoCuenta: '1.102',
          lado: LadoSaldoF1.debe,
          centavos: 200000,
        ),
        LineaSaldoAperturaF1(
          codigoCuenta: '2.101',
          lado: LadoSaldoF1.haber,
          centavos: 80000,
        ),
        LineaSaldoAperturaF1(
          codigoCuenta: '3.101',
          lado: LadoSaldoF1.haber,
          centavos: 170000,
        ),
      ]);

      expect(resultado.esValido, isTrue);
      expect(resultado.codigosError, isEmpty);
    });

    test('apertura desbalanceada rechazada con acct_error_unbalanced', () {
      final resultado = validador.validar(const <LineaSaldoAperturaF1>[
        LineaSaldoAperturaF1(
          codigoCuenta: '1.101',
          lado: LadoSaldoF1.debe,
          centavos: 50000,
        ),
        LineaSaldoAperturaF1(
          codigoCuenta: '2.101',
          lado: LadoSaldoF1.haber,
          centavos: 40000,
        ),
      ]);

      expect(resultado.esValido, isFalse);
      expect(resultado.codigosError, contains('acct_error_unbalanced'));
    });

    test('linea sin cuenta o sin monto -> acct_error_missing_line', () {
      final resultado = validador.validar(const <LineaSaldoAperturaF1>[
        LineaSaldoAperturaF1(
          codigoCuenta: '',
          lado: LadoSaldoF1.debe,
          centavos: 0,
        ),
      ]);

      expect(resultado.codigosError, contains('acct_error_missing_line'));
    });

    test('borrador vacio se rechaza antes de contabilizar', () {
      const borrador = BorradorSaldoAperturaF1(
        ejercicio: 2026,
        fechaIso: '2026-01-01',
        lineas: <LineaSaldoAperturaF1>[],
      );
      final resultado = borrador.validar();

      expect(resultado.esValido, isFalse);
      expect(resultado.codigosError, contains('acct_error_missing_line'));
    });
  });
}
