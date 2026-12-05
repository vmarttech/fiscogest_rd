/// URLs de retorno del checkout PayPal dentro del WebView.
/// Las credenciales PayPal existen solo como secretos de Supabase.
library;

class PaypalConfig {
  PaypalConfig._();

  static const returnUrl = 'https://fiscogest.local/paypal/return';
  static const cancelUrl = 'https://fiscogest.local/paypal/cancel';
}
