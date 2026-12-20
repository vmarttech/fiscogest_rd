import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/features/almacenes/data/dao/stock_almacen_dao.dart';
import 'package:fiscogest_rd/features/inventario/data/datasources/drift_kardex_datasource.dart';
import 'package:fiscogest_rd/features/inventario/data/repositories/kardex_repository_impl.dart';
import 'package:fiscogest_rd/features/transferencias/data/services/transferencia_service.dart';

void main() {
  late AppDatabase db;
  late TransferenciaService service;
  late int origen;
  late int destino;
  late int producto;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = TransferenciaService(
      db,
      KardexRepositoryImpl(DriftKardexDatasource(db)),
    );
    origen = await db
        .into(db.almacenesTable)
        .insert(AlmacenesTableCompanion.insert(codigo: 'A', nombre: 'Origen'));
    destino = await db
        .into(db.almacenesTable)
        .insert(AlmacenesTableCompanion.insert(codigo: 'B', nombre: 'Destino'));
    producto = await db
        .into(db.productosTable)
        .insert(
          ProductosTableCompanion.insert(
            codigo: 'P',
            nombre: 'Producto',
            categoriaId: 1,
            marcaId: 1,
            unidadMedidaId: 1,
          ),
        );
    final stock = StockAlmacenDao(db);
    await stock.setCantidad(producto, origen, 10);
    await stock.setCantidad(producto, destino, 3);
  });

  tearDown(() => db.close());

  test('transfiere con una salida y una entrada vinculadas', () async {
    final transferencia = await service.registrar(
      origenId: origen,
      destinoId: destino,
      productoId: producto,
      cantidad: 4,
    );
    final stock = StockAlmacenDao(db);
    expect(await stock.cantidad(producto, origen), 6);
    expect(await stock.cantidad(producto, destino), 7);
    final movimientos = await db.select(db.kardexTable).get();
    expect(movimientos, hasLength(2));
    expect(movimientos.map((m) => m.documentoReferencia).toSet(), {
      'TRF-${transferencia.id}',
    });
    final salida = movimientos.singleWhere((m) => m.tipoMovimiento == 'salida');
    final entrada = movimientos.singleWhere(
      (m) => m.tipoMovimiento == 'entrada',
    );
    expect((salida.saldoAnterior, salida.saldoNuevo), (10, 6));
    expect((entrada.saldoAnterior, entrada.saldoNuevo), (3, 7));
  });

  test('stock insuficiente no genera movimientos ni transferencia', () async {
    await expectLater(
      service.registrar(
        origenId: origen,
        destinoId: destino,
        productoId: producto,
        cantidad: 11,
      ),
      throwsException,
    );
    expect(await db.select(db.kardexTable).get(), isEmpty);
    expect(await db.select(db.transferenciasTable).get(), isEmpty);
    expect(await StockAlmacenDao(db).cantidad(producto, origen), 10);
  });
}
