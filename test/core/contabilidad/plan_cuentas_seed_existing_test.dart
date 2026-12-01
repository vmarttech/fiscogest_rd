import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/data/repositories/plan_cuentas_repository_impl.dart';
import 'package:fiscogest_rd/core/contabilidad/data/seed/plan_cuentas_rd_seed.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/plan_cuenta.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/tipo_cuenta.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';

void main() {
  late AppDatabase db;
  late PlanCuentasRepositoryImpl repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = PlanCuentasRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'completa costos y gastos sin colisionar con la raíz 5 existente',
    () async {
      Future<void> agregarRaiz(
        String codigo,
        String nombre,
        TipoCuenta tipo,
      ) async {
        final id = await repository.insertar(
          PlanCuenta(
            id: 0,
            codigo: codigo,
            nombre: nombre,
            tipo: tipo,
            nivel: 1,
            permiteMovimiento: false,
            activo: true,
            creadoEn: DateTime(2026),
          ),
        );
        expect(id, greaterThan(0));
      }

      // Simula una base previa que ya sembró la clase 5 como costos.
      await agregarRaiz('1', 'ACTIVO', TipoCuenta.activo);
      await agregarRaiz('2', 'PASIVO', TipoCuenta.pasivo);
      await agregarRaiz('4', 'INGRESOS', TipoCuenta.ingreso);
      await agregarRaiz('5', 'COSTOS', TipoCuenta.costo);

      await PlanCuentasRdSeed(repository).asegurarPlanMinimo();

      final raiz = await repository.obtenerPorCodigo('5');
      final raizGastos = await repository.obtenerPorCodigo('6');
      final cuentaGasto = await repository.obtenerPorCodigo('6.101');
      expect(raiz?.tipo, TipoCuenta.costo);
      expect(raizGastos?.tipo, TipoCuenta.gasto);
      expect(cuentaGasto, isNotNull);
      expect(cuentaGasto?.padreId, raizGastos?.id);
      expect(cuentaGasto?.tipo, TipoCuenta.gasto);
      expect(cuentaGasto?.permiteMovimiento, isTrue);
    },
  );
}
