import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/creditos/domain/services/capacidad_pago_service.dart';

void main() {
  group('CapacidadPagoService', () {
    test('límite por defecto: 30% de 10,000.00 = 3,000.00', () {
      expect(
        CapacidadPagoService.limiteCuotaSugerido(ingresoMensual: 10000),
        3000,
      );
    });

    test('acepta el porcentaje como 30 en lugar de 0.30', () {
      expect(
        CapacidadPagoService.limiteCuotaSugerido(
          ingresoMensual: 10000,
          porcentaje: 30,
        ),
        3000,
      );
    });

    test('porcentaje 0 o negativo utiliza 30% por defecto', () {
      expect(
        CapacidadPagoService.limiteCuotaSugerido(
          ingresoMensual: 10000,
          porcentaje: 0,
        ),
        3000,
      );
      expect(
        CapacidadPagoService.limiteCuotaSugerido(
          ingresoMensual: 10000,
          porcentaje: -0.10,
        ),
        3000,
      );
    });

    test('ingreso inválido genera límite 0', () {
      expect(
        CapacidadPagoService.limiteCuotaSugerido(ingresoMensual: 0),
        0,
      );
      expect(
        CapacidadPagoService.limiteCuotaSugerido(ingresoMensual: -500),
        0,
      );
    });

    test('cuota igual al límite es aceptada', () {
      expect(
        CapacidadPagoService.cuotaDentroDelLimite(
          montoCuota: 3000,
          limiteCuotaMensual: 3000,
        ),
        isTrue,
      );
    });

    test('tolerancia máxima de 0.01 centavos en la cuota', () {
      expect(
        CapacidadPagoService.cuotaDentroDelLimite(
          montoCuota: 3000.01,
          limiteCuotaMensual: 3000,
        ),
        isTrue,
      );
      expect(
        CapacidadPagoService.cuotaDentroDelLimite(
          montoCuota: 3000.02,
          limiteCuotaMensual: 3000,
        ),
        isFalse,
      );
    });

    test('sin límite configurado no bloquea la cuota', () {
      expect(
        CapacidadPagoService.cuotaDentroDelLimite(
          montoCuota: 5000,
          limiteCuotaMensual: 0,
        ),
        isTrue,
      );
    });

    test('mensaje de rechazo incluye cuota, límite e ingreso', () {
      final mensaje = CapacidadPagoService.mensajeExcede(
        montoCuota: 3500,
        limiteCuotaMensual: 3000,
        ingresoMensual: 10000,
      );

      expect(mensaje, contains('3500.00'));
      expect(mensaje, contains('3000.00'));
      expect(mensaje, contains('10000.00'));
    });
  });
}
