import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fiscogest_rd/core/database/app_database.dart';
import 'package:fiscogest_rd/core/auth/permiso_catalogo.dart';
import 'package:fiscogest_rd/core/sync/cola_movimientos_sync.dart';
import 'package:fiscogest_rd/core/sync/supabase/negocio_local.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_rest_client.dart';

/// Sube usuarios locales nuevos/editados por cola.
class UsuarioSync {
  UsuarioSync(this._db);

  final AppDatabase _db;

  @Deprecated('No usar pushTodos; use pushPendientes().')
  Future<void> pushTodos() async {
    throw UnsupportedError(
      'UsuarioSync.pushTodos legacy está desactivado; use pushPendientes().',
    );
  }

  /// Compatibilidad con call sites existentes: encola y empuja pendientes.
  Future<void> pushUsuario(UsuarioData u) => pushUsuarioPorId(u.id);

  Future<void> pushUsuarioPorId(int usuarioId) async {
    if (!SupabaseConfig.isConfigured) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) return;

    final row = await (_db.select(
      _db.usuariosTable,
    )..where((t) => t.id.equals(usuarioId))).getSingleOrNull();
    if (row == null) return;

    await ColaMovimientosSync(_db).encolar(
      negocioId: negocioId,
      entidad: 'usuario',
      entidadId: row.id,
      accion: 'upsert',
      payload: {'usuarioId': row.id},
    );
    await pushPendientes();
  }

  Future<void> pushPendientes() async {
    if (!SupabaseConfig.isConfigured) return;

    final jwt = await SesionNube.tokenVigente();
    if (jwt == null || jwt.isEmpty) return;

    final negocioId = (await NegocioLocal.getId())?.trim();
    if (negocioId == null || negocioId.isEmpty) {
      debugPrint('UsuarioSync: sin negocio_id');
      return;
    }

    final cola = ColaMovimientosSync(_db);
    const entidad = 'usuario';
    final eventos = await cola.pendientes(
      negocioId: negocioId,
      entidad: entidad,
      limite: 100,
    );
    if (eventos.isEmpty) return;

    final client = SupabaseRestClient();
    for (final evento in eventos) {
      final eventoId = (evento['id'] as num).toInt();
      try {
        final datos = _datos(evento);
        final rawId = datos['usuarioId'];
        if (rawId is! num) {
          throw Exception('Falta usuarioId en evento $eventoId');
        }

        final row = await (_db.select(
          _db.usuariosTable,
        )..where((t) => t.id.equals(rawId.toInt()))).getSingleOrNull();
        if (row == null) {
          throw Exception('Usuario local ${rawId.toInt()} no existe');
        }

        final payload = _payload(row, negocioId);
        try {
          await client.upsert(
            table: 'usuarios',
            rows: [payload],
            onConflict: 'negocio_id,username',
          );
        } catch (e) {
          final mensaje = e.toString();
          final traePermisos = payload.containsKey('permisos_adicionales');
          if (!traePermisos || !mensaje.contains('permisos_adicionales')) {
            rethrow;
          }
          final sinPermisos = Map<String, dynamic>.from(payload)
            ..remove('permisos_adicionales');
          await client.upsert(
            table: 'usuarios',
            rows: [sinPermisos],
            onConflict: 'negocio_id,username',
          );
          debugPrint(
            'UsuarioSync: nube sin columna permisos_adicionales; sync base OK',
          );
        }
        await cola.marcarCompleto(eventoId);
        debugPrint('UsuarioSync cola: usuario ${row.username} sincronizado');
      } catch (e) {
        await cola.registrarFallo(eventoId, e.toString());
        debugPrint('UsuarioSync fallo evento $eventoId: $e');
      }
    }
  }

  Map<String, dynamic> _payload(UsuarioData u, String negocioId) {
    final nombreCompleto = [
      u.nombre.trim(),
      if (u.apellido != null && u.apellido!.trim().isNotEmpty)
        u.apellido!.trim(),
    ].join(' ').trim();
    final hash = u.passwordHash.trim();
    final extras = permisosLimpiosLista(
      permisosDesdeDinamico(u.permisosAdicionales),
    );

    return <String, dynamic>{
      'negocio_id': negocioId,
      'id_local': u.id,
      'username': u.username,
      'nombre': nombreCompleto.isEmpty ? u.username : nombreCompleto,
      'rol': u.rol,
      'activo': u.estado.toLowerCase() == 'activo',
      'permisos_adicionales': extras,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      if (hash.isNotEmpty) 'password_hash': hash,
    };
  }

  Map<String, dynamic> _datos(Map<dynamic, dynamic> evento) {
    final raw = evento['payload'];
    final Map<String, dynamic> cuerpo = raw is String
        ? jsonDecode(raw) as Map<String, dynamic>
        : raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final rawDatos = cuerpo['datos'];
    return rawDatos is Map ? Map<String, dynamic>.from(rawDatos) : cuerpo;
  }

  /// Autoridad en nube: ¿este username está activo en el negocio actual?
  /// null = no se pudo consultar (sin red / sin config) → el caller decide política.
  static Future<bool?> verificarActivoEnNube(String username) async {
    final jwt = await SesionNube.tokenVigente();
    if (jwt == null || jwt.isEmpty) return null;

    if (!SupabaseConfig.isConfigured) return null;
    final negocioId = await NegocioLocal.getId();
    if (negocioId == null || negocioId.isEmpty) return null;
    try {
      final client = SupabaseRestClient();
      final rows = await client.select(
        table: 'usuarios',
        filters: {
          'negocio_id': 'eq.$negocioId',
          'username': 'eq.${username.trim()}',
        },
      );
      if (rows.isEmpty) return null;
      return rows.first['activo'] == true;
    } catch (e) {
      debugPrint('UsuarioSync: verificarActivoEnNube $e');
      return null;
    }
  }
}
