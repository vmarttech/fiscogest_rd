// F1 · Proteccion de cuentas de sistema del plano RD (plano §9).
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/'
    'plan_cuentas_sistema_f1.dart';

void main() {
  group('Plano §9 · cuentas de sistema vs hojas editables', () {
    test('raices y resultado del ejercicio son de sistema', () {
      expect(PlanCuentasSistemaF1.esSistema('1'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('2'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('3'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('3.990'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('4'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('5'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('6'), isTrue);
      expect(PlanCuentasSistemaF1.esSistema('7'), isTrue);
    });

    test('hojas de ultimo nivel son editables (no sistema)', () {
      const hojas = <String>[
        '1.101',
        '1.102',
        '1.103',
        '1.104',
        '1.201',
        '2.101',
        '2.102',
        '2.103',
        '2.104',
        '2.201',
        '3.101',
        '3.901',
        '4.101',
        '4.102',
        '4.901',
        '6.101',
        '6.201',
        '6.301',
        '6.401',
        '6.901',
      ];
      for (final codigo in hojas) {
        expect(PlanCuentasSistemaF1.esSistema(codigo), isFalse, reason: codigo);
      }
    });

    test('espacios en blanco no cambian la clasificacion', () {
      expect(PlanCuentasSistemaF1.esSistema(' 4 '), isTrue);
      expect(PlanCuentasSistemaF1.esSistema(' 4.101 '), isFalse);
    });
  });
}
