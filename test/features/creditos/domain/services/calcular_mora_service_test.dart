import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/creditos/domain/services/calcular_mora_service.dart';

void main() {
  const service = CalcularMoraService();
  final hoy = DateTime(2026, 12, 20);

  group('CalcularMoraService', () {
    test('tasa diaria = mora mensual / 30', () {
      expect(service.tasaDiaria(0.05), closeTo(0.05 / 30, 0.000000000001));
      expect(service.tasaDiaria(0), 0);
      expect(service.tasaDiaria(-0.01), 0);
    });

    test('30 días al 5% mensual sobre 1,000.00 = 50.00', () {
      expect(
        service.montoMora(saldo: 1000, moraMensual: 0.05, dias: 30),
        50.00,
      );
    });

    test('15 días al 5% mensual sobre 1,000.00 = 25.00', () {
      expect(
        service.montoMora(saldo: 1000, moraMensual: 0.05, dias: 15),
        25.00,
      );
    });

    test('no genera mora sin saldo, sin tasa o sin días', () {
      expect(
        service.montoMora(saldo: 0, moraMensual: 0.05, dias: 30),
        0,
      );
      expect(
        service.montoMora(saldo: -100, moraMensual: 0.05, dias: 30),
        0,
      );
      expect(
        service.montoMora(saldo: 1000, moraMensual: 0, dias: 30),
        0,
      );
      expect(
        service.montoMora(saldo: 1000, moraMensual: 0.05, dias: 0),
        0,
      );
      expect(
        service.montoMora(saldo: 1000, moraMensual: 0.05, dias: -1),
        0,
      );
    });

    test('días vencidos solo cuenta fechas pasadas y no pagadas', () {
      expect(
        service.diasVencidos(DateTime(2026, 12, 10), hoy),
        10,
      );
      expect(
        service.diasVencidos(DateTime(2026, 12, 25), hoy),
        0,
      );
      expect(
        service.diasVencidos(
          DateTime(2026, 12, 10),
          hoy,
          pagada: true,
        ),
        0,
      );
    });
  });
}
