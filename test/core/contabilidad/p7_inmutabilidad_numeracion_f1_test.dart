// F1 · P7 (plano §14): despues de contabilizar el asiento no es editable y
// la numeracion es continua sin huecos (AS-000001, AS-000002).
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/data/repositories/'
    'asiento_repository_impl.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/'
    'asiento_contable.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/linea_asiento.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/estado_asiento.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/tipo_cuenta.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';

void main() {
  group('P7 · inmutabilidad del estado contabilizado', () {
    test('contabilizado y anulado no son editables; borrador si', () {
      expect(EstadoAsiento.contabilizado.esEditable, isFalse);
      expect(EstadoAsiento.anulado.esEditable, isFalse);
      expect(EstadoAsiento.borrador.esEditable, isTrue);
      expect(EstadoAsiento.pendiente.esEditable, isTrue);
    });
  });

  group('P7 · numeracion continua del repositorio', () {
    late AppDatabase db;
    late AsientoRepositoryImpl repo;
    late int cuentaDebe;
    late int cuentaHaber;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = AsientoRepositoryImpl(db);
      cuentaDebe = await db
          .into(db.planCuentasTable)
          .insert(PlanCuentasTableCompanion.insert(
            codigo: 'P7-DEBE',
            nombre: 'Caja P7',
            tipo: TipoCuenta.activo,
            nivel: 1,
            permiteMovimiento: const Value(true),
          ));
      cuentaHaber = await db
          .into(db.planCuentasTable)
          .insert(PlanCuentasTableCompanion.insert(
            codigo: 'P7-HABER',
            nombre: 'Ingreso P7',
            tipo: TipoCuenta.ingreso,
            nivel: 1,
            permiteMovimiento: const Value(true),
          ));
    });

    tearDown(() async => db.close());

    List<LineaAsiento> lineas() => <LineaAsiento>[
          LineaAsiento(cuentaId: cuentaDebe, debeCents: 10000),
          LineaAsiento(cuentaId: cuentaHaber, haberCents: 10000),
        ];

    AsientoContable cabecera() => AsientoContable(
          numeroAsiento: '',
          fecha: DateTime(2026, 3, 4),
          concepto: 'P7 numeracion continua',
          estado: EstadoAsiento.contabilizado,
          creadoEn: DateTime(2026, 3, 4),
        );

    test('dos registros seguidos reciben AS-000001 y AS-000002', () async {
      final primero = await repo.registrar(cabecera(), lineas());
      final segundo = await repo.registrar(cabecera(), lineas());

      expect(primero.numeroAsiento, 'AS-000001');
      expect(segundo.numeroAsiento, 'AS-000002');
      expect(primero.esEditable, isFalse);
      expect(segundo.esEditable, isFalse);
      expect(primero.lineas, hasLength(2));
      expect(segundo.lineas, hasLength(2));
    });
  });
}
