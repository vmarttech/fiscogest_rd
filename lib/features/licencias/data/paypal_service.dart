import 'dart:convert';

import 'package:fiscogest_rd/core/sync/supabase/renovar_token.dart';
import 'package:fiscogest_rd/core/sync/supabase/sesion_nube.dart';
import 'package:fiscogest_rd/core/sync/supabase/supabase_config.dart';
import 'package:http/http.dart' as http;

class PaypalOrderResult {
  const PaypalOrderResult({
    required this.orderId,
    required this.approveUrl,
    required this.amountUsd,
    required this.reference,
  });

  final String orderId;
  final String approveUrl;
  final double amountUsd;
  final String reference;
}

/// Cliente del checkout de licencias. Nunca recibe ni almacena el secreto PayPal.
/// La creación, captura y autorización de la licencia ocurren en Supabase.
class PaypalService {
  PaypalService({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  static const _timeout = Duration(seconds: 25);

  Future<Map<String, String>> _headers() async {
    if (!SupabaseConfig.isConfigured) {
      throw Exception(
        'El servicio de pagos no está configurado. Contacta soporte.',
      );
    }
    await RenovarToken.asegurar();
    final token = await SesionNube.tokenVigente();
    if (token == null || token.isEmpty) {
      throw Exception(
        'Sesión de nube no disponible. Reconecta la nube (clave del usuario actual) para continuar con el pago.',
      );
    }
    return {
      'apikey': SupabaseConfig.anonKey,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<Map<String, dynamic>> _invoke(Map<String, Object?> body) async {
    final response = await _http
        .post(
          Uri.parse('${SupabaseConfig.url}/functions/v1/paypal-pago'),
          headers: await _headers(),
          body: jsonEncode(body),
        )
        .timeout(_timeout);

    Map<String, dynamic> decoded;
    try {
      final value = jsonDecode(response.body);
      decoded = value is Map<String, dynamic>
          ? value
          : <String, dynamic>{
              'error': 'Respuesta inválida del servicio de pagos.',
            };
    } catch (_) {
      decoded = <String, dynamic>{
        'error': 'No se pudo interpretar la respuesta de pagos.',
      };
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final code = decoded['error']?.toString() ?? 'payment_request_failed';
      throw Exception(_mensajeError(code));
    }
    return decoded;
  }

  Future<PaypalOrderResult> createOrder({
    required String plan,
    String? campaignId,
  }) async {
    final planCodigo = plan.trim().toLowerCase();
    if (planCodigo.isEmpty) {
      throw Exception('Selecciona un plan válido antes de pagar.');
    }
    // Compat: backends antiguos esperan plan_codigo; el repo actual usa plan.
    final result = await _invoke({
      'action': 'create',
      'plan': planCodigo,
      'plan_codigo': planCodigo,
      if (campaignId != null && campaignId.isNotEmpty)
        'campaign_id': campaignId,
    });
    final orderId = result['order_id']?.toString() ?? '';
    final approveUrl = result['approve_url']?.toString() ?? '';
    final reference = result['reference']?.toString() ?? '';
    final amount = (result['amount'] as num?)?.toDouble();
    if (orderId.isEmpty ||
        !approveUrl.startsWith('https://') ||
        reference.isEmpty ||
        amount == null ||
        amount <= 0) {
      throw Exception('El servidor no devolvió una orden de pago válida.');
    }
    return PaypalOrderResult(
      orderId: orderId,
      approveUrl: approveUrl,
      amountUsd: amount,
      reference: reference,
    );
  }

  /// Devuelve confirmación únicamente después de verificación del backend.
  Future<Map<String, dynamic>> captureOrder(String orderId) =>
      _invoke({'action': 'capture', 'order_id': orderId});

  String _mensajeError(String code) => switch (code) {
    'auth_required' || 'invalid_session' || 'business_session_required' =>
      'Hay que reconectar la nube para pagar. Tu sesión en este equipo sigue activa; se pedirá la clave del usuario actual.',
    'active_business_user_required' =>
      'El usuario no está activo para este negocio. Contacta al administrador.',
    'unsupported_plan' || 'plan_codigo requerido' || 'plan_required' =>
      'El plan seleccionado no está disponible o no se envió correctamente. Actualiza la app e inténtalo de nuevo.',
    'campaign_not_eligible' || 'campaign_plan_mismatch' =>
      'La oferta ya no está disponible. Actualiza los planes e inténtalo de nuevo.',
    'too_many_pending_orders' =>
      'Hay varias órdenes de pago pendientes. Espera unos minutos o contacta soporte.',
    'paypal_auth_failed' || 'payment_backend_not_configured' =>
      'El servicio de pago no está disponible. Contacta soporte.',
    'paypal_capture_not_confirmed' || 'paypal_capture_verification_failed' =>
      'PayPal no pudo confirmar el cobro. No se activó el plan; verifica el estado del pago antes de reintentar.',
    'payment_confirmed_but_license_pending' ||
    'license_activation_unconfirmed' =>
      'El pago fue recibido, pero la licencia está pendiente de sincronización. Contacta soporte si no se actualiza.',
    'payment_order_not_found' =>
      'No se encontró esta orden para el negocio. Contacta soporte antes de volver a pagar.',
    _ =>
      'No se pudo completar el pago ($code). Inténtalo más tarde o contacta soporte.',
  };
}
