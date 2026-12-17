import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/sync/supabase/renovar_token.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';

class SupabaseRestClient {
  SupabaseRestClient({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;
  static const _timeout = Duration(seconds: 20);

  static const _tablasConNegocio = {
    'productos',
    'compras',
    'compras_detalle',
    'clientes',
    'ventas',
    'ventas_detalle',
    'caja_sesiones',
    'caja_movimientos',
    'fios',
    'cuentas_cobrar',
    'cobros_cxc',
    'usuarios',
    'dispositivos_licencia',
    'tipos_producto_dinamicos',
    'atributos_producto_dinamicos',
    'producto_tipo_dinamico',
    'producto_atributos_dinamicos',
    'manifiesto_cabeceras',
    'manifiesto_detalles',
    'manifiesto_config_global',
    'manifiesto_actas_custodia',
  };

  void _assertNegocio(String table, Map<String, String>? filters) {
    if (!_tablasConNegocio.contains(table.toLowerCase())) return;
    final f = filters?['negocio_id'] ?? '';
    if (!f.startsWith('eq.') || f.length < 8) {
      throw Exception('Sync: $table sin negocio_id');
    }
  }

  Uri _uri(String table, [Map<String, String>? query]) {
    final t = table.toLowerCase();
    return Uri.parse(
      '${SupabaseConfig.url}/rest/v1/$t',
    ).replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({
    required bool upsert,
    required bool usarJwt,
  }) async {
    await RenovarToken.asegurar();
    var bearer = SupabaseConfig.anonKey;
    if (usarJwt) {
      final jwt = await SesionNube.tokenVigente();
      if (jwt != null && jwt.isNotEmpty) bearer = jwt;
    }
    return {
      'apikey': SupabaseConfig.anonKey,
      'Authorization': 'Bearer $bearer',
      'Content-Type': 'application/json',
      'Prefer': upsert
          ? 'resolution=merge-duplicates,return=minimal'
          : 'return=representation',
    };
  }

  Future<http.Response> _post(
    Uri uri,
    String body, {
    required bool usarJwt,
  }) async {
    final h = await _headers(upsert: true, usarJwt: usarJwt);
    return _http.post(uri, headers: h, body: body).timeout(_timeout);
  }

  Future<http.Response> _get(Uri uri, {required bool usarJwt}) async {
    final h = await _headers(upsert: false, usarJwt: usarJwt);
    return _http.get(uri, headers: h).timeout(_timeout);
  }

  Future<void> upsert({
    required String table,
    required List<Map<String, dynamic>> rows,
    required String onConflict,
  }) async {
    if (!SupabaseConfig.isConfigured || rows.isEmpty) return;
    final t = table.toLowerCase();
    final requiereJwt = _tablasConNegocio.contains(t);
    for (final row in rows) {
      final n = row['negocio_id']?.toString() ?? '';
      if (n.isEmpty && requiereJwt) {
        throw Exception('Sync upsert $table sin negocio_id');
      }
    }
    // Producción: tablas de negocio solo con JWT de sesión.
    // Sin JWT no se intenta anon (RLS lo bloquea y genera ruido).
    if (requiereJwt) {
      await RenovarToken.asegurar();
      final jwt = await SesionNube.tokenVigente();
      if (jwt == null || jwt.isEmpty) {
        throw Exception(
          'Sync upsert $table: sin JWT de sesión (inicie sesión con red '
          'para emitir token). No se usa anon en tablas de negocio.',
        );
      }
    }
    final uri = _uri(
      table,
    ).replace(queryParameters: {'on_conflict': onConflict});
    // PostgREST exige que todos los objetos del batch tengan las mismas
    // llaves; rellena con null las ausentes en filas antiguas/parciales.
    final llavesFila = <String>{};
    for (final fila in rows) {
      llavesFila.addAll(fila.keys);
    }
    final filasNormalizadas = rows
        .map(
          (fila) => <String, dynamic>{
            for (final llave in llavesFila) llave: fila[llave],
          },
        )
        .toList(growable: false);
    final body = jsonEncode(filasNormalizadas);

    // Solo JWT en tablas de negocio. Anon solo en tablas de plataforma
    // que no estén en _tablasConNegocio.
    final res = await _post(uri, body, usarJwt: true);
    if (res.statusCode >= 300) {
      throw Exception('Supabase upsert $table: ${res.statusCode} ${res.body}');
    }
  }

  /// GET filtrado; obliga negocio_id en tablas de negocio.

  /// PATCH parcial (p. ej. actualizar plan en public.negocios).
  Future<void> patch({
    required String table,
    required Map<String, String> filters,
    required Map<String, dynamic> body,
  }) async {
    if (!SupabaseConfig.isConfigured || body.isEmpty) return;
    final q = Map<String, String>.from(filters);
    final uri = _uri(table, q);
    final h = await _headers(upsert: false, usarJwt: true);
    h['Prefer'] = 'return=minimal';
    final res = await _http
        .patch(uri, headers: h, body: jsonEncode(body))
        .timeout(_timeout);
    if (res.statusCode >= 300) {
      throw Exception('PATCH $table ${res.statusCode} ${res.body}');
    }
  }

  /// DELETE por filtros. Para tablas de negocio exige negocio_id y JWT.
  Future<void> delete({
    required String table,
    required Map<String, String> filters,
  }) async {
    if (!SupabaseConfig.isConfigured || filters.isEmpty) return;
    final t = table.toLowerCase();
    _assertNegocio(t, filters);

    final requiereJwt = _tablasConNegocio.contains(t);
    if (requiereJwt) {
      await RenovarToken.asegurar();
      final jwt = await SesionNube.tokenVigente();
      if (jwt == null || jwt.isEmpty) {
        throw Exception(
          'Sync delete $table: sin JWT de sesión para eliminar datos de negocio.',
        );
      }
    }

    final uri = _uri(t, filters);
    final headers = await _headers(upsert: false, usarJwt: requiereJwt);
    headers['Prefer'] = 'return=minimal';
    final res = await _http.delete(uri, headers: headers).timeout(_timeout);
    if (res.statusCode >= 300) {
      throw Exception('Supabase delete $table: ${res.statusCode} ${res.body}');
    }
  }

  Future<List<Map<String, dynamic>>> select({
    required String table,
    Map<String, String>? filters,
    String? order,
  }) async {
    if (!SupabaseConfig.isConfigured) return [];
    _assertNegocio(table, filters);
    final query = <String, String>{};
    if (filters != null) query.addAll(filters);
    if (order != null) query['order'] = order;
    final uri = _uri(table, query.isEmpty ? null : query);
    final tablaProtegida =
        _tablasConNegocio.contains(table.toLowerCase()) ||
        table.toLowerCase() == 'roles_acceso';
    var res = await _get(uri, usarJwt: true);
    if ((res.statusCode == 401 || res.statusCode == 403) && !tablaProtegida) {
      res = await _get(uri, usarJwt: false);
    }
    if (res.statusCode >= 300) {
      throw Exception('Supabase select $table: ${res.statusCode} ${res.body}');
    }
    final decoded = jsonDecode(res.body);
    if (decoded is! List) return [];
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // [ADMIN_FASE2] RPC protegida (POST /rest/v1/rpc/<fn>) con JWT de sesión.
  Future<dynamic> rpc(String funcion, Map<String, dynamic> parametros) async {
    if (!SupabaseConfig.isConfigured) return null;
    final uri = Uri.parse('${SupabaseConfig.url}/rest/v1/rpc/$funcion');
    final headers = await _headers(upsert: false, usarJwt: true);
    final res = await _http
        .post(uri, headers: headers, body: jsonEncode(parametros))
        .timeout(const Duration(seconds: 8));
    if (res.statusCode >= 300) {
      throw Exception('RPC $funcion ${res.statusCode} ${res.body}');
    }
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }
}
