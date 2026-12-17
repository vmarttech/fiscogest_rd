import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:fiscogest_rd/core/database/app_database.dart' show AppDatabase;
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:intl/intl.dart';
import 'package:fiscogest_rd/features/transferencias/domain/entities/transferencia.dart';

class ManifiestoConfigGlobal {
  const ManifiestoConfigGlobal(this.valores);
  final Map<String, Object?> valores;

  String s(String key, [String fallback = '']) {
    final v = valores[key];
    return v is String && v.trim().isNotEmpty ? v.trim() : fallback;
  }

  bool b(String key, [bool fallback = true]) {
    final v = valores[key];
    if (v is bool) return v;
    if (v is num) return v != 0;
    return fallback;
  }

  int i(String key, [int fallback = 6]) {
    final v = valores[key];
    return v is num ? v.toInt() : fallback;
  }
}

class ManifiestoCargaService {
  ManifiestoCargaService(this._db);
  final AppDatabase _db;

  Future<void> _encolar({
    required String entidad,
    required int entidadId,
    required String accion,
    required Map<String, Object?> payload,
  }) async {
    try {
      final negocioId = await NegocioLocal.getId();
      if (negocioId == null || negocioId.trim().isEmpty) return;
      await ColaMovimientosSync(_db).encolar(
        negocioId: negocioId.trim(),
        entidad: entidad,
        entidadId: entidadId,
        accion: accion,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Manifiesto cola $entidad #$entidadId: $e');
    }
  }

  Future<void> _encolarConfiguracion(Map<String, Object?> valores) async {
    String txt(String key) => (valores[key] as String? ?? '').trim();
    bool flag(String key, bool fallback) {
      final v = valores[key];
      if (v is bool) return v;
      if (v is num) return v != 0;
      return fallback;
    }

    int secuencia(String key) =>
        valores[key] is num ? (valores[key] as num).toInt() : 6;

    await _encolar(
      entidad: 'manifiesto_config',
      entidadId: 1,
      accion: 'upsert',
      payload: {
        'id_local': 1,
        'imprimir': flag('imprimir', true),
        'titulo': txt('titulo'),
        'subtitulo': txt('subtitulo'),
        'prefijo_numero': txt('prefijo_numero').isEmpty
            ? 'MNF'
            : txt('prefijo_numero'),
        'longitud_secuencia': secuencia('longitud_secuencia'),
        'tipo_operacion': txt('tipo_operacion').isEmpty
            ? 'TRASLADO_INTERNO'
            : txt('tipo_operacion'),
        'tipo_transporte': txt('tipo_transporte').isEmpty
            ? 'FLOTA_PROPIA'
            : txt('tipo_transporte'),
        'transportista': txt('transportista'),
        'rnc_transportista': txt('rnc_transportista'),
        'conductor': txt('conductor'),
        'conductor_documento': txt('conductor_documento'),
        'conductor_licencia': txt('conductor_licencia'),
        'conductor_telefono': txt('conductor_telefono'),
        'vehiculo': txt('vehiculo'),
        'placa': txt('placa'),
        'precinto': txt('precinto'),
        'mostrar_transporte': flag('mostrar_transporte', true),
        'mostrar_vehiculo': flag('mostrar_vehiculo', true),
        'mostrar_conductor': flag('mostrar_conductor', true),
        'mostrar_precinto': flag('mostrar_precinto', true),
        'mostrar_recepcion': flag('mostrar_recepcion', true),
        'mostrar_bultos_peso': flag('mostrar_bultos_peso', true),
        'mostrar_firmas': flag('mostrar_firmas', true),
        'mostrar_retorno': flag('mostrar_retorno', false),
        'observaciones': txt('observaciones'),
        'texto_precaucion': txt('texto_precaucion'),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  static const _columnas = [
    'imprimir',
    'titulo',
    'subtitulo',
    'prefijo_numero',
    'longitud_secuencia',
    'tipo_operacion',
    'tipo_transporte',
    'transportista',
    'rnc_transportista',
    'conductor',
    'conductor_documento',
    'conductor_licencia',
    'conductor_telefono',
    'vehiculo',
    'placa',
    'precinto',
    'mostrar_transporte',
    'mostrar_vehiculo',
    'mostrar_conductor',
    'mostrar_precinto',
    'mostrar_recepcion',
    'mostrar_bultos_peso',
    'mostrar_firmas',
    'mostrar_retorno',
    'observaciones',
    'texto_precaucion',
  ];

  Future<ManifiestoConfigGlobal> leerGlobal() async {
    final rows = await _db
        .customSelect('SELECT * FROM manifiesto_config_global WHERE id = 1')
        .get();
    if (rows.isEmpty) return const ManifiestoConfigGlobal({});
    final r = rows.first;
    return ManifiestoConfigGlobal({for (final k in _columnas) k: r.data[k]});
  }

  Future<void> guardarGlobal(Map<String, Object?> valores) async {
    await _db.customStatement(
      '''
      INSERT INTO manifiesto_config_global (
        id, imprimir, titulo, subtitulo, prefijo_numero, longitud_secuencia,
        tipo_operacion, tipo_transporte, transportista, rnc_transportista,
        conductor, conductor_documento, conductor_licencia, conductor_telefono,
        vehiculo, placa, precinto, mostrar_transporte, mostrar_vehiculo,
        mostrar_conductor, mostrar_precinto, mostrar_recepcion,
        mostrar_bultos_peso, mostrar_firmas, mostrar_retorno, observaciones,
        texto_precaucion, actualizado_en
      ) VALUES (1,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,CURRENT_TIMESTAMP)
      ON CONFLICT(id) DO UPDATE SET
        imprimir=excluded.imprimir, titulo=excluded.titulo,
        subtitulo=excluded.subtitulo, prefijo_numero=excluded.prefijo_numero,
        longitud_secuencia=excluded.longitud_secuencia,
        tipo_operacion=excluded.tipo_operacion,
        tipo_transporte=excluded.tipo_transporte,
        transportista=excluded.transportista,
        rnc_transportista=excluded.rnc_transportista,
        conductor=excluded.conductor,
        conductor_documento=excluded.conductor_documento,
        conductor_licencia=excluded.conductor_licencia,
        conductor_telefono=excluded.conductor_telefono,
        vehiculo=excluded.vehiculo, placa=excluded.placa,
        precinto=excluded.precinto,
        mostrar_transporte=excluded.mostrar_transporte,
        mostrar_vehiculo=excluded.mostrar_vehiculo,
        mostrar_conductor=excluded.mostrar_conductor,
        mostrar_precinto=excluded.mostrar_precinto,
        mostrar_recepcion=excluded.mostrar_recepcion,
        mostrar_bultos_peso=excluded.mostrar_bultos_peso,
        mostrar_firmas=excluded.mostrar_firmas,
        mostrar_retorno=excluded.mostrar_retorno,
        observaciones=excluded.observaciones,
        texto_precaucion=excluded.texto_precaucion,
        actualizado_en=CURRENT_TIMESTAMP
    ''',
      [
        valores['imprimir'] ?? 1,
        valores['titulo'] ?? '',
        valores['subtitulo'] ?? '',
        valores['prefijo_numero'] ?? 'MNF',
        valores['longitud_secuencia'] ?? 6,
        valores['tipo_operacion'] ?? 'TRASLADO_INTERNO',
        valores['tipo_transporte'] ?? 'FLOTA_PROPIA',
        valores['transportista'] ?? '',
        valores['rnc_transportista'] ?? '',
        valores['conductor'] ?? '',
        valores['conductor_documento'] ?? '',
        valores['conductor_licencia'] ?? '',
        valores['conductor_telefono'] ?? '',
        valores['vehiculo'] ?? '',
        valores['placa'] ?? '',
        valores['precinto'] ?? '',
        valores['mostrar_transporte'] ?? 1,
        valores['mostrar_vehiculo'] ?? 1,
        valores['mostrar_conductor'] ?? 1,
        valores['mostrar_precinto'] ?? 1,
        valores['mostrar_recepcion'] ?? 1,
        valores['mostrar_bultos_peso'] ?? 1,
        valores['mostrar_firmas'] ?? 1,
        valores['mostrar_retorno'] ?? 0,
        valores['observaciones'] ?? '',
        valores['texto_precaucion'] ?? '',
      ],
    );
    await _encolarConfiguracion(valores);
  }

  Future<String> siguienteNumero(String prefijo, int longitud) async {
    final year = DateTime.now().year;
    final rows = await _db
        .customSelect(
          'SELECT COUNT(*) AS n FROM manifiesto_cabeceras WHERE numero_manifiesto LIKE ?',
          variables: [Variable<String>('$prefijo-$year-%')],
        )
        .get();
    final n = (rows.isEmpty ? 0 : rows.first.read<int>('n')) + 1;
    final width = longitud.clamp(3, 8);
    return '$prefijo-$year-${n.toString().padLeft(width, '0')}';
  }

  Future<String> registrarDespacho({
    required Transferencia t,
    required Map<String, Object?> operacion,
  }) async {
    final id = t.id;
    if (id == null) {
      throw StateError('La transferencia no tiene id local.');
    }

    final existente = await _db
        .customSelect(
          'SELECT numero_manifiesto FROM manifiesto_cabeceras '
          'WHERE transferencia_id = ?',
          variables: [Variable<int>(id)],
        )
        .get();
    if (existente.isNotEmpty) {
      final numero = existente.first.read<String>('numero_manifiesto');
      await _encolarDespacho(id);
      return numero;
    }

    final cfg = await leerGlobal();
    final prefijo = cfg.s('prefijo_numero', 'MNF');
    final longitud = cfg.i('longitud_secuencia', 6);
    final ahora = DateTime.now();
    final fechaTexto = DateFormat('dd/MM/yyyy HH:mm').format(ahora);

    String texto(String key, String fallback) {
      final valor = operacion[key];
      final textoValor = valor is String ? valor.trim() : '';
      return textoValor.isEmpty ? fallback : textoValor;
    }

    final numero = await _db.transaction(() async {
      final numero = await siguienteNumero(prefijo, longitud);

      await _db.customStatement(
        '''
        INSERT INTO manifiesto_cabeceras (
          transferencia_id, numero_manifiesto, tipo_operacion, estado,
          tipo_transporte, empresa_transporte, rnc_transporte, conductor,
          documento_conductor, licencia_conductor, telefono_conductor,
          vehiculo, placa, precinto, fecha_salida_texto, fecha_salida_ts,
          documento_referencia, estado_parada, cantidad_recibida,
          cantidad_rechazada
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          numero,
          texto('tipo_operacion', cfg.s('tipo_operacion', 'TRASLADO_INTERNO')),
          'en_transito',
          texto('tipo_transporte', cfg.s('tipo_transporte', 'FLOTA_PROPIA')),
          texto('transportista', cfg.s('transportista')),
          texto('rnc_transportista', cfg.s('rnc_transportista')),
          texto('conductor', cfg.s('conductor')),
          texto('conductor_documento', cfg.s('conductor_documento')),
          texto('conductor_licencia', cfg.s('conductor_licencia')),
          texto('conductor_telefono', cfg.s('conductor_telefono')),
          texto('vehiculo', cfg.s('vehiculo')),
          texto('placa', cfg.s('placa')),
          texto('precinto', cfg.s('precinto')),
          fechaTexto,
          ahora.millisecondsSinceEpoch,
          texto('documento_referencia', ''),
          'en_transito',
          0,
          0,
        ],
      );

      await _db.customStatement(
        '''
        INSERT INTO manifiesto_detalles (
          transferencia_id, linea_orden, producto_id, codigo, descripcion,
          lote_serie, unidad_medida, cantidad_despachada, cantidad_recibida,
          cantidad_rechazada, bultos, peso_bruto_kg, volumen_m3,
          motivo_novedad, observacion
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          1,
          t.productoId,
          t.productoCodigo ?? '',
          (t.productoNombre?.trim().isNotEmpty ?? false)
              ? t.productoNombre!.trim()
              : 'Producto ${t.productoId}',
          '',
          'UND',
          t.cantidad,
          0,
          0,
          0,
          0,
          0,
          '',
          t.nota ?? '',
        ],
      );

      return numero;
    });
    await _encolarDespacho(id);
    return numero;
  }

  Future<String?> leerNumero(int transferenciaId) async {
    final rows = await _db
        .customSelect(
          'SELECT numero_manifiesto FROM manifiesto_cabeceras '
          'WHERE transferencia_id = ?',
          variables: [Variable<int>(transferenciaId)],
        )
        .get();
    if (rows.isEmpty) return null;
    return rows.first.read<String>('numero_manifiesto');
  }

  Future<void> _encolarDespacho(int transferenciaId) async {
    final cabeceras = await _db
        .customSelect(
          'SELECT * FROM manifiesto_cabeceras WHERE transferencia_id = ?',
          variables: [Variable<int>(transferenciaId)],
        )
        .get();
    if (cabeceras.isEmpty) return;

    final cabecera = cabeceras.first.data;
    await _encolar(
      entidad: 'manifiesto_cabecera',
      entidadId: (cabecera['id'] as num).toInt(),
      accion: 'upsert',
      payload: _payloadCabecera(cabecera),
    );

    final detalles = await _db
        .customSelect(
          'SELECT * FROM manifiesto_detalles '
          'WHERE transferencia_id = ? ORDER BY linea_orden ASC, id ASC',
          variables: [Variable<int>(transferenciaId)],
        )
        .get();
    for (final fila in detalles) {
      final detalle = fila.data;
      await _encolar(
        entidad: 'manifiesto_detalle',
        entidadId: (detalle['id'] as num).toInt(),
        accion: 'upsert',
        payload: _payloadDetalle(detalle),
      );
    }
  }

  Map<String, Object?> _payloadCabecera(Map<String, Object?> r) {
    String texto(String key) => (r[key]?.toString().trim() ?? '');
    num cantidad(String key) => r[key] is num ? (r[key] as num).toDouble() : 0;

    return {
      'id_local': r['id'],
      'transferencia_id_local': r['transferencia_id'],
      'numero_manifiesto': texto('numero_manifiesto'),
      'tipo_operacion': texto('tipo_operacion'),
      'estado': texto('estado'),
      'tipo_transporte': texto('tipo_transporte'),
      'empresa_transporte': texto('empresa_transporte'),
      'rnc_transporte': texto('rnc_transporte'),
      'conductor': texto('conductor'),
      'documento_conductor': texto('documento_conductor'),
      'licencia_conductor': texto('licencia_conductor'),
      'telefono_conductor': texto('telefono_conductor'),
      'vehiculo': texto('vehiculo'),
      'placa': texto('placa'),
      'precinto': texto('precinto'),
      'fecha_programada_texto': texto('fecha_programada_texto'),
      'fecha_salida_texto': texto('fecha_salida_texto'),
      'fecha_cierre_texto': texto('fecha_cierre_texto'),
      'fecha_programada_ts': r['fecha_programada_ts'],
      'fecha_salida_ts': r['fecha_salida_ts'],
      'fecha_cierre_ts': r['fecha_cierre_ts'],
      'direccion_destino': texto('direccion_destino'),
      'documento_referencia': texto('documento_referencia'),
      'estado_parada': texto('estado_parada'),
      'hora_llegada_texto': texto('hora_llegada_texto'),
      'hora_salida_texto': texto('hora_salida_texto'),
      'cantidad_recibida': cantidad('cantidad_recibida'),
      'cantidad_rechazada': cantidad('cantidad_rechazada'),
      'motivo_novedad': texto('motivo_novedad'),
      'observacion_recepcion': texto('observacion_recepcion'),
      'recibido_por': texto('recibido_por'),
      'recibido_documento': texto('recibido_documento'),
      'creado_en': texto('creado_en'),
      'actualizado_en': texto('actualizado_en'),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Map<String, Object?> _payloadDetalle(Map<String, Object?> r) {
    String texto(String key) => (r[key]?.toString().trim() ?? '');
    num cantidad(String key) => r[key] is num ? (r[key] as num).toDouble() : 0;

    return {
      'id_local': r['id'],
      'transferencia_id_local': r['transferencia_id'],
      'linea_orden': r['linea_orden'] is num
          ? (r['linea_orden'] as num).toInt()
          : 1,
      'producto_id_local': r['producto_id'],
      'codigo': texto('codigo'),
      'descripcion': texto('descripcion'),
      'lote_serie': texto('lote_serie'),
      'unidad_medida': texto('unidad_medida').isEmpty
          ? 'UND'
          : texto('unidad_medida'),
      'cantidad_despachada': cantidad('cantidad_despachada'),
      'cantidad_recibida': cantidad('cantidad_recibida'),
      'cantidad_rechazada': cantidad('cantidad_rechazada'),
      'bultos': r['bultos'] is num ? (r['bultos'] as num).toInt() : 0,
      'peso_bruto_kg': cantidad('peso_bruto_kg'),
      'volumen_m3': cantidad('volumen_m3'),
      'motivo_novedad': texto('motivo_novedad'),
      'observacion': texto('observacion'),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  Future<Map<String, Object?>> leerRecepcion(int transferenciaId) async {
    final rows = await _db
        .customSelect(
          'SELECT * FROM manifiesto_cabeceras WHERE transferencia_id = ?',
          variables: [Variable<int>(transferenciaId)],
        )
        .get();
    if (rows.isEmpty) return const {};
    return rows.first.data;
  }

  Future<bool> registrarRecepcion({
    required Transferencia t,
    required double recibida,
    required double rechazada,
    required String motivo,
    required String observacion,
    required String recibidoPor,
    required String recibidoDocumento,
  }) async {
    final id = t.id;
    if (id == null) return false;
    if (recibida < -0.0001 || rechazada < -0.0001) return false;
    if (recibida + rechazada > t.cantidad + 0.001) return false;

    final existente = await _db
        .customSelect(
          'SELECT id FROM manifiesto_cabeceras WHERE transferencia_id = ?',
          variables: [Variable<int>(id)],
        )
        .get();
    if (existente.isEmpty) return false;

    const tolerancia = 0.0001;
    String estado;
    if (rechazada > tolerancia && recibida <= tolerancia) {
      estado = 'rechazado_total';
    } else if (recibida >= t.cantidad - tolerancia && rechazada <= tolerancia) {
      estado = 'entregado_total';
    } else if (rechazada > tolerancia) {
      estado = 'parcial_rechazo';
    } else {
      estado = 'recepcion_parcial';
    }

    final ahora = DateTime.now();
    final fechaTexto = DateFormat('dd/MM/yyyy HH:mm').format(ahora);
    final motivoLimpio = motivo.trim();
    final observacionLimpia = observacion.trim();
    final receptor = recibidoPor.trim();
    final documentoReceptor = recibidoDocumento.trim();

    await _db.transaction(() async {
      await _db.customStatement(
        '''
        UPDATE manifiesto_cabeceras SET
          cantidad_recibida = ?,
          cantidad_rechazada = ?,
          motivo_novedad = ?,
          observacion_recepcion = ?,
          recibido_por = ?,
          recibido_documento = ?,
          estado = ?,
          estado_parada = ?,
          fecha_cierre_texto = ?,
          fecha_cierre_ts = ?,
          hora_llegada_texto = ?,
          actualizado_en = CURRENT_TIMESTAMP
        WHERE transferencia_id = ?
        ''',
        [
          recibida,
          rechazada,
          motivoLimpio,
          observacionLimpia,
          receptor,
          documentoReceptor,
          estado,
          estado,
          fechaTexto,
          ahora.millisecondsSinceEpoch,
          fechaTexto,
          id,
        ],
      );

      await _db.customStatement(
        '''
        UPDATE manifiesto_detalles SET
          cantidad_recibida = ?,
          cantidad_rechazada = ?,
          motivo_novedad = ?
        WHERE transferencia_id = ?
        ''',
        [recibida, rechazada, motivoLimpio, id],
      );

      await _db.customStatement(
        '''
        INSERT INTO manifiesto_actas_custodia (
          transferencia_id, etapa, nombre, documento_identidad, cargo,
          firma_url, evidencias_json, geolocalizacion, fecha_hora, observacion
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          'recepcion_destino',
          receptor,
          documentoReceptor,
          'Recibidor destino',
          '',
          '[]',
          '',
          fechaTexto,
          observacionLimpia.isEmpty
              ? motivoLimpio
              : '${motivoLimpio.isNotEmpty ? '$motivoLimpio · ' : ''}$observacionLimpia',
        ],
      );
    });

    await _encolarDespacho(id);

    final actas = await _db
        .customSelect(
          'SELECT * FROM manifiesto_actas_custodia '
          'WHERE transferencia_id = ? AND etapa = ? '
          'ORDER BY id DESC LIMIT 1',
          variables: [
            Variable<int>(id),
            const Variable<String>('recepcion_destino'),
          ],
        )
        .get();
    if (actas.isNotEmpty) {
      await _encolarActa(actas.first.data);
    }
    return true;
  }

  Future<void> _encolarActa(Map<String, Object?> r) async {
    await _encolar(
      entidad: 'manifiesto_acta',
      entidadId: (r['id'] as num).toInt(),
      accion: 'upsert',
      payload: _payloadActa(r),
    );
  }

  Map<String, Object?> _payloadActa(Map<String, Object?> r) {
    String texto(String key) => (r[key]?.toString().trim() ?? '');
    return {
      'id_local': r['id'],
      'transferencia_id_local': r['transferencia_id'],
      'etapa': texto('etapa').isEmpty ? 'recepcion_destino' : texto('etapa'),
      'nombre': texto('nombre'),
      'documento_identidad': texto('documento_identidad'),
      'cargo': texto('cargo'),
      'firma_url': texto('firma_url'),
      'evidencias_json': texto('evidencias_json').isEmpty
          ? '[]'
          : texto('evidencias_json'),
      'geolocalizacion': texto('geolocalizacion'),
      'fecha_hora': texto('fecha_hora'),
      'observacion': texto('observacion'),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }
}
