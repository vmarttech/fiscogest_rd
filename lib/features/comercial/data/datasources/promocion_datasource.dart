import 'package:drift/drift.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/promocion.dart';

class PromocionDatasource {
  PromocionDatasource(this._db);

  final AppDatabase _db;

  Future<String?> _negocioIdActual() async {
    final id = (await NegocioLocal.getId())?.trim();
    if (id == null || id.isEmpty) return null;
    return id;
  }

  static const List<String> _negociosLegados = [
    'a0000000-0000-4000-8000-000000000001',
    NegocioLocal.idPrueba,
  ];

  Future<void> _migrarLegadoAlNegocio(String nid) async {
    await _db.customUpdate(
      '''
      UPDATE promociones_comerciales
      SET negocio_id = ?
      WHERE COALESCE(negocio_id, '') = ''
         OR negocio_id IN (?, ?)
      ''',
      variables: [
        Variable.withString(nid),
        Variable.withString(_negociosLegados[0]),
        Variable.withString(_negociosLegados[1]),
      ],
    );

    for (final tabla in ['promocion_productos', 'promocion_categorias']) {
      await _db.customUpdate(
        '''
        UPDATE $tabla
        SET negocio_id = ?
        WHERE COALESCE(negocio_id, '') = ''
           OR negocio_id IN (?, ?)
           OR promocion_id IN (
              SELECT id FROM promociones_comerciales
              WHERE negocio_id = ?
           )
        ''',
        variables: [
          Variable.withString(nid),
          Variable.withString(_negociosLegados[0]),
          Variable.withString(_negociosLegados[1]),
          Variable.withString(nid),
        ],
      );
    }
  }

  static const String _columnas = '''
    id,
    nombre,
    descripcion,
    tipo,
    valor,
    fecha_inicio AS fechaInicio,
    fecha_fin AS fechaFin,
    activa,
    minimo_cantidad AS minimoCantidad,
    minimo_monto AS minimoMonto
  ''';

  Future<List<Map<String, dynamic>>> listarTodos({String? negocioId}) async {
    final nid = negocioId?.trim();
    final tieneFiltro = nid != null && nid.isNotEmpty;
    if (tieneFiltro) await _migrarLegadoAlNegocio(nid);
    final filas = await _db
        .customSelect(
          'SELECT $_columnas FROM promociones_comerciales '
          '${tieneFiltro ? 'WHERE negocio_id = ?' : ''} '
          'ORDER BY id DESC',
          variables: tieneFiltro ? [Variable.withString(nid)] : const [],
        )
        .get();
    return filas.map((fila) => fila.data).toList();
  }

  Future<List<Map<String, dynamic>>> listarActivas() async {
    final nid = await _negocioIdActual();
    final tieneNegocio = nid != null && nid.isNotEmpty;
    if (tieneNegocio) {
      await _migrarLegadoAlNegocio(nid);
    }

    final filas = await _db
        .customSelect(
          'SELECT $_columnas FROM promociones_comerciales '
          'WHERE activa = 1 '
          '${tieneNegocio ? 'AND negocio_id = ?' : ''} '
          'ORDER BY id DESC',
          variables: tieneNegocio ? [Variable.withString(nid)] : const [],
        )
        .get();
    return filas.map((fila) => fila.data).toList();
  }

  Future<Map<String, dynamic>?> buscarPorId(int id) async {
    final nid = await _negocioIdActual();
    if (nid == null) return null;
    await _migrarLegadoAlNegocio(nid);

    final filas = await _db
        .customSelect(
          'SELECT $_columnas FROM promociones_comerciales '
          'WHERE id = ? AND negocio_id = ? LIMIT 1',
          variables: [Variable.withInt(id), Variable.withString(nid)],
        )
        .get();
    return filas.isEmpty ? null : filas.first.data;
  }

  Future<List<int>> listarProductoIds(
    int promocionId, {
    String? negocioId,
  }) async {
    final nid = negocioId ?? await _negocioIdActual();
    final tieneNegocio = nid != null && nid.isNotEmpty;

    final filas = await _db
        .customSelect(
          'SELECT producto_id FROM promocion_productos '
          'WHERE promocion_id = ? '
          '${tieneNegocio ? 'AND negocio_id = ?' : ''} '
          'ORDER BY producto_id',
          variables: [
            Variable.withInt(promocionId),
            if (tieneNegocio) Variable.withString(nid),
          ],
        )
        .get();

    return filas
        .map((fila) => (fila.data['producto_id'] as num).toInt())
        .toList();
  }

  Future<List<int>> listarCategoriaIds(
    int promocionId, {
    String? negocioId,
  }) async {
    final nid = negocioId ?? await _negocioIdActual();
    final tieneNegocio = nid != null && nid.isNotEmpty;

    final filas = await _db
        .customSelect(
          'SELECT categoria_id FROM promocion_categorias '
          'WHERE promocion_id = ? '
          '${tieneNegocio ? 'AND negocio_id = ?' : ''} '
          'ORDER BY categoria_id',
          variables: [
            Variable.withInt(promocionId),
            if (tieneNegocio) Variable.withString(nid),
          ],
        )
        .get();

    return filas
        .map((fila) => (fila.data['categoria_id'] as num).toInt())
        .toList();
  }

  Future<void> _insertarRelaciones(
    int promocionId,
    Promocion entidad,
    String negocioId,
  ) async {
    for (final id in entidad.productoIds.toSet()) {
      await _db.customInsert(
        'INSERT OR IGNORE INTO promocion_productos '
        '(promocion_id, producto_id, negocio_id) VALUES (?, ?, ?)',
        variables: [
          Variable.withInt(promocionId),
          Variable.withInt(id),
          Variable.withString(negocioId),
        ],
      );
    }

    for (final id in entidad.categoriaIds.toSet()) {
      await _db.customInsert(
        'INSERT OR IGNORE INTO promocion_categorias '
        '(promocion_id, categoria_id, negocio_id) VALUES (?, ?, ?)',
        variables: [
          Variable.withInt(promocionId),
          Variable.withInt(id),
          Variable.withString(negocioId),
        ],
      );
    }
  }

  Future<void> _eliminarRelaciones(int id, String negocioId) async {
    await _db.customUpdate(
      'DELETE FROM promocion_productos WHERE promocion_id = ? AND negocio_id = ?',
      variables: [Variable.withInt(id), Variable.withString(negocioId)],
    );
    await _db.customUpdate(
      'DELETE FROM promocion_categorias WHERE promocion_id = ? AND negocio_id = ?',
      variables: [Variable.withInt(id), Variable.withString(negocioId)],
    );
  }

  Future<int> registrar(Promocion entidad) async {
    final nid = await _negocioIdActual();
    if (nid == null || nid.isEmpty) {
      throw StateError('No hay negocio activo para guardar la promoción.');
    }
    await _migrarLegadoAlNegocio(nid);

    return _db.transaction(() async {
      final id = await _db.customInsert(
        '''
        INSERT INTO promociones_comerciales (
          nombre, descripcion, tipo, valor, fecha_inicio, fecha_fin,
          activa, minimo_cantidad, minimo_monto, negocio_id
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        variables: [
          Variable.withString(entidad.nombre),
          Variable.withString(entidad.descripcion),
          Variable.withString(entidad.tipo),
          Variable.withReal(entidad.valor),
          Variable<String>(entidad.fechaInicio?.toIso8601String()),
          Variable<String>(entidad.fechaFin?.toIso8601String()),
          Variable.withInt(entidad.activa ? 1 : 0),
          Variable<int>(entidad.minimoCantidad),
          Variable<double>(entidad.minimoMonto),
          Variable.withString(nid),
        ],
      );

      await _insertarRelaciones(id, entidad, nid);
      return id;
    });
  }

  Future<bool> modificar(Promocion entidad) async {
    final nid = await _negocioIdActual();
    if (nid == null || nid.isEmpty) return false;
    await _migrarLegadoAlNegocio(nid);

    return _db.transaction(() async {
      final filas = await _db.customUpdate(
        '''
        UPDATE promociones_comerciales
        SET nombre = ?, descripcion = ?, tipo = ?, valor = ?,
            fecha_inicio = ?, fecha_fin = ?, activa = ?,
            minimo_cantidad = ?, minimo_monto = ?, negocio_id = ?
        WHERE id = ? AND negocio_id = ?
        ''',
        variables: [
          Variable.withString(entidad.nombre),
          Variable.withString(entidad.descripcion),
          Variable.withString(entidad.tipo),
          Variable.withReal(entidad.valor),
          Variable<String>(entidad.fechaInicio?.toIso8601String()),
          Variable<String>(entidad.fechaFin?.toIso8601String()),
          Variable.withInt(entidad.activa ? 1 : 0),
          Variable<int>(entidad.minimoCantidad),
          Variable<double>(entidad.minimoMonto),
          Variable.withString(nid),
          Variable.withInt(entidad.id),
          Variable.withString(nid),
        ],
      );

      if (filas == 0) return false;

      await _eliminarRelaciones(entidad.id, nid);
      await _insertarRelaciones(entidad.id, entidad, nid);
      return true;
    });
  }

  Future<void> eliminar(int id) async {
    final nid = await _negocioIdActual();
    if (nid == null || nid.isEmpty) return;
    await _migrarLegadoAlNegocio(nid);

    return _db.transaction(() async {
      await _eliminarRelaciones(id, nid);
      await _db.customUpdate(
        'DELETE FROM promociones_comerciales WHERE id = ? AND negocio_id = ?',
        variables: [Variable.withInt(id), Variable.withString(nid)],
      );
    });
  }
}
