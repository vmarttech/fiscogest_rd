import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/features/licencias/domain/device_fingerprint.dart';
import 'package:fiscogest_rd/features/licencias/domain/dispositivo_service.dart';
import 'package:fiscogest_rd/features/licencias/domain/validacion_dispositivo.dart';
import 'package:fiscogest_rd/features/licencias/domain/validador_dispositivo_remoto_supabase.dart';

class DispositivoSync {
  DispositivoSync(this._db);

  final AppDatabase _db;

  Future<void> pushEsteEquipo() async {
    if (!SupabaseConfig.isConfigured) {
      debugPrint('DispositivoSync: Supabase no configurado');
      return;
    }

    // F7: el alta del equipo la concede la RPC app_registrar_dispositivo.
    // El servidor aplica el cupo del plan y la vinculación (negocio_id,
    // fingerprint); el cliente no decide permisos ni fechas.
    final identity = await DeviceFingerprint.obtenerResultado();
    final validador = ValidadorDispositivoRemotoSupabase();

    final validacion = await validador.validar(
      SolicitudValidacionDispositivo(identidad: identity),
    );
    debugPrint(
      'DispositivoSync: validación = ${validacion.estado.name}'
      ' ${validacion.errorCodigo ?? ''}',
    );

    // Solo los estados autorizados pasan a la RPC de registro. Pendiente
    // normalmente significa que no hubo conexión o sesión, y un rechazo debe
    // detener el flujo antes de cualquier escritura remota.
    if (!validacion.puedeContinuar ||
        (validacion.errorCodigo?.trim().isNotEmpty ?? false)) {
      final motivo =
          validacion.mensajeUsuario ?? 'No se autorizó el registro del equipo.';
      debugPrint('DispositivoSync: $motivo; no se registra el equipo.');
      return;
    }

    final registro = await validador.registrarEquipo(identidad: identity);
    if (registro.estado != EstadoValidacionDispositivo.registrado ||
        (registro.errorCodigo?.trim().isNotEmpty ?? false)) {
      debugPrint(
        'DispositivoSync: ${registro.mensajeUsuario ?? 'Registro rechazado.'}; '
        'la RPC no autorizó el equipo.',
      );
      return;
    }

    // El alta remota es exclusivamente responsabilidad de la RPC. Se conserva
    // el registro local para operación offline; solo se limpia su pendiente si
    // la RPC confirmó el alta.
    final svc = DispositivoService(_db);
    await svc.ensureDispositivoRegistrado();
    await svc.marcarSincronizados(
      fingerprint: identity.fingerprint,
      remoteId: registro.remoteId,
    );
    debugPrint('DispositivoSync: equipo autorizado y registrado por RPC.');
  }
}
