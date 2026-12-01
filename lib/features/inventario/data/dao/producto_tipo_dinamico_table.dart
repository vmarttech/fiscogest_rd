import 'package:drift/drift.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/productos_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/tipos_producto_dinamicos_table.dart';

/// Asignacion de un tipo a un producto.
/// Espeja `producto_tipo_dinamico` (PK = producto_id, sin id propio).
class ProductoTipoDinamico extends Table {
  IntColumn get productoId =>
      integer().references(ProductosTable, #id)();
  IntColumn get tipoId =>
      integer().references(TiposProductoDinamicos, #id)();
  TextColumn get updatedAt => text().nullable()();

  @override
  String get tableName => 'producto_tipo_dinamico';

  @override
  Set<Column> get primaryKey => {productoId};
}
