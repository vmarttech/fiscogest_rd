import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';

abstract interface class AtributoProductoDinamicoRepository {
  Future<List<AtributoProductoDinamico>> listarPorTipo(
    int tipoId, {
    bool soloActivos = false,
  });
  Future<AtributoProductoDinamico?> obtenerPorId(int id);
  Future<int> guardar(AtributoProductoDinamico entidad);
  Future<void> actualizar(AtributoProductoDinamico entidad);
  Future<void> alternarActivo(int id, bool activo);
}
