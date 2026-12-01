import 'package:drift/drift.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/atributos_producto_dinamicos_table.dart';
import 'package:fiscogest_rd/features/inventario/data/dao/productos_table.dart';

/// Valores de atributo por producto.
/// Espeja `producto_atributos_dinamicos` (PK compuesta).
class ProductoAtributosDinamicos extends Table {
  IntColumn get productoId =>
      integer().references(ProductosTable, #id)();
  IntColumn get atributoId =>
      integer().references(AtributosProductoDinamicos, #id)();
  TextColumn get valor => text().nullable()();

  @override
  String get tableName => 'producto_atributos_dinamicos';

  @override
  Set<Column> get primaryKey => {productoId, atributoId};
}
