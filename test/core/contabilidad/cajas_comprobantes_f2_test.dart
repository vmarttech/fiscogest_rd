import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/contabilidad/data/repositories/'
    'caja_contable_repository_impl.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';

void main() {
  late AppDatabase db;
  late CajaContableRepositoryImpl repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = CajaContableRepositoryImpl(db);
  });

  tearDown(() => db.close());

  test('F2 caja: agregar, listar y saldo en centavos enteros', () async {
    final id = await repo.agregar(
      nombreKey: 'acct_f1_caja_efectivo',
      tipo: 'efectivo',
      cuentaCodigo: '1.101',
      saldoCents: 0,
    );
    final lista = await repo.listar();
    expect(lista.length, 1);
    expect(lista.first.id, id);
    expect(lista.first.saldoCents, 0);
    final ok = await repo.actualizarSaldo(id, 150000);
    expect(ok, isTrue);
    final despues = await repo.listar();
    expect(despues.first.saldoCents, 150000);
  });

  test('F2 caja: alternar activa cambia el flag', () async {
    final id = await repo.agregar(
      nombreKey: 'acct_f1_caja_banco',
      tipo: 'banco',
      cuentaCodigo: '1.102',
    );
    final ok = await repo.alternarActiva(id);
    expect(ok, isTrue);
    final lista = await repo.listar();
    expect(lista.first.activa, isFalse);
  });

  test('F2 comprobante: serie y numero unicos por fila', () async {
    Future<int> insertar(String serie, String numero) {
      return db.into(db.comprobantesFiscalesTable).insert(
            ComprobantesFiscalesTableCompanion.insert(
              serie: serie,
              numero: numero,
              creadoEn: '2026-11-29T00:00:00.000',
            ),
          );
    }

    await insertar('B01', '0000001');
    expect(
      () => insertar('B01', '0000001'),
      throwsA(anything),
    );
  });
}
