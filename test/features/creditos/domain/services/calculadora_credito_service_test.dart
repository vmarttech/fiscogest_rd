import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/creditos/domain/services/calculadora_credito_service.dart';

void main() {
  group('CalculadoraCreditoService.calcularCuotaFija', () {
    test('capital inválido genera cuota 0', () {
      expect(
        CalculadoraCreditoService.calcularCuotaFija(
          capital: 0,
          tasaMensual: 0.05,
          numeroCuotas: 12,
        ),
        0,
      );
    });

    test('sin cuotas devuelve el capital', () {
      expect(
        CalculadoraCreditoService.calcularCuotaFija(
          capital: 1000,
          tasaMensual: 0.05,
          numeroCuotas: 0,
        ),
        1000,
      );
    });

    test('tasa 0 genera cuotas iguales sin intereses', () {
      expect(
        CalculadoraCreditoService.calcularCuotaFija(
          capital: 1000,
          tasaMensual: 0,
          numeroCuotas: 12,
        ),
        closeTo(1000 / 12, 0.001),
      );
    });

    test(
      'cuota francesa aproximada para 10,000 al 5% mensual en 12 cuotas',
      () {
        expect(
          CalculadoraCreditoService.calcularCuotaFija(
            capital: 10000,
            tasaMensual: 0.05,
            numeroCuotas: 12,
          ),
          closeTo(1128.25, 0.01),
        );
      },
    );
  });

  group('CalculadoraCreditoService.generarPlanPago', () {
    final fecha = DateTime(2026, 1, 20);

    test('genera la cantidad exacta de cuotas con fechas mensuales', () {
      final plan = CalculadoraCreditoService.generarPlanPago(
        capital: 10000,
        tasaMensual: 0.05,
        numeroCuotas: 12,
        fechaPrimerVencimiento: fecha,
      );

      expect(plan.cuotas.length, 12);
      expect(plan.cuotas.first.numeroCuota, 1);
      expect(plan.cuotas.last.numeroCuota, 12);
      expect(plan.cuotas.first.fechaVencimiento, DateTime(2026, 1, 20));
      expect(plan.cuotas[1].fechaVencimiento, DateTime(2026, 2, 20));
    });

    test('la última cuota liquida el saldo a cero', () {
      final plan = CalculadoraCreditoService.generarPlanPago(
        capital: 10000,
        tasaMensual: 0.05,
        numeroCuotas: 12,
        fechaPrimerVencimiento: fecha,
      );

      expect(plan.cuotas.last.saldoDespues, 0);
      expect(plan.totalIntereses, greaterThan(0));
      expect(
        CalculadoraCreditoService.calcularTotalIntereses(plan),
        plan.totalIntereses,
      );
    });

    test('tasa 0 genera cuotas sin interés y última cuota en cero', () {
      final plan = CalculadoraCreditoService.generarPlanPago(
        capital: 1000,
        tasaMensual: 0,
        numeroCuotas: 12,
        fechaPrimerVencimiento: fecha,
      );

      expect(plan.cuotas.every((cuota) => cuota.montoInteres == 0), isTrue);
      expect(plan.cuotas.last.saldoDespues, 0);
    });
  });

  group('CalculadoraCreditoService.calcularInteresSimple', () {
    test('30 días al 5% mensual sobre 10,000 = 500', () {
      expect(
        CalculadoraCreditoService.calcularInteresSimple(
          capital: 10000,
          tasaMensual: 0.05,
          plazoDias: 30,
        ),
        closeTo(500, 0.001),
      );
    });

    test('capital, tasa o plazo inválidos generan interés 0', () {
      expect(
        CalculadoraCreditoService.calcularInteresSimple(
          capital: 0,
          tasaMensual: 0.05,
          plazoDias: 30,
        ),
        0,
      );
      expect(
        CalculadoraCreditoService.calcularInteresSimple(
          capital: 10000,
          tasaMensual: 0,
          plazoDias: 30,
        ),
        0,
      );
      expect(
        CalculadoraCreditoService.calcularInteresSimple(
          capital: 10000,
          tasaMensual: 0.05,
          plazoDias: 0,
        ),
        0,
      );
    });
  });

  group('CalculadoraCreditoService.generarResumenCliente', () {
    final fecha = DateTime(2026, 1, 20);

    test('pago único usa interés simple de 30 días', () {
      final resumen = CalculadoraCreditoService.generarResumenCliente(
        totalVenta: 10000,
        abonoInicial: 2000,
        tasaMensual: 0.05,
        numeroCuotas: 1,
        fechaPrimerVencimiento: fecha,
      );

      expect(resumen.saldoFinanciado, 8000);
      expect(resumen.montoInteres, 400);
      expect(resumen.totalAPagar, 8400);
      expect(resumen.montoPorCuota, 8400);
      expect(resumen.cuotas, isEmpty);
    });

    test('crédito a cuotas conserva saldo financiado y genera intereses', () {
      final resumen = CalculadoraCreditoService.generarResumenCliente(
        totalVenta: 10000,
        abonoInicial: 2000,
        tasaMensual: 0.05,
        numeroCuotas: 12,
        fechaPrimerVencimiento: fecha,
      );

      expect(resumen.saldoFinanciado, 8000);
      expect(resumen.montoInteres, greaterThan(0));
      expect(resumen.totalAPagar, greaterThan(8000));
      expect(resumen.numeroCuotas, 12);
      expect(resumen.cuotas.length, 12);
    });

    test('abono mayor que la venta no genera saldo negativo', () {
      final resumen = CalculadoraCreditoService.generarResumenCliente(
        totalVenta: 5000,
        abonoInicial: 6000,
        tasaMensual: 0.05,
        numeroCuotas: 12,
        fechaPrimerVencimiento: fecha,
      );

      expect(resumen.saldoFinanciado, 0);
      expect(resumen.montoInteres, 0);
      expect(resumen.totalAPagar, 0);
    });
  });

  group('ResumenCreditoCliente', () {
    final resumen = ResumenCreditoCliente(
      totalVenta: 10000,
      abonoInicial: 2000,
      saldoFinanciado: 8000,
      montoInteres: 400,
      totalAPagar: 8400,
      numeroCuotas: 1,
      montoPorCuota: 8400,
      fechaPrimerVencimiento: DateTime(2026, 1, 20),
      cuotas: [],
    );

    test('incremento visible equivale al interés', () {
      expect(resumen.incrementoTotal, 400);
    });

    test('porcentaje interno de incremento sobre saldo financiado', () {
      expect(resumen.porcentajeIncremento, closeTo(0.05, 0.000001));
    });
  });
}
