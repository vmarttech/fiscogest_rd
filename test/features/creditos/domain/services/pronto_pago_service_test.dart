import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/cuenta_por_cobrar.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/cuota.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/plan_pago.dart';
import 'package:fiscogest_rd/features/creditos/domain/services/pronto_pago_service.dart';

Cuota _cuota(int numero, {bool pagada = false}) {
  return Cuota(
    numeroCuota: numero,
    fechaVencimiento: DateTime(2027, 1, 20 + numero),
    montoCapital: 1000,
    montoInteres: 100,
    montoTotal: 1100,
    saldoDespues: 0,
    pagada: pagada,
  );
}

CuentaPorCobrar _cuentaCon(List<Cuota> cuotas) {
  final plan = PlanPago(
    tasaInteresMensual: 0.05,
    numeroCuotas: cuotas.length,
    montoPorCuota: 1100,
    fechaPrimerVencimiento: DateTime(2027, 1, 21),
    cuotas: cuotas,
  );

  return CuentaPorCobrar(
    clienteId: 1,
    totalOriginal: 3300,
    fechaCreacion: DateTime(2026, 12, 20),
    fechaVencimiento: DateTime(2027, 1, 21),
    planPago: plan,
  );
}

void main() {
  group('ProntoPagoService.cuotasPendientes', () {
    test('ignora cuotas marcadas como pagadas', () {
      final cuenta = _cuentaCon([
        _cuota(1, pagada: true),
        _cuota(2),
        _cuota(3),
        _cuota(4),
      ]);

      final pendientes = ProntoPagoService.cuotasPendientes(cuenta);
      expect(pendientes.length, 3);
      expect(pendientes.map((q) => q.numeroCuota), [2, 3, 4]);
    });

    test('sin plan devuelve lista vacía', () {
      final cuenta = CuentaPorCobrar(
        clienteId: 1,
        totalOriginal: 0,
        fechaCreacion: DateTime(2026, 12, 20),
        fechaVencimiento: DateTime(2027, 1, 21),
      );

      expect(ProntoPagoService.cuotasPendientes(cuenta), isEmpty);
    });
  });

  group('ProntoPagoService.calcular', () {
    test('3 cuotas pendientes son elegibles con 0% de descuento', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(cuenta);

      expect(calc.elegible, isTrue);
      expect(calc.error, isNull);
      expect(calc.cuotasPendientes, 3);
      expect(calc.capitalPendiente, closeTo(3000, 0.01));
      expect(calc.interesPendiente, closeTo(300, 0.01));
      expect(calc.descuentoSobreInteres, 0);
      expect(calc.interesTrasDescuento, closeTo(300, 0.01));
      expect(calc.montoLiquidacion, closeTo(3300, 0.01));
    });

    test('descuento del 10% solo aplica sobre intereses, no sobre capital', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(
        cuenta,
        descuentoInteresPct: 10,
      );

      expect(calc.elegible, isTrue);
      expect(calc.capitalPendiente, closeTo(3000, 0.01));
      expect(calc.descuentoSobreInteres, closeTo(30, 0.01));
      expect(calc.interesTrasDescuento, closeTo(270, 0.01));
      expect(calc.montoLiquidacion, closeTo(3270, 0.01));
    });

    test('menos de 3 cuotas pendientes no es elegible', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2)]);
      final calc = ProntoPagoService.calcular(cuenta);

      expect(calc.elegible, isFalse);
      expect(calc.error, contains('al menos 3'));
    });

    test('sin cuotas pendientes no es elegible', () {
      final cuenta = CuentaPorCobrar(
        clienteId: 1,
        totalOriginal: 0,
        fechaCreacion: DateTime(2026, 12, 20),
        fechaVencimiento: DateTime(2027, 1, 21),
      );
      final calc = ProntoPagoService.calcular(cuenta);

      expect(calc.elegible, isFalse);
      expect(calc.error, contains('No hay cuotas pendientes'));
    });

    test('porcentaje mayor a 100 se limita a 100%', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(
        cuenta,
        descuentoInteresPct: 150,
      );

      expect(calc.descuentoInteresPct, 100);
      expect(calc.interesTrasDescuento, 0);
      expect(calc.montoLiquidacion, closeTo(3000, 0.01));
    });

    test('porcentaje negativo se trata como 0%', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(
        cuenta,
        descuentoInteresPct: -5,
      );

      expect(calc.descuentoInteresPct, 0);
      expect(calc.interesTrasDescuento, closeTo(300, 0.01));
    });
  });

  group('ProntoPagoService serializar y parsear', () {
    test('serializa campos financieros y fecha ISO', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(
        cuenta,
        descuentoInteresPct: 10,
      );
      final fecha = DateTime(2026, 12, 20, 15, 30);

      final linea = ProntoPagoService.serializarAcuerdo(
        calc: calc,
        fecha: fecha,
      );

      expect(linea, startsWith(ProntoPagoService.markerPrefix));
      expect(linea, contains('3000.00'));
      expect(linea, contains('300.00'));
      expect(linea, contains('10.00'));
      expect(linea, contains('3270.00'));
      expect(linea, contains(fecha.toIso8601String()));
    });

    test('reemplaza pipes de las notas para no romper el formato', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(cuenta);
      final linea = ProntoPagoService.serializarAcuerdo(
        calc: calc,
        fecha: DateTime(2026, 12, 20),
        notas: 'Aprobado|Urgente',
      );

      final acuerdo = ProntoPagoService.parsearAcuerdo(linea);
      expect(acuerdo, isNotNull);
      expect(acuerdo!.notas, 'Aprobado/Urgente');
    });

    test('parsea un acuerdo dentro de varias líneas de observaciones', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(
        cuenta,
        descuentoInteresPct: 10,
      );
      final linea = ProntoPagoService.serializarAcuerdo(
        calc: calc,
        fecha: DateTime(2026, 12, 20),
      );
      final observaciones = 'Nota anterior\n$linea\nNota final';

      final acuerdo = ProntoPagoService.parsearAcuerdo(observaciones);

      expect(acuerdo, isNotNull);
      expect(acuerdo!.capital, closeTo(3000, 0.01));
      expect(acuerdo.interes, closeTo(300, 0.01));
      expect(acuerdo.descuentoPct, closeTo(10, 0.01));
      expect(acuerdo.liquidacion, closeTo(3270, 0.01));
    });

    test('no parsea valores nulos, vacíos ni sin marcador', () {
      expect(ProntoPagoService.parsearAcuerdo(null), isNull);
      expect(ProntoPagoService.parsearAcuerdo(''), isNull);
      expect(
        ProntoPagoService.parsearAcuerdo('Sin acuerdo guardado'),
        isNull,
      );
    });
  });

  group('ProntoPagoService.quitarAcuerdo y mergeObservaciones', () {
    test('quita solo la línea del acuerdo y conserva el resto', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(cuenta);
      final linea = ProntoPagoService.serializarAcuerdo(
        calc: calc,
        fecha: DateTime(2026, 12, 20),
      );
      final observaciones = 'Nota inicial\n$linea\nNota final';

      final limpio = ProntoPagoService.quitarAcuerdo(observaciones);

      expect(limpio, contains('Nota inicial'));
      expect(limpio, contains('Nota final'));
      expect(limpio, isNot(contains(ProntoPagoService.markerPrefix)));
    });

    test('merge reemplaza un acuerdo anterior y conserva notas base', () {
      final cuenta = _cuentaCon([_cuota(1), _cuota(2), _cuota(3)]);
      final calc = ProntoPagoService.calcular(cuenta);
      final viejo = ProntoPagoService.serializarAcuerdo(
        calc: calc,
        fecha: DateTime(2026, 12, 1),
      );
      final nuevo = ProntoPagoService.serializarAcuerdo(
        calc: calc,
        fecha: DateTime(2026, 12, 20),
      );
      final actual = 'Cliente insistente\n$viejo';

      final fusionado = ProntoPagoService.mergeObservaciones(actual, nuevo);

      expect(fusionado, contains('Cliente insistente'));
      expect(fusionado, contains(nuevo));
      expect(fusionado.contains('2026-12-01'), isFalse);
    });
  });
}
