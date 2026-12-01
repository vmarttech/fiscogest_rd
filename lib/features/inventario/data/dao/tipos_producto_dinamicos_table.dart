import 'package:drift/drift.dart';

/// Tipos de producto personalizados. Espeja la DDL legacy
/// `tipos_producto_dinamicos` (plano de inventario dinamico).
class TiposProductoDinamicos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text()();
  TextColumn get clave => text().unique()();
  TextColumn get descripcion => text().nullable()();
  BoolColumn get esSistema =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get activo =>
      boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text().nullable()();

  @override
  String get tableName => 'tipos_producto_dinamicos';
}
