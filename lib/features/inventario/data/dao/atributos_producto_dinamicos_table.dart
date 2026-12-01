import 'package:drift/drift.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/tipos_producto_dinamicos_table.dart';

/// Atributos definidos por tipo de producto.
/// Espeja `atributos_producto_dinamicos`.
class AtributosProductoDinamicos extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get tipoId =>
      integer().references(TiposProductoDinamicos, #id)();
  TextColumn get nombre => text()();
  TextColumn get clave => text()();
  TextColumn get tipoDato =>
      text().withDefault(const Constant('texto'))();
  BoolColumn get requerido =>
      boolean().withDefault(const Constant(false))();
  TextColumn get opcionesJson => text().nullable()();
  IntColumn get orden => integer().withDefault(const Constant(0))();
  BoolColumn get activo =>
      boolean().withDefault(const Constant(true))();

  @override
  String get tableName => 'atributos_producto_dinamicos';

  @override
  List<Set<Column>> get uniqueKeys => [
        {tipoId, clave},
      ];
}
