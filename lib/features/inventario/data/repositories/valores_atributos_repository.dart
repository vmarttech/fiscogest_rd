import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';

/// Asignación de tipo y valores de atributos dinámicos para productos.
/// Todas las escrituras son locales; la sincronización remota queda para F2-2+.
class ValoresAtributosRepository {
  ValoresAtributosRepository(this._db);

  final AppDatabase _db;

  Future<int?> leerTipoProducto(int productoId) async {
    if (productoId <= 0) return null;
    final row = await (_db.select(
      _db.productoTipoDinamico,
    )..where((t) => t.productoId.equals(productoId))).getSingleOrNull();
    return row?.tipoId;
  }

  Future<void> asignarTipo(int productoId, int? tipoId) async {
    if (productoId <= 0) {
      throw ArgumentError('producto_dinamico_id_invalido');
    }
    await _db.transaction(() async {
      final actual = await (_db.select(
        _db.productoTipoDinamico,
      )..where((t) => t.productoId.equals(productoId))).getSingleOrNull();
      if (tipoId == null) {
        await (_db.delete(
          _db.productoAtributosDinamicos,
        )..where((t) => t.productoId.equals(productoId))).go();
        await (_db.delete(
          _db.productoTipoDinamico,
        )..where((t) => t.productoId.equals(productoId))).go();
        return;
      }
      if (tipoId <= 0) {
        throw ArgumentError('tipo_producto_dinamico_id_invalido');
      }
      final tipo = await (_db.select(
        _db.tiposProductoDinamicos,
      )..where((t) => t.id.equals(tipoId))).getSingleOrNull();
      if (tipo == null || !tipo.activo) {
        throw StateError('tipo_producto_dinamico_inactivo_o_inexistente');
      }
      if (actual?.tipoId != tipoId) {
        await (_db.delete(
          _db.productoAtributosDinamicos,
        )..where((t) => t.productoId.equals(productoId))).go();
      }
      await _db
          .into(_db.productoTipoDinamico)
          .insertOnConflictUpdate(
            ProductoTipoDinamicoCompanion(
              productoId: Value(productoId),
              tipoId: Value(tipoId),
              updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
            ),
          );
    });
  }

  /// Guarda la asociación y sus valores dentro de una sola transacción.
  /// Si se cambia de tipo, los atributos del tipo anterior se eliminan junto
  /// con la reasignación; si se quita el tipo, limpia todos sus valores.
  Future<void> guardarTipoYValores(
    int productoId,
    int? tipoId,
    Map<int, String> valores,
  ) async {
    if (productoId <= 0) {
      throw ArgumentError('producto_dinamico_id_invalido');
    }
    await _db.transaction(() async {
      final actual = await (_db.select(
        _db.productoTipoDinamico,
      )..where((t) => t.productoId.equals(productoId))).getSingleOrNull();

      if (tipoId == null) {
        await (_db.delete(
          _db.productoAtributosDinamicos,
        )..where((t) => t.productoId.equals(productoId))).go();
        await (_db.delete(
          _db.productoTipoDinamico,
        )..where((t) => t.productoId.equals(productoId))).go();
        return;
      }
      if (tipoId <= 0) {
        throw ArgumentError('tipo_producto_dinamico_id_invalido');
      }
      final tipo = await (_db.select(
        _db.tiposProductoDinamicos,
      )..where((t) => t.id.equals(tipoId))).getSingleOrNull();
      if (tipo == null || !tipo.activo) {
        throw StateError('tipo_producto_dinamico_inactivo_o_inexistente');
      }

      if (actual?.tipoId != tipoId) {
        await (_db.delete(
          _db.productoAtributosDinamicos,
        )..where((t) => t.productoId.equals(productoId))).go();
      }
      await _db
          .into(_db.productoTipoDinamico)
          .insertOnConflictUpdate(
            ProductoTipoDinamicoCompanion(
              productoId: Value(productoId),
              tipoId: Value(tipoId),
              updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
            ),
          );
      await _guardarValoresEnTransaccion(productoId, valores);
    });
    await _encolarProductoDinamico(productoId);
  }

  Future<Map<int, String>> leerValores(int productoId) async {
    if (productoId <= 0) return const {};
    final rows = await (_db.select(
      _db.productoAtributosDinamicos,
    )..where((t) => t.productoId.equals(productoId))).get();
    return {for (final row in rows) row.atributoId: row.valor ?? ''};
  }

  Future<void> guardarValores(int productoId, Map<int, String> valores) async {
    if (productoId <= 0) {
      throw ArgumentError('producto_dinamico_id_invalido');
    }
    await _db.transaction(
      () => _guardarValoresEnTransaccion(productoId, valores),
    );
    await _encolarProductoDinamico(productoId);
  }

  Future<void> _encolarProductoDinamico(int productoId) async {
    if (productoId <= 0) return;
    try {
      final negocioId = (await NegocioLocal.getId())?.trim();
      if (negocioId == null || negocioId.isEmpty) return;
      await ColaMovimientosSync(_db).encolar(
        negocioId: negocioId,
        entidad: 'producto_dinamico',
        entidadId: productoId,
        accion: 'upsert',
        payload: {'productoId': productoId},
      );
    } catch (_) {}
  }

  Future<void> _guardarValoresEnTransaccion(
    int productoId,
    Map<int, String> valores,
  ) async {
    final tipoRow = await (_db.select(
      _db.productoTipoDinamico,
    )..where((t) => t.productoId.equals(productoId))).getSingleOrNull();
    if (tipoRow == null) {
      throw StateError('producto_dinamico_tipo_no_asignado');
    }
    final tipo = await (_db.select(
      _db.tiposProductoDinamicos,
    )..where((t) => t.id.equals(tipoRow.tipoId))).getSingleOrNull();
    if (tipo == null || !tipo.activo) {
      throw StateError('tipo_producto_dinamico_inactivo_o_inexistente');
    }
    final atributos =
        await (_db.select(_db.atributosProductoDinamicos)..where(
              (t) => t.tipoId.equals(tipoRow.tipoId) & t.activo.equals(true),
            ))
            .get();
    final porId = {for (final atributo in atributos) atributo.id: atributo};
    for (final entry in valores.entries) {
      final atributo = porId[entry.key];
      if (atributo == null) {
        throw ArgumentError('atributo_dinamico_no_pertenece_al_producto');
      }
      _validarValor(atributo, entry.value);
    }
    for (final atributo in atributos.where((a) => a.requerido)) {
      if ((valores[atributo.id] ?? '').trim().isEmpty) {
        throw ArgumentError('atributo_dinamico_requerido:${atributo.clave}');
      }
    }

    // Solo reemplaza atributos activos. Los valores de atributos inactivos se
    // conservan para que desactivar un campo no destruya datos históricos.
    final idsActivos = atributos.map((atributo) => atributo.id).toList();
    if (idsActivos.isNotEmpty) {
      await (_db.delete(_db.productoAtributosDinamicos)..where(
            (t) =>
                t.productoId.equals(productoId) & t.atributoId.isIn(idsActivos),
          ))
          .go();
    }
    for (final entry in valores.entries) {
      final valor = entry.value.trim();
      if (valor.isEmpty) continue;
      await _db
          .into(_db.productoAtributosDinamicos)
          .insert(
            ProductoAtributosDinamicosCompanion.insert(
              productoId: productoId,
              atributoId: entry.key,
              valor: Value(valor),
            ),
          );
    }
  }

  void _validarValor(AtributosProductoDinamico atributo, String valor) {
    final normalized = valor.trim();
    if (normalized.isEmpty) {
      if (atributo.requerido) {
        throw ArgumentError('atributo_dinamico_requerido:${atributo.clave}');
      }
      return;
    }
    switch (atributo.tipoDato) {
      case AtributoProductoDinamico.numero:
        final valorNumerico = num.tryParse(normalized.replaceAll(',', '.'));
        if (valorNumerico == null || !valorNumerico.isFinite) {
          throw ArgumentError(
            'atributo_dinamico_numero_invalido:${atributo.clave}',
          );
        }
      case AtributoProductoDinamico.fecha:
        if (DateTime.tryParse(normalized) == null) {
          throw ArgumentError(
            'atributo_dinamico_fecha_invalida:${atributo.clave}',
          );
        }
      case AtributoProductoDinamico.booleano:
        if (!const {
          'true',
          'false',
          '1',
          '0',
          'si',
          'sí',
          'no',
        }.contains(normalized.toLowerCase())) {
          throw ArgumentError(
            'atributo_dinamico_booleano_invalido:${atributo.clave}',
          );
        }
      case AtributoProductoDinamico.opcionesTipo:
        final opciones = AtributoProductoDinamico(
          tipoId: atributo.tipoId,
          nombre: atributo.nombre,
          clave: atributo.clave,
          tipoDato: atributo.tipoDato,
          opcionesJson: atributo.opcionesJson,
        ).opciones;
        if (!opciones.contains(normalized)) {
          throw ArgumentError(
            'atributo_dinamico_opcion_invalida:${atributo.clave}',
          );
        }
      case AtributoProductoDinamico.texto:
        if (normalized.length > 2000) {
          throw ArgumentError(
            'atributo_dinamico_texto_demasiado_largo:${atributo.clave}',
          );
        }
        break;
      default:
        throw StateError('atributo_dinamico_tipo_dato_desconocido');
    }
  }
}
