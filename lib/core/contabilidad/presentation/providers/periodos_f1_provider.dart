// F1 · Provider de administracion de periodos (plano §11 settings/periods_screen).
// Cierre / reapertura / bloqueo con R4 (admite asiento) y R6 (numeracion
// continua). Persistencia local provisional; la UI solo presenta.
import 'package:flutter/foundation.dart';

import 'package:fiscogest_rd/core/contabilidad/data/local/json_store_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/models/periodo_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/reglas_periodo_f1.dart';

class PeriodosF1Provider extends ChangeNotifier {
  PeriodosF1Provider({JsonStoreF1 store = const JsonStoreF1()})
      : _store = store;

  final JsonStoreF1 _store;
  final ReglasPeriodoF1 _reglas = const ReglasPeriodoF1();

  final Map<String, PeriodoF1> _periodos = <String, PeriodoF1>{};
  int _ultimoNumero = 0;
  bool _cargando = false;

  Map<String, PeriodoF1> get periodos => Map.unmodifiable(_periodos);
  int get ultimoNumero => _ultimoNumero;
  bool get cargando => _cargando;

  Future<void> cargar() async {
    _cargando = true;
    notifyListeners();
    final crudo = await _store.leer('periodos_f1.json');
    _ultimoNumero = crudo['ultimo_numero'] as int? ?? 0;
    final mapa = crudo['periodos'] as Map<String, dynamic>? ?? const {};
    mapa.forEach((clave, valor) {
      if (valor is Map<String, dynamic>) {
        _periodos[clave] = PeriodoF1.fromJson(valor);
      }
    });
    _garantizarMeses(DateTime.now().year);
    await _persistir();
    _cargando = false;
    notifyListeners();
  }

  void _garantizarMeses(int ejercicio) {
    for (var mes = 1; mes <= 12; mes++) {
      final clave = _clave(ejercicio, mes);
      _periodos.putIfAbsent(clave, () => PeriodoF1.abierto(clave, ejercicio));
    }
  }

  String _clave(int anio, int mes) =>
      '$anio${mes.toString().padLeft(2, '0')}';

  List<PeriodoF1> mesesDe(int ejercicio) {
    _garantizarMeses(ejercicio);
    final lista = _periodos.values
        .where((periodo) => periodo.ejercicio == ejercicio)
        .toList()
      ..sort((a, b) => a.yyyymm.compareTo(b.yyyymm));
    return lista;
  }

  // R4: la fecha solo se admite si su periodo esta abierto (o autorizado).
  bool admite(DateTime fecha, {bool autorizadoSenior = false}) {
    final clave = _clave(fecha.year, fecha.month);
    final periodo = _periodos[clave];
    if (periodo == null) {
      return true;
    }
    return _reglas.admiteAsiento(
      periodo.estado,
      autorizadoPorSenior: autorizadoSenior,
    );
  }

  // R6: siguiente numero contable del ejercicio, sin huecos.
  int siguienteNumero() => _reglas.proximoNumeroContable(_ultimoNumero);

  Future<void> registrarNumero(int numero) async {
    if (numero > _ultimoNumero) {
      _ultimoNumero = numero;
      await _persistir();
      notifyListeners();
    }
  }

  Future<void> cerrar(
    String yyyymm, {
    required String motivo,
    required String firma,
  }) async {
    final original = _periodos[yyyymm];
    if (original == null || original.estado != EstadoPeriodoF1.abierto) {
      return;
    }
    _periodos[yyyymm] = PeriodoF1(
      yyyymm: yyyymm,
      estado: EstadoPeriodoF1.cerrado,
      ejercicio: original.ejercicio,
      motivo: motivo.trim(),
      cerradoPor: firma.trim(),
      cerradoEnIso: DateTime.now().toIso8601String(),
    );
    await _persistir();
    notifyListeners();
  }

  Future<void> reabrir(String yyyymm) async {
    final original = _periodos[yyyymm];
    if (original == null || original.estado != EstadoPeriodoF1.cerrado) {
      return;
    }
    _periodos[yyyymm] = PeriodoF1.abierto(yyyymm, original.ejercicio);
    await _persistir();
    notifyListeners();
  }

  Future<void> bloquear(String yyyymm) async {
    final original = _periodos[yyyymm];
    if (original == null || original.estado != EstadoPeriodoF1.cerrado) {
      return;
    }
    _periodos[yyyymm] = PeriodoF1(
      yyyymm: yyyymm,
      estado: EstadoPeriodoF1.bloqueado,
      ejercicio: original.ejercicio,
      motivo: original.motivo,
      cerradoPor: original.cerradoPor,
      cerradoEnIso: original.cerradoEnIso,
    );
    await _persistir();
    notifyListeners();
  }

  Future<void> _persistir() async {
    await _store.escribir('periodos_f1.json', <String, dynamic>{
      'ultimo_numero': _ultimoNumero,
      'periodos': <String, dynamic>{
        for (final entrada in _periodos.entries)
          entrada.key: entrada.value.toJson(),
      },
    });
  }
}
