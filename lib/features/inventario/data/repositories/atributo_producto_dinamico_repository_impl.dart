import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/repositories/atributo_producto_dinamico_repository.dart';

class AtributoProductoDinamicoRepositoryImpl
    implements AtributoProductoDinamicoRepository {
  AtributoProductoDinamicoRepositoryImpl(this._db);

  final AppDatabase _db;

  AtributoProductoDinamico _map(AtributosProductoDinamico row) =>
      AtributoProductoDinamico(
        id: row.id,
        tipoId: row.tipoId,
        nombre: row.nombre,
        clave: row.clave,
        tipoDato: row.tipoDato,
        requerido: row.requerido,
        opcionesJson: row.opcionesJson,
        orden: row.orden,
        activo: row.activo,
      );

  Future<void> _validar(AtributoProductoDinamico entidad) async {
    if (entidad.tipoId <= 0) {
      throw ArgumentError('atributo_producto_dinamico_tipo_requerido');
    }
    final tipo = await (_db.select(
      _db.tiposProductoDinamicos,
    )..where((t) => t.id.equals(entidad.tipoId))).getSingleOrNull();
    if (tipo == null || !tipo.activo) {
      throw StateError('atributo_producto_dinamico_tipo_invalido');
    }
    final nombre = entidad.nombre.trim();
    if (nombre.isEmpty || nombre.length > 100) {
      throw ArgumentError('atributo_producto_dinamico_nombre_invalido');
    }
    final clave = entidad.clave.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9][a-z0-9_-]{0,63}$').hasMatch(clave)) {
      throw ArgumentError('atributo_producto_dinamico_clave_invalida');
    }
    if (!AtributoProductoDinamico.tiposDato.contains(entidad.tipoDato)) {
      throw ArgumentError('atributo_producto_dinamico_tipo_dato_invalido');
    }
    if (entidad.orden < 0) {
      throw ArgumentError('atributo_producto_dinamico_orden_invalido');
    }
    if (entidad.tipoDato == AtributoProductoDinamico.opcionesTipo) {
      final opciones = _normalizarOpciones(entidad.opcionesJson);
      if (opciones == null || opciones.isEmpty) {
        throw ArgumentError('atributo_producto_dinamico_opciones_requeridas');
      }
    }
  }

  String? _normalizarOpciones(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      decoded = text.split(',');
    }
    if (decoded is! List) {
      throw ArgumentError('atributo_producto_dinamico_opciones_invalidas');
    }
    final opciones = decoded
        .map((value) => value.toString().trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (opciones.isEmpty) {
      throw ArgumentError('atributo_producto_dinamico_opciones_requeridas');
    }
    if (opciones.length != decoded.length) {
      throw ArgumentError('atributo_producto_dinamico_opciones_invalidas');
    }
    return jsonEncode(opciones);
  }

  Future<void> _validarClaveDisponible(
    String clave,
    int tipoId, {
    int? excluirId,
  }) async {
    final row =
        await (_db.select(_db.atributosProductoDinamicos)
              ..where((t) => t.tipoId.equals(tipoId) & t.clave.equals(clave)))
            .getSingleOrNull();
    if (row != null && row.id != excluirId) {
      throw StateError('atributo_producto_dinamico_clave_duplicada');
    }
  }

  @override
  Future<List<AtributoProductoDinamico>> listarPorTipo(
    int tipoId, {
    bool soloActivos = false,
  }) async {
    if (tipoId <= 0) return const [];
    final query = _db.select(_db.atributosProductoDinamicos)
      ..where((t) => t.tipoId.equals(tipoId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.orden),
        (t) => OrderingTerm.asc(t.id),
      ]);
    if (soloActivos) query.where((t) => t.activo.equals(true));
    return (await query.get()).map(_map).toList(growable: false);
  }

  @override
  Future<AtributoProductoDinamico?> obtenerPorId(int id) async {
    if (id <= 0) return null;
    final row = await (_db.select(
      _db.atributosProductoDinamicos,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _map(row);
  }

  @override
  Future<int> guardar(AtributoProductoDinamico entidad) async {
    await _validar(entidad);
    final clave = entidad.clave.trim().toLowerCase();
    await _validarClaveDisponible(clave, entidad.tipoId);
    final opciones = entidad.tipoDato == AtributoProductoDinamico.opcionesTipo
        ? _normalizarOpciones(entidad.opcionesJson)
        : null;
    final id = await _db
        .into(_db.atributosProductoDinamicos)
        .insert(
          AtributosProductoDinamicosCompanion.insert(
            tipoId: entidad.tipoId,
            nombre: entidad.nombre.trim(),
            clave: clave,
            tipoDato: Value(entidad.tipoDato),
            requerido: Value(entidad.requerido),
            opcionesJson: Value(opciones),
            orden: Value(entidad.orden),
            activo: Value(entidad.activo),
          ),
        );
    await _encolarAtributo(id);
    return id;
  }

  @override
  Future<void> actualizar(AtributoProductoDinamico entidad) async {
    final id = entidad.id;
    if (id == null || id <= 0) {
      throw ArgumentError('atributo_producto_dinamico_id_requerido');
    }
    final actual = await obtenerPorId(id);
    if (actual == null) {
      throw StateError('atributo_producto_dinamico_inexistente');
    }
    await _validar(entidad);
    final clave = entidad.clave.trim().toLowerCase();
    await _validarClaveDisponible(clave, entidad.tipoId, excluirId: id);
    if (actual.tipoId != entidad.tipoId ||
        actual.tipoDato != entidad.tipoDato) {
      final tieneValores =
          await (_db.selectOnly(_db.productoAtributosDinamicos)
                ..addColumns([_db.productoAtributosDinamicos.atributoId])
                ..where(_db.productoAtributosDinamicos.atributoId.equals(id))
                ..limit(1))
              .getSingleOrNull();
      if (tieneValores != null) {
        throw StateError('atributo_producto_dinamico_con_valores_no_migrable');
      }
    }
    final opciones = entidad.tipoDato == AtributoProductoDinamico.opcionesTipo
        ? _normalizarOpciones(entidad.opcionesJson)
        : null;
    await (_db.update(
      _db.atributosProductoDinamicos,
    )..where((t) => t.id.equals(id))).write(
      AtributosProductoDinamicosCompanion(
        tipoId: Value(entidad.tipoId),
        nombre: Value(entidad.nombre.trim()),
        clave: Value(clave),
        tipoDato: Value(entidad.tipoDato),
        requerido: Value(entidad.requerido),
        opcionesJson: Value(opciones),
        orden: Value(entidad.orden),
        activo: Value(entidad.activo),
      ),
    );
    await _encolarAtributo(id);
  }

  @override
  Future<void> alternarActivo(int id, bool activo) async {
    final existente = await obtenerPorId(id);
    if (existente == null) {
      throw StateError('atributo_producto_dinamico_inexistente');
    }
    await (_db.update(_db.atributosProductoDinamicos)
          ..where((t) => t.id.equals(id)))
        .write(AtributosProductoDinamicosCompanion(activo: Value(activo)));
    await _encolarAtributo(id);
  }

  Future<void> _encolarAtributo(int id) async {
    if (id <= 0) return;
    try {
      final negocioId = (await NegocioLocal.getId())?.trim();
      if (negocioId == null || negocioId.isEmpty) return;
      await ColaMovimientosSync(_db).encolar(
        negocioId: negocioId,
        entidad: 'atributo_producto_dinamico',
        entidadId: id,
        accion: 'upsert',
        payload: {'atributoId': id},
      );
    } catch (_) {}
  }
}
