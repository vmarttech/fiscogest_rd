import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';

abstract class IProductoRepository {
  Future<List<Producto>> obtenerProductos();
  Future<Producto?> obtenerProductoPorId(int id);
  Future<Producto?> obtenerProductoPorCodigo(String codigo);

  Future<int> guardarProducto(
    Producto producto,
    int idUsuario, {
    bool encolar = true,
    bool empujarAhora = true,
  });

  Future<bool> actualizarProducto(
    Producto producto, {
    bool encolar = true,
    bool empujarAhora = true,
  });

  Future<bool> eliminarProducto(int id);

  Future<void> encolarFichaProducto(int productoId, {String origen = 'manual'});
  Future<void> empujarProductosPendientes();
}
