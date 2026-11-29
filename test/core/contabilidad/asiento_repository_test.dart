import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/data/repositories/asiento_repository_impl.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/asiento_contable.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/entities/linea_asiento.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/estado_asiento.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/enums/tipo_cuenta.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';

void main() {
  late AppDatabase db;
  late AsientoRepositoryImpl repository;
  late int cuentaDebe;
  late int cuentaHaber;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = AsientoRepositoryImpl(db);
    await db.customSelect('SELECT 1').get();

    cuentaDebe = await db
        .into(db.planCuentasTable)
        .insert(
          PlanCuentasTableCompanion.insert(
            codigo: 'TEST-1',
            nombre: 'Caja de prueba',
            tipo: TipoCuenta.activo,
            nivel: 1,
            permiteMovimiento: const Value(true),
          ),
        );
    cuentaHaber = await db
        .into(db.planCuentasTable)
        .insert(
          PlanCuentasTableCompanion.insert(
            codigo: 'TEST-2',
            nombre: 'Ingreso de prueba',
            tipo: TipoCuenta.ingreso,
            nivel: 1,
            permiteMovimiento: const Value(true),
          ),
        );
  });

  tearDown(() async => db.close());

  List<LineaAsiento> lineas({required bool reversa}) => [
    LineaAsiento(
      cuentaId: cuentaDebe,
      debeCents: reversa ? 0 : 12500,
      haberCents: reversa ? 12500 : 0,
    ),
    LineaAsiento(
      cuentaId: cuentaHaber,
      debeCents: reversa ? 12500 : 0,
      haberCents: reversa ? 0 : 12500,
    ),
  ];

  AsientoContable asiento({
    String numero = '',
    EstadoAsiento estado = EstadoAsiento.contabilizado,
  }) => AsientoContable(
    numeroAsiento: numero,
    fecha: DateTime(2026, 3, 4),
    concepto: 'Prueba de persistencia',
    estado: estado,
    creadoEn: DateTime(2026, 3, 4),
  );

  test('registro guarda cabecera y líneas balanceadas con número', () async {
    final guardado = await repository.registrar(
      asiento(),
      lineas(reversa: false),
    );

    expect(guardado.numeroAsiento, 'AS-000001');
    expect(guardado.lineas, hasLength(2));
    expect(guardado.esValido, isTrue);
  });

  test(
    'reversa y anulación original se confirman como una sola operación',
    () async {
      final original = await repository.registrar(
        asiento(),
        lineas(reversa: false),
      );

      final reversa = await repository.registrarReversa(
        asientoOriginalId: original.id,
        motivo: 'Corrección',
        reversa: asiento(),
        lineas: lineas(reversa: true),
      );

      expect(reversa.estado, EstadoAsiento.contabilizado);
      expect(reversa.lineas.first.debeCents, 0);
      expect(reversa.lineas.first.haberCents, 12500);
      expect(
        (await repository.obtenerPorId(original.id))?.estado,
        EstadoAsiento.anulado,
      );
      expect(await repository.listar(limite: 10), hasLength(2));

      await expectLater(
        repository.registrarReversa(
          asientoOriginalId: original.id,
          motivo: 'Segundo intento',
          reversa: asiento(),
          lineas: lineas(reversa: true),
        ),
        throwsA(isA<StateError>()),
      );
      expect(await repository.listar(limite: 10), hasLength(2));
    },
  );
}
