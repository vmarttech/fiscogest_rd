// F1 · Provider de cajas y bancos (plano §11 settings/cajas_screen). Cada
// caja se vincula a una cuenta hoja del plan por codigo y guarda su saldo
// inicial en centavos. R9: no se borra; se desactiva.
import 'package:flutter/foundation.dart';

import 'package:fiscogest_rd/core/contabilidad/data/local/json_store_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/models/caja_f1.dart';

class CajasF1Provider extends ChangeNotifier {
  CajasF1Provider({JsonStoreF1 store = const JsonStoreF1()}) : _store = store;

  final JsonStoreF1 _store;
  final List<CajaF1> _cajas = <CajaF1>[];
  bool _cargando = false;

  List<CajaF1> get cajas => List.unmodifiable(_cajas);
  bool get cargando => _cargando;

  int get saldoEfectivoCents => _cajas
      .where((caja) => caja.activa && caja.tipo == 'efectivo')
      .fold<int>(0, (acum, caja) => acum + caja.saldoCents);

  int get saldoBancosCents => _cajas
      .where((caja) => caja.activa && caja.tipo == 'banco')
      .fold<int>(0, (acum, caja) => acum + caja.saldoCents);

  Future<void> cargar() async {
    _cargando = true;
    notifyListeners();
    final crudo = await _store.leer('cajas_f1.json');
    final lista = crudo['cajas'] as List<dynamic>? ?? const [];
    _cajas
      ..clear()
      ..addAll(
        lista.whereType<Map<String, dynamic>>().map(CajaF1.fromJson),
      );
    _cargando = false;
    notifyListeners();
  }

  // Devuelve la primera clave de error o null si todo es valido.
  Future<String?> agregar({
    required String nombre,
    required String tipo,
    required String cuentaCodigo,
    required int saldoCents,
  }) async {
    final errores = CajaF1.validar(
      nombre: nombre,
      cuentaCodigo: cuentaCodigo,
      saldoCents: saldoCents,
    );
    if (errores.isNotEmpty) {
      return errores.first;
    }
    final caja = CajaF1(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      nombre: nombre.trim(),
      tipo: tipo,
      cuentaCodigo: cuentaCodigo.trim(),
      saldoCents: saldoCents,
    );
    _cajas.add(caja);
    await _persistir();
    notifyListeners();
    return null;
  }

  Future<void> alternarActiva(String id) async {
    final indice = _cajas.indexWhere((caja) => caja.id == id);
    if (indice < 0) {
      return;
    }
    final original = _cajas[indice];
    _cajas[indice] = CajaF1(
      id: original.id,
      nombre: original.nombre,
      tipo: original.tipo,
      cuentaCodigo: original.cuentaCodigo,
      saldoCents: original.saldoCents,
      activa: !original.activa,
      nombreKey: original.nombreKey,
    );
    await _persistir();
    notifyListeners();
  }

  Future<void> actualizarSaldoInicial(String id, int saldoCents) async {
    final indice = _cajas.indexWhere((caja) => caja.id == id);
    if (indice < 0 || saldoCents < 0) {
      return;
    }
    final original = _cajas[indice];
    _cajas[indice] = CajaF1(
      id: original.id,
      nombre: original.nombre,
      tipo: original.tipo,
      cuentaCodigo: original.cuentaCodigo,
      saldoCents: saldoCents,
      activa: original.activa,
      nombreKey: original.nombreKey,
    );
    await _persistir();
    notifyListeners();
  }

  Future<void> _persistir() async {
    await _store.escribir('cajas_f1.json', <String, dynamic>{
      'cajas': _cajas.map((caja) => caja.toJson()).toList(),
    });
  }
}
