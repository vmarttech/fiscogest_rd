import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';

/// Cola genérica de movimientos pendientes para sincronización por negocio.
///
/// No asume una tabla de negocio concre. Las entidades escriben aquí cuando
/// ocurre un `upsert` o `delete`; luego cada sincronizador consume su entidad,
/// ordena sus lotes y marca el evento solo cuando el remoto confirma.
class ColaMovimientosSync {
  ColaMovimientosSync(this._db);

  final AppDatabase _db;

  Future<void> encolar({
    required String negocioId,
    required String entidad,
    required int entidadId,
    required String accion,
    Map<String, Object?> payload = const {},
  }) async {
    final negocio = negocioId.trim();
    final entidadLimpia = entidad.trim();
    final accionLimpia = accion.trim();
    if (negocio.isEmpty || entidadLimpia.isEmpty || accionLimpia.isEmpty) {
      throw ArgumentError('negocioId, entidad y accion son obligatorios.');
    }

    final fecha = DateTime.now().toUtc().toIso8601String();
    final cuerpo = jsonEncode({
      'fecha': fecha,
      'negocioId': negocio,
      'entidad': entidadLimpia,
      'entidadId': entidadId,
      'accion': accionLimpia,
      'datos': payload,
    });

    await _db.transaction(() async {
      // Si el mismo registro se editó varias veces sin sincronizar, una sola
      // fila pendiente evita enviar revisiones intermedias.
      await _db.customStatement(
        '''
        DELETE FROM cola_sincronizacion
        WHERE negocio_id = ?
          AND entidad = ?
          AND entidad_id = ?
          AND accion = ?
          AND estado = 'pendiente'
        ''',
        [negocio, entidadLimpia, entidadId, accionLimpia],
      );
      await _db.customStatement(
        '''
        INSERT INTO cola_sincronizacion
          (fecha_creacion, negocio_id, entidad, entidad_id, accion, payload, estado)
        VALUES (?, ?, ?, ?, ?, ?, 'pendiente')
        ''',
        [fecha, negocio, entidadLimpia, entidadId, accionLimpia, cuerpo],
      );
    });
  }

  Future<List<Map<String, Object?>>> pendientes({
    required String negocioId,
    required String entidad,
    int limite = 100,
  }) async {
    final filas = await _db
        .customSelect(
          '''
          SELECT id,
                 fecha_creacion,
                 entidad,
                 entidad_id,
                 accion,
                 payload,
                 intentos
          FROM cola_sincronizacion
          WHERE negocio_id = ?
            AND entidad = ?
            AND estado = 'pendiente'
          ORDER BY datetime(fecha_creacion) ASC, id ASC
          LIMIT ?
          ''',
          variables: [
            Variable.withString(negocioId.trim()),
            Variable.withString(entidad.trim()),
            Variable.withInt(limite.clamp(1, 500)),
          ],
        )
        .get();
    return filas.map((fila) => fila.data).toList(growable: false);
  }

  Future<int> contarPendientes({
    required String negocioId,
    String? entidad,
  }) async {
    if (entidad == null || entidad.trim().isEmpty) {
      final fila = await _db
          .customSelect(
            '''
            SELECT COUNT(*) AS total
            FROM cola_sincronizacion
            WHERE negocio_id = ? AND estado = 'pendiente'
            ''',
            variables: [Variable.withString(negocioId.trim())],
          )
          .getSingleOrNull();
      return (fila?.data['total'] as int?) ?? 0;
    }

    final fila = await _db
        .customSelect(
          '''
          SELECT COUNT(*) AS total
          FROM cola_sincronizacion
          WHERE negocio_id = ? AND entidad = ? AND estado = 'pendiente'
          ''',
          variables: [
            Variable.withString(negocioId.trim()),
            Variable.withString(entidad.trim()),
          ],
        )
        .getSingleOrNull();
    return (fila?.data['total'] as int?) ?? 0;
  }

  Future<void> marcarCompleto(int eventoId) async {
    await _db.customStatement(
      '''
      UPDATE cola_sincronizacion
      SET estado = 'sincronizado', ultimo_error = NULL
      WHERE id = ?
      ''',
      [eventoId],
    );
  }

  Future<void> registrarFallo(int eventoId, String error) async {
    await _db.customStatement(
      '''
      UPDATE cola_sincronizacion
      SET intentos = intentos + 1,
          ultimo_error = ?
      WHERE id = ? AND estado = 'pendiente'
      ''',
      [error, eventoId],
    );
  }
}
