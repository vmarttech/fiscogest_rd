// F1 · P9 (contrapartida de plantilla cierra balance) y P10 (ITBIS 18% con
// redondeo al centavo). Motor puro, sin Drift ni Flutter UI.
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/models/plantilla_contrapartida_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/calculadora_itbis.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/propuesta_contrapartida_f1.dart';

void main() {
  const MotorPropuestaF1 motor = MotorPropuestaF1();

  group('P9 · la propuesta de contrapartida cierra balance', () {
    test(
      'cobro_suscripcion: Dr caja total; Cr ingreso base; Cr ITBIS por pagar',
      () {
        final propuesta = motor.proponer(
          plantilla: PlantillaContrapartidaF1.fromJson(const <String, dynamic>{
            'codigo': 'cobro_suscripcion',
            'nombre_key': 'acct_tpl_cobro_suscripcion',
            'evento': 'pago_suscripcion',
            'requiere_impuesto': true,
            'lineas': <Map<String, dynamic>>[
              <String, dynamic>{
                'lado': 'debe',
                'cuenta': '1.102',
                'regla': 'total',
              },
              <String, dynamic>{
                'lado': 'haber',
                'cuenta': '4.101',
                'regla': 'base',
              },
              <String, dynamic>{
                'lado': 'haber',
                'cuenta': '2.102',
                'regla': 'itbis',
                'tasa': 1800,
              },
            ],
          }),
          montoTotalCents: 11800,
        );

        expect(propuesta.cuadra, isTrue);
        expect(propuesta.totalDebe, 11800);
        expect(propuesta.totalHaber, 11800);
      },
    );

    test('pago_proveedor: Dr cuenta por pagar; Cr banco (ambos total)', () {
      final propuesta = motor.proponer(
        plantilla: PlantillaContrapartidaF1.fromJson(const <String, dynamic>{
          'codigo': 'pago_proveedor',
          'nombre_key': 'acct_tpl_pago_proveedor',
          'evento': 'pago_proveedor',
          'lineas': <Map<String, dynamic>>[
            <String, dynamic>{
              'lado': 'debe',
              'cuenta': '2.101',
              'regla': 'total',
            },
            <String, dynamic>{
              'lado': 'haber',
              'cuenta': '1.102',
              'regla': 'total',
            },
          ],
        }),
        montoTotalCents: 5900,
      );

      expect(propuesta.cuadra, isTrue);
      expect(propuesta.totalDebe, 5900);
      expect(propuesta.totalHaber, 5900);
    });

    test('gasto_operativo: Dr gasto base + Dr ITBIS; Cr banco total', () {
      final propuesta = motor.proponer(
        plantilla: PlantillaContrapartidaF1.fromJson(const <String, dynamic>{
          'codigo': 'gasto_operativo',
          'nombre_key': 'acct_tpl_gasto_operativo',
          'evento': 'gasto_operativo',
          'requiere_impuesto': true,
          'lineas': <Map<String, dynamic>>[
            <String, dynamic>{
              'lado': 'debe',
              'cuenta': '6.101',
              'regla': 'base',
            },
            <String, dynamic>{
              'lado': 'debe',
              'cuenta': '2.103',
              'regla': 'itbis',
            },
            <String, dynamic>{
              'lado': 'haber',
              'cuenta': '1.102',
              'regla': 'total',
            },
          ],
        }),
        montoTotalCents: 11800,
      );

      expect(propuesta.cuadra, isTrue);
      expect(propuesta.totalDebe, 11800);
      expect(propuesta.totalHaber, 11800);
    });

    test('retencion_isr: Dr gasto bruto; Cr banco neto; Cr ISR retenido', () {
      final propuesta = motor.proponer(
        plantilla: PlantillaContrapartidaF1.fromJson(const <String, dynamic>{
          'codigo': 'retencion_isr',
          'nombre_key': 'acct_tpl_retencion_isr',
          'evento': 'retencion_isr',
          'lineas': <Map<String, dynamic>>[
            <String, dynamic>{
              'lado': 'debe',
              'cuenta': '6.101',
              'regla': 'total',
            },
            <String, dynamic>{
              'lado': 'haber',
              'cuenta': '1.102',
              'regla': 'neto',
            },
            <String, dynamic>{
              'lado': 'haber',
              'cuenta': '2.104',
              'regla': 'isr',
            },
          ],
        }),
        montoTotalCents: 11800,
      );

      expect(propuesta.cuadra, isTrue);
      expect(propuesta.totalDebe, 11800);
      expect(propuesta.totalHaber, 11800);
    });
  });

  group('P10 · ITBIS 18% (1800 bps) redondeo al centavo', () {
    test('base 100.00 -> impuesto 18.00 (1800 centavos)', () {
      expect(
        CalculadoraItbis.calcularMonto(baseCents: 10000, tasaBps: 1800),
        1800,
      );
    });

    test('base 101.00 -> impuesto 18.18 (1818 centavos)', () {
      expect(
        CalculadoraItbis.calcularMonto(baseCents: 10100, tasaBps: 1800),
        1818,
      );
    });
  });
}
