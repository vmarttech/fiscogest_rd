import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';

abstract interface class TipoProductoDinamicoRepository {
  Future<List<TipoProductoDinamico>> obtenerTodos({bool soloActivos = false});
  Future<TipoProductoDinamico?> obtenerPorId(int id);
  Future<int> guardar(TipoProductoDinamico entidad);
  Future<void> actualizar(TipoProductoDinamico entidad);
  Future<void> alternarActivo(int id, bool activo);
}
