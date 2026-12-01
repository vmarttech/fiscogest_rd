import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/contabilidad/data/dao/plan_cuentas_table.dart';

/// F2 · Cajas y bancos de la empresa (plano seccion 5, tabla "cajas").
/// Dinero en centavos enteros (INTEGER); nunca RealColumn/double.
class CajasContablesTable extends Table {
  @override
  String get tableName => 'cajas';

  IntColumn get id => integer().autoIncrement()();

  TextColumn get nombreKey => text().named('nombre_key')();

  TextColumn get nombreUsuario =>
      text().named('nombre_usuario').nullable()();

  TextColumn get tipo => text()();

  TextColumn get cuentaCodigo =>
      text().named('cuenta_codigo').nullable()();

  IntColumn get cuentaId => integer().named('cuenta_id').nullable()
      .references(PlanCuentasTable, #id)();

  IntColumn get saldoCents => integer()
      .named('saldo_cents')
      .withDefault(const Constant(0))();

  BoolColumn get activa => boolean().withDefault(const Constant(true))();

  TextColumn get remoteId => text().named('remote_id').nullable()();

  IntColumn get dirty => integer().withDefault(const Constant(1))();

  IntColumn get syncVersion =>
      integer().named('sync_version').withDefault(const Constant(0))();

  TextColumn get creadoEn => text().named('creado_en')();

  TextColumn get actualizadoEn =>
      text().named('actualizado_en').nullable()();
}
