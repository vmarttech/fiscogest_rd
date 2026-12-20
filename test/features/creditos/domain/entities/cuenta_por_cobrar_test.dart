import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/cuenta_por_cobrar.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/cuota.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/estado_credito.dart';
import 'package:fiscogest_rd/features/creditos/domain/entities/plan_pago.dart';

final _hoy = DateTime(2026, 12, 20);

Cuota _cuota(
  int numero, {
  DateTime? fecha,
  double montoTotal = 1000,
  bool pagada = false,
  double? saldoPendiente,
  double? moraPendiente,
}) {
  return Cuota(
    numeroCuota: numero,
    fechaVencimiento: fecha ?? DateTime(2027, 1, 1),
    montoCapital: montoTotal * 0.9,
    montoInteres: montoTotal * 0.1,
    montoTotal: montoTotal,
    saldoDespues: 0,
    pagada: pagada,
    saldoCuotaPendiente: saldoPendiente,
    moraPendiente: moraPendiente,
  );
}

CuentaPorCobrar _cuenta({
  List<Cuota>? cuotas,
  double abonoInicial = 1000,
  double moraCalculada = 0,
}) {
  return CuentaPorCobrar(
    clienteId: 1,
    totalOriginal: 5000,
    abonoInicial: abonoInicial,
    montoInteres: 500,
    fechaCreacion: _hoy,
    fechaVencimiento: cuotas?.first.fechaVencimiento ?? DateTime(2027, 1, 1),
    moraCalculada: moraCalculada,
    planPago: cuotas == null
        ? null
        : PlanPago(
            tasaInteresMensual: 0.05,
            numeroCuotas: cuotas.length,
            montoPorCuota: cuotas.first.montoTotal,
            fechaPrimerVencimiento: cuotas.first.fechaVencimiento,
            cuotas: cuotas,
          ),
  );
}

void main() {
  group('Saldos derivados', () {
    test('saldo financiado = venta − abono inicial, sin negativos', () {
      expect(_cuenta().saldoFinanciado, 4000);
      expect(
        _cuenta(abonoInicial: 6000).saldoFinanciado,
        0,
      );
    });

    test('total a pagar = saldo financiado + intereses', () {
      expect(_cuenta().totalAPagar, 4500);
    });

    test('saldo pendiente suma cuotas pendientes y mora calculada', () {
      final cuenta = _cuenta(
        cuotas: [_cuota(1, montoTotal: 1000), _cuota(2, montoTotal: 500)],
        moraCalculada: 25.5,
      );

      expect(cuenta.saldoCuotasPendiente, closeTo(1500, 0.01));
      expect(cuenta.saldoPendiente, closeTo(1525.5, 0.01));
    });

    test('cuotas pagadas no suman saldo pendiente', () {
      final cuenta = _cuenta(
        cuotas: [
          _cuota(1, pagada: true, saldoPendiente: 0),
          _cuota(2, montoTotal: 500),
        ],
      );

      expect(cuenta.saldoCuotasPendiente, closeTo(500, 0.01));
      expect(cuenta.estaPagada, isFalse);
    });

    test('cuenta sin saldo está pagada', () {
      final cuenta = _cuenta(
        cuotas: [_cuota(1, pagada: true, saldoPendiente: 0)],
      );

      expect(cuenta.estaPagada, isTrue);
      expect(cuenta.estadoActual(hoy: _hoy), EstadoCredito.pagado);
    });
  });

  group('Estado del crédito', () {
    test('cuota vencida marca la cuenta como vencida', () {
      final cuenta = _cuenta(
        cuotas: [_cuota(1, fecha: DateTime(2026, 12, 10))],
      );

      expect(cuenta.estadoActual(hoy: _hoy), EstadoCredito.vencido);
      expect(cuenta.diasVencido(_hoy), 10);
    });

    test('cuota dentro de 3 días está próxima a vencer', () {
      final cuenta = _cuenta(
        cuotas: [_cuota(1, fecha: DateTime(2026, 12, 22))],
      );

      expect(cuenta.estadoActual(hoy: _hoy), EstadoCredito.proximoAVencer);
    });

    test('cuota futura más allá de 3 días está al día', () {
      final cuenta = _cuenta(
        cuotas: [_cuota(1, fecha: DateTime(2026, 12, 31))],
      );

      expect(cuenta.estadoActual(hoy: _hoy), EstadoCredito.alDia);
    });

    test('próximo vencimiento es la cuota pendiente más cercana', () {
      final cuenta = _cuenta(
        cuotas: [
          _cuota(2, fecha: DateTime(2027, 1, 20)),
          _cuota(1, fecha: DateTime(2026, 12, 28)),
        ],
      );

      expect(
        cuenta.fechaProximoVencimiento,
        DateTime(2026, 12, 28),
      );
    });
  });

  group('Mora derivada', () {
    test('calcula mora de la cuota vencida sobre su saldo', () {
      final cuenta = _cuenta(
        cuotas: [
          _cuota(1, fecha: DateTime(2026, 12, 10), montoTotal: 1000),
          _cuota(2, fecha: DateTime(2026, 12, 31), montoTotal: 500),
        ],
      );

      expect(
        cuenta.moraEstimada(moraMensual: 0.05, hoy: _hoy),
        closeTo(16.67, 0.01),
      );
    });

    test('respeta la mora ya registrada en la cuota', () {
      final cuenta = _cuenta(
        cuotas: [
          _cuota(
            1,
            fecha: DateTime(2026, 12, 10),
            moraPendiente: 12.50,
          ),
        ],
      );

      expect(
        cuenta.moraEstimadaCuota(
          cuenta.planPago!.cuotas.first,
          moraMensual: 0.05,
          hoy: _hoy,
        ),
        12.50,
      );
    });

    test('cuota no vencida no genera mora', () {
      final cuenta = _cuenta(
        cuotas: [_cuota(1, fecha: DateTime(2026, 12, 31))],
      );

      expect(
        cuenta.moraEstimada(moraMensual: 0.05, hoy: _hoy),
        0,
      );
    });
  });
}
