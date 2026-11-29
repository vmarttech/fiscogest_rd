// F1 · Persistencia local provisional (local-first, plano §12) sobre
// shared_preferences. La migracion final a las tablas Drift del plano §5
// (cajas, periodos_fiscales) se hace en la oleada de datos sin cambiar la UI.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class JsonStoreF1 {
  const JsonStoreF1();

  static const String _prefijo = 'acct_f1.';

  Future<Map<String, dynamic>> leer(String archivo) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString(_prefijo + archivo);
      if (crudo == null || crudo.isEmpty) {
        return <String, dynamic>{};
      }
      final decodificado = jsonDecode(crudo);
      return decodificado is Map<String, dynamic>
          ? decodificado
          : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  Future<void> escribir(String archivo, Map<String, dynamic> datos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefijo + archivo, jsonEncode(datos));
  }
}
