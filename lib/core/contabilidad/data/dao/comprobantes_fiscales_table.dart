import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/asientos_table.dart';

/// F2 · Comprobantes fiscales (NCF / e-CF) asociados a asientos
/// (plano seccion 5, tabla "comprobantes_fiscales").
class ComprobantesFiscalesTable extends Table {
  @override
  String get tableName => 'comprobantes_fiscales';

  IntColumn get id => integer().autoIncrement()();

  TextColumn get serie => text()();

  TextColumn get numero => text()();

  IntColumn get asientoId => integer().named('asiento_id').nullable()
      .references(AsientosTable, #id)();

  TextColumn get emisorRnc => text().named('emisor_rnc').nullable()();

  TextColumn get receptorRnc =>
      text().named('receptor_rnc').nullable()();

  TextColumn get tipo => text().nullable()();

  TextColumn get estado =>
      text().withDefault(const Constant('registrado'))();

  TextColumn get remoteId => text().named('remote_id').nullable()();

  IntColumn get dirty => integer().withDefault(const Constant(1))();

  IntColumn get syncVersion =>
      integer().named('sync_version').withDefault(const Constant(0))();

  TextColumn get creadoEn => text().named('creado_en')();

  TextColumn get actualizadoEn =>
      text().named('actualizado_en').nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {serie, numero},
      ];
}
