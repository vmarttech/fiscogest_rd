import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/repositories/tipo_producto_dinamico_repository.dart';

class TipoProductoDinamicoRepositoryImpl
    implements TipoProductoDinamicoRepository {
  TipoProductoDinamicoRepositoryImpl(this._db);

  final AppDatabase _db;

  TipoProductoDinamico _map(TiposProductoDinamico row) => TipoProductoDinamico(
    id: row.id,
    nombre: row.nombre,
    clave: row.clave,
    descripcion: row.descripcion,
    esSistema: row.esSistema,
    activo: row.activo,
    createdAt: row.createdAt,
  );

  String _nombreValido(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('tipo_producto_dinamico_nombre_requerido');
    }
    if (normalized.length > 100) {
      throw ArgumentError('tipo_producto_dinamico_nombre_demasiado_largo');
    }
    return normalized;
  }

  String _claveValida(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw ArgumentError('tipo_producto_dinamico_clave_requerida');
    }
    if (!RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$').hasMatch(normalized)) {
      throw ArgumentError('tipo_producto_dinamico_clave_invalida');
    }
    return normalized;
  }

  Future<void> _assertClaveDisponible(String clave, {int? excluirId}) async {
    final existente = await (_db.select(
      _db.tiposProductoDinamicos,
    )..where((t) => t.clave.equals(clave))).getSingleOrNull();
    if (existente != null && existente.id != excluirId) {
      throw StateError('tipo_producto_dinamico_clave_duplicada');
    }
  }

  @override
  Future<List<TipoProductoDinamico>> obtenerTodos({
    bool soloActivos = false,
  }) async {
    final query = _db.select(_db.tiposProductoDinamicos)
      ..orderBy([(t) => OrderingTerm.asc(t.nombre)]);
    if (soloActivos) query.where((t) => t.activo.equals(true));
    return (await query.get()).map(_map).toList(growable: false);
  }

  @override
  Future<TipoProductoDinamico?> obtenerPorId(int id) async {
    if (id <= 0) return null;
    final row = await (_db.select(
      _db.tiposProductoDinamicos,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _map(row);
  }

  @override
  Future<int> guardar(TipoProductoDinamico entidad) async {
    final nombre = _nombreValido(entidad.nombre);
    final clave = _claveValida(entidad.clave);
    await _assertClaveDisponible(clave);
    final id = await _db
        .into(_db.tiposProductoDinamicos)
        .insert(
          TiposProductoDinamicosCompanion.insert(
            nombre: nombre,
            clave: clave,
            descripcion: Value(_limpiarDescripcion(entidad.descripcion)),
            // Solo los tipos provistos por semilla pueden ser de sistema.
            esSistema: const Value(false),
            activo: Value(entidad.activo),
            createdAt: Value(
              entidad.createdAt ?? DateTime.now().toUtc().toIso8601String(),
            ),
          ),
        );
    await _encolarTipo(id);
    return id;
  }

  String? _limpiarDescripcion(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  @override
  Future<void> actualizar(TipoProductoDinamico entidad) async {
    final id = entidad.id;
    if (id == null || id <= 0) {
      throw ArgumentError('tipo_producto_dinamico_id_requerido');
    }
    final actual = await obtenerPorId(id);
    if (actual == null) {
      throw StateError('tipo_producto_dinamico_inexistente');
    }
    final nombre = _nombreValido(entidad.nombre);
    final clave = _claveValida(entidad.clave);
    if (actual.esSistema &&
        (nombre != actual.nombre || clave != actual.clave || !entidad.activo)) {
      throw StateError('tipo_producto_dinamico_sistema_protegido');
    }
    await _assertClaveDisponible(clave, excluirId: id);
    await (_db.update(
      _db.tiposProductoDinamicos,
    )..where((t) => t.id.equals(id))).write(
      TiposProductoDinamicosCompanion(
        nombre: Value(nombre),
        clave: Value(clave),
        descripcion: Value(_limpiarDescripcion(entidad.descripcion)),
        esSistema: Value(actual.esSistema),
        activo: Value(entidad.activo),
      ),
    );
    await _encolarTipo(id);
  }

  @override
  Future<void> alternarActivo(int id, bool activo) async {
    final actual = await obtenerPorId(id);
    if (actual == null) {
      throw StateError('tipo_producto_dinamico_inexistente');
    }
    if (actual.esSistema && !activo) {
      throw StateError('tipo_producto_dinamico_sistema_protegido');
    }
    await (_db.update(_db.tiposProductoDinamicos)
          ..where((t) => t.id.equals(id)))
        .write(TiposProductoDinamicosCompanion(activo: Value(activo)));
    await _encolarTipo(id);
  }

  Future<void> _encolarTipo(int id) async {
    if (id <= 0) return;
    try {
      final negocioId = (await NegocioLocal.getId())?.trim();
      if (negocioId == null || negocioId.isEmpty) return;
      await ColaMovimientosSync(_db).encolar(
        negocioId: negocioId,
        entidad: 'tipo_producto_dinamico',
        entidadId: id,
        accion: 'upsert',
        payload: {'tipoId': id},
      );
    } catch (_) {}
  }
}
