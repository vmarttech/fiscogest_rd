import 'dart:convert';

import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';
import 'package:fiscogest_rd/features/licencias/domain/device_fingerprint.dart';
import 'package:fiscogest_rd/features/licencias/domain/validacion_dispositivo.dart';

/// Implementación remota de [ValidadorDispositivoRemoto] contra las RPC
/// app_* de Supabase. El servidor decide estados y fechas; esta clase solo
/// traduce el contrato JSON al dominio de la app.
class ValidadorDispositivoRemotoSupabase implements ValidadorDispositivoRemoto {
  ValidadorDispositivoRemotoSupabase({SupabaseRestClient? client})
    : _client = client ?? SupabaseRestClient();

  final SupabaseRestClient _client;

  /// Valida el equipo actual contra la nube. Sin sesión o sin conexión
  /// devuelve [EstadoValidacionDispositivo.pendiente]; nunca bloquea la app.
  @override
  Future<ResultadoValidacionDispositivo> validar(
    SolicitudValidacionDispositivo solicitud,
  ) async {
    dynamic raw;
    try {
      raw = await _client.rpc('app_validar_dispositivo', {
        'p_fingerprint': solicitud.identidad.fingerprint,
        'p_plataforma': DeviceFingerprint.plataformaActual(),
        'p_alias': DeviceFingerprint.aliasSugerido(),
      });
    } catch (error) {
      return _resultadoFalloRemoto(error);
    }

    if (raw == null) {
      return const ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.pendiente,
        mensajeUsuario: 'Sin conexión: se mantiene la validación local.',
      );
    }

    final map = _asMap(raw);
    if (map['ok'] != true) {
      return ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.rechazado,
        mensajeUsuario: _mensaje(map['error']?.toString()),
        errorCodigo: map['error']?.toString(),
      );
    }
    final bloqueo = _codigoBloqueanteEnRespuesta(map);
    if (bloqueo != null) {
      return ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.rechazado,
        errorCodigo: bloqueo,
        mensajeUsuario: _mensaje(bloqueo),
      );
    }
    return _mapear(map);
  }

  /// Da de alta el equipo en la nube por la RPC de registro.
  Future<ResultadoValidacionDispositivo> registrarEquipo({
    required DeviceIdentity identidad,
  }) async {
    dynamic raw;
    try {
      raw = await _client.rpc('app_registrar_dispositivo', {
        'p_fingerprint': identidad.fingerprint,
        'p_plataforma': DeviceFingerprint.plataformaActual(),
        'p_alias': DeviceFingerprint.aliasSugerido(),
      });
    } catch (error) {
      return _resultadoFalloRemoto(error);
    }
    if (raw == null) {
      return const ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.pendiente,
        mensajeUsuario: 'Registro del equipo pendiente de conexión.',
      );
    }
    final map = _asMap(raw);
    if (map['ok'] != true) {
      return ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.rechazado,
        mensajeUsuario: _mensaje(map['error']?.toString()),
        errorCodigo: map['error']?.toString(),
      );
    }
    final bloqueo = _codigoBloqueanteEnRespuesta(map);
    if (bloqueo != null) {
      return ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.rechazado,
        errorCodigo: bloqueo,
        mensajeUsuario: _mensaje(bloqueo),
      );
    }
    return ResultadoValidacionDispositivo(
      estado: EstadoValidacionDispositivo.registrado,
      remoteId: _remoteId(map),
    );
  }

  /// Inicia la prueba de 30 días; el servidor fija fechas y gracia de 3 días.
  Future<Map<String, dynamic>?> iniciarPrueba(String fingerprint) async {
    final raw = await _client.rpc('app_iniciar_prueba', {
      'p_fingerprint': fingerprint,
    });
    final map = _asMap(raw);
    return map['ok'] == true ? map : null;
  }

  /// Contrato completo de licencia para mostrar en la UI.
  Future<Map<String, dynamic>?> consultarLicencia(String? fingerprint) async {
    final raw = await _client.rpc('app_consultar_licencia', {
      if (fingerprint != null && fingerprint.isNotEmpty)
        'p_fingerprint': fingerprint,
    });
    final map = _asMap(raw);
    return map.isEmpty ? null : map;
  }

  ResultadoValidacionDispositivo _mapear(Map<String, dynamic> map) {
    final device = map['device_status']?.toString().trim().toLowerCase();
    final license = map['license_status']?.toString().trim().toLowerCase();

    switch (device) {
      case 'otro_negocio':
      case 'vinculado_otro_negocio':
      case 'dispositivo_otro_negocio':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.negocioExistente,
          mensajeUsuario: 'Este equipo ya está vinculado a otro negocio.',
          errorCodigo: 'vinculado_otro_negocio',
        );
      case 'prueba_usada':
      case 'prueba_utilizada':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.pruebaUtilizada,
          mensajeUsuario: 'La prueba gratuita ya fue usada en este equipo.',
          errorCodigo: 'prueba_utilizada',
        );
      case 'limite_dispositivos':
      case 'limite_de_dispositivos':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.rechazado,
          mensajeUsuario: 'Se alcanzó el límite de equipos del plan.',
          errorCodigo: 'limite_dispositivos',
        );
      case 'dispositivo_no_registrado':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.rechazado,
          mensajeUsuario: 'El equipo no está registrado en este negocio.',
          errorCodigo: 'dispositivo_no_registrado',
        );
    }

    switch (license) {
      case 'prueba_activa':
      case 'concesion_activa':
      case 'activa':
      case 'vitalicia':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.autorizado,
        );
      case 'gracia':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.concesionPromocional,
          mensajeUsuario: 'Período de gracia activo.',
        );
      case 'prueba_vencida':
      case 'vencida':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.rechazado,
          mensajeUsuario: 'La licencia está vencida.',
        );
      case 'suspendida':
      case 'suspendido':
      case 'negocio_suspendido':
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.rechazado,
          mensajeUsuario: 'El negocio está suspendido.',
          errorCodigo: 'suspendido',
        );
      default:
        return const ResultadoValidacionDispositivo(
          estado: EstadoValidacionDispositivo.pendiente,
          mensajeUsuario: 'Sin sesión o sin licencia activa.',
        );
    }
  }

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is List && raw.isNotEmpty && raw.first is Map) {
      return Map<String, dynamic>.from(raw.first as Map);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return const <String, dynamic>{};
  }

  String _mensaje(String? error) {
    switch (error?.trim().toLowerCase()) {
      case 'sin_sesion':
        return 'Inicia sesión para continuar.';
      case 'limite_dispositivos':
      case 'limite_de_dispositivos':
      case 'limite_alcanzado':
        return 'Se alcanzó el límite de equipos del plan.';
      case 'otro_negocio':
      case 'vinculado_otro_negocio':
      case 'dispositivo_otro_negocio':
      case 'dispositivo_vinculado':
        return 'Este equipo ya pertenece a otro negocio.';
      case 'prueba_utilizada':
      case 'prueba_usada':
        return 'La prueba gratuita ya fue utilizada.';
      case 'prueba_no_aplica':
        return 'Este negocio no aplica para la prueba gratuita.';
      case 'suspendido':
      case 'suspendida':
      case 'negocio_suspendido':
      case 'negocio_inactivo':
        return 'El negocio está suspendido.';
      case 'dispositivo_no_registrado':
        return 'El equipo no está registrado en este negocio.';
      default:
        return 'No fue posible validar el equipo.';
    }
  }

  ResultadoValidacionDispositivo _resultadoFalloRemoto(Object error) {
    final texto = error.toString();
    final codigo = _extraerCodigoError(texto);
    if (codigo != null) {
      return ResultadoValidacionDispositivo(
        estado: EstadoValidacionDispositivo.rechazado,
        errorCodigo: codigo,
        mensajeUsuario: _mensaje(codigo),
      );
    }
    return const ResultadoValidacionDispositivo(
      estado: EstadoValidacionDispositivo.pendiente,
      mensajeUsuario: 'No hay conexión con el servicio de licencias.',
    );
  }

  String? _extraerCodigoError(String texto) {
    final normalizado = texto.toLowerCase();
    const codigos = [
      'limite_dispositivos',
      'limite_de_dispositivos',
      'limite_alcanzado',
      'vinculado_otro_negocio',
      'dispositivo_otro_negocio',
      'dispositivo_vinculado',
      'otro_negocio',
      'dispositivo_no_registrado',
      'negocio_suspendido',
      'suspendido',
      'suspendida',
      'negocio_inactivo',
      'prueba_utilizada',
      'prueba_usada',
      'prueba_no_aplica',
      'sin_sesion',
    ];
    for (final codigo in codigos) {
      if (normalizado.contains(codigo)) return codigo;
    }
    return null;
  }

  String? _codigoBloqueanteEnRespuesta(Map<String, dynamic> map) {
    final error = map['error']?.toString();
    if (error != null && error.isNotEmpty) {
      return _extraerCodigoError(error) ?? error;
    }
    final device = map['device_status']?.toString().toLowerCase();
    if (device != null &&
        const {
          'otro_negocio',
          'vinculado_otro_negocio',
          'dispositivo_otro_negocio',
          'prueba_usada',
          'prueba_utilizada',
          'limite_dispositivos',
        }.contains(device)) {
      return _extraerCodigoError(device) ?? 'vinculado_otro_negocio';
    }
    final license = map['license_status']?.toString().toLowerCase();
    if (license != null &&
        const {
          'suspendido',
          'suspendida',
          'negocio_suspendido',
          'vencida',
          'prueba_vencida',
        }.contains(license)) {
      return _extraerCodigoError(license) ?? 'suspendido';
    }
    final negocio = map['negocio_status']?.toString().toLowerCase();
    if (negocio != null &&
        const {
          'suspendido',
          'suspendida',
          'suspendido_negocio',
        }.contains(negocio)) {
      return 'suspendido';
    }
    return null;
  }

  String? _remoteId(Map<String, dynamic> map) {
    final valor = map['id'] ?? map['remote_id'] ?? map['dispositivo_id'];
    final id = valor?.toString().trim();
    return id == null || id.isEmpty ? null : id;
  }
}
