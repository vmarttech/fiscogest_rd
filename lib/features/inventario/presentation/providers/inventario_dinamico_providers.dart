import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fiscogest_rd/core/database/database_provider.dart';
import 'package:fiscogest_rd/features/inventario/data/repositories/atributo_producto_dinamico_repository_impl.dart';
import 'package:fiscogest_rd/features/inventario/data/repositories/tipo_producto_dinamico_repository_impl.dart';
import 'package:fiscogest_rd/features/inventario/data/repositories/valores_atributos_repository.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/repositories/atributo_producto_dinamico_repository.dart';
import 'package:fiscogest_rd/features/inventario/domain/repositories/tipo_producto_dinamico_repository.dart';

final tipoProductoDinamicoRepositoryProvider =
    Provider<TipoProductoDinamicoRepository>(
      (ref) => TipoProductoDinamicoRepositoryImpl(ref.watch(databaseProvider)),
    );

final tipoProductoDinamicoControllerProvider =
    AsyncNotifierProvider<
      TipoProductoDinamicoController,
      List<TipoProductoDinamico>
    >(TipoProductoDinamicoController.new);

class TipoProductoDinamicoController
    extends AsyncNotifier<List<TipoProductoDinamico>> {
  late TipoProductoDinamicoRepository _repo;

  @override
  Future<List<TipoProductoDinamico>> build() async {
    _repo = ref.watch(tipoProductoDinamicoRepositoryProvider);
    return _repo.obtenerTodos();
  }

  Future<void> guardar(TipoProductoDinamico entidad) async {
    await _ejecutar(() => _repo.guardar(entidad));
  }

  Future<void> actualizar(TipoProductoDinamico entidad) async {
    await _ejecutar(() => _repo.actualizar(entidad));
  }

  Future<void> alternarActivo(int id, bool activo) async {
    await _ejecutar(() => _repo.alternarActivo(id, activo));
  }

  Future<void> _ejecutar(Future<void> Function() action) async {
    final anterior = state.valueOrNull ?? const <TipoProductoDinamico>[];
    state = AsyncValue.data(anterior);
    try {
      await action();
      state = AsyncValue.data(await _repo.obtenerTodos());
    } catch (error) {
      state = AsyncValue.data(anterior);
      rethrow;
    }
  }
}

final atributoProductoDinamicoRepositoryProvider =
    Provider<AtributoProductoDinamicoRepository>(
      (ref) =>
          AtributoProductoDinamicoRepositoryImpl(ref.watch(databaseProvider)),
    );

final atributosPorTipoControllerProvider =
    AsyncNotifierProvider.family<
      AtributoProductoDinamicoController,
      List<AtributoProductoDinamico>,
      int
    >(AtributoProductoDinamicoController.new);

class AtributoProductoDinamicoController
    extends FamilyAsyncNotifier<List<AtributoProductoDinamico>, int> {
  late AtributoProductoDinamicoRepository _repo;

  @override
  Future<List<AtributoProductoDinamico>> build(int tipoId) async {
    _repo = ref.watch(atributoProductoDinamicoRepositoryProvider);
    return _repo.listarPorTipo(tipoId);
  }

  Future<void> guardar(AtributoProductoDinamico entidad) async {
    await _ejecutar(() => _repo.guardar(entidad));
  }

  Future<void> actualizar(AtributoProductoDinamico entidad) async {
    await _ejecutar(() => _repo.actualizar(entidad));
  }

  Future<void> alternarActivo(int id, bool activo) async {
    await _ejecutar(() => _repo.alternarActivo(id, activo));
  }

  Future<void> _ejecutar(Future<void> Function() action) async {
    final anterior = state.valueOrNull ?? const <AtributoProductoDinamico>[];
    state = AsyncValue.data(anterior);
    try {
      await action();
      state = AsyncValue.data(await _repo.listarPorTipo(arg));
    } catch (error) {
      state = AsyncValue.data(anterior);
      rethrow;
    }
  }
}

final valoresAtributosRepositoryProvider = Provider<ValoresAtributosRepository>(
  (ref) => ValoresAtributosRepository(ref.watch(databaseProvider)),
);
