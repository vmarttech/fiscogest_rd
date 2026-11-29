// F1 · Provider de la carga guiada de saldos de apertura (plano §7
// `ajuste_apertura`, §14 P11). No deja avanzar a contabilidad corriente
// hasta que debe = haber.
import 'package:flutter/foundation.dart';

import 'package:fiscogest_rd/core/contabilidad/data/local/json_store_f1.dart';
import 'package:fiscogest_rd/core/contabilidad/domain/services/saldo_apertura_f1.dart';

class AperturaF1Provider extends ChangeNotifier {
  AperturaF1Provider({JsonStoreF1 store = const JsonStoreF1()}) : _store = store;

  final JsonStoreF1 _store;
  static const ValidadorSaldoAperturaF1 _validador =
      ValidadorSaldoAperturaF1();

  final List<LineaSaldoAperturaF1> _lineas = <LineaSaldoAperturaF1>[];
  String _fechaIso = '';
  String _concepto = '';
  bool _cargando = false;

  List<LineaSaldoAperturaF1> get lineas => List.unmodifiable(_lineas);
  String get fechaIso => _fechaIso;
  String get concepto => _concepto;
  bool get cargando => _cargando;

  int get totalDebe => _lineas
      .where((linea) => linea.lado == LadoSaldoF1.debe)
      .fold<int>(0, (acum, linea) => acum + linea.centavos);

  int get totalHaber => _lineas
      .where((linea) => linea.lado == LadoSaldoF1.haber)
      .fold<int>(0, (acum, linea) => acum + linea.centavos);

  ResultadoValidacionF1 get resultado => _validador.validar(_lineas);

  Future<void> cargar() async {
    _cargando = true;
    notifyListeners();
    final crudo = await _store.leer('apertura_f1.json');
    _fechaIso = crudo['fecha_iso'] as String? ?? '';
    _concepto = crudo['concepto'] as String? ?? '';
    final lista = crudo['lineas'] as List<dynamic>? ?? const [];
    _lineas
      ..clear()
      ..addAll(
        lista.whereType<Map<String, dynamic>>().map((json) {
          final ladoRaw = json['lado'] as String? ?? 'debe';
          return LineaSaldoAperturaF1(
            codigoCuenta: json['codigo_cuenta'] as String? ?? '',
            lado: ladoRaw == 'haber' ? LadoSaldoF1.haber : LadoSaldoF1.debe,
            centavos: json['centavos'] as int? ?? 0,
            nombre: json['nombre'] as String? ?? '',
          );
        }),
      );
    _cargando = false;
    notifyListeners();
  }

  void establecerFecha(String iso) {
    _fechaIso = iso.trim();
    notifyListeners();
  }

  void establecerConcepto(String texto) {
    _concepto = texto;
    notifyListeners();
  }

  void agregarLinea() {
    _lineas.add(const LineaSaldoAperturaF1(
      codigoCuenta: '',
      lado: LadoSaldoF1.debe,
      centavos: 0,
    ));
    notifyListeners();
  }

  void actualizarLinea(
    int indice, {
    String? codigoCuenta,
    LadoSaldoF1? lado,
    int? centavos,
  }) {
    if (indice < 0 || indice >= _lineas.length) {
      return;
    }
    final original = _lineas[indice];
    _lineas[indice] = LineaSaldoAperturaF1(
      codigoCuenta: codigoCuenta ?? original.codigoCuenta,
      lado: lado ?? original.lado,
      centavos: centavos ?? original.centavos,
      nombre: original.nombre,
    );
    notifyListeners();
  }

  void quitarLinea(int indice) {
    if (indice < 0 || indice >= _lineas.length) {
      return;
    }
    _lineas.removeAt(indice);
    notifyListeners();
  }

  BorradorSaldoAperturaF1? borradorValido() {
    final fecha = _fechaIso.trim();
    if (fecha.isEmpty || fecha.length != 10) {
      return null;
    }
    final borrador = BorradorSaldoAperturaF1(
      ejercicio: int.tryParse(fecha.substring(0, 4)) ?? DateTime.now().year,
      fechaIso: fecha,
      lineas: List<LineaSaldoAperturaF1>.unmodifiable(_lineas),
    );
    return borrador.validar().esValido ? borrador : null;
  }

  Future<bool> guardarBorrador() async {
    final borrador = borradorValido();
    if (borrador == null) {
      return false;
    }
    await _store.escribir('apertura_f1.json', <String, dynamic>{
      'fecha_iso': borrador.fechaIso,
      'concepto': _concepto,
      'lineas': <Map<String, dynamic>>[
        for (final linea in borrador.lineas)
          <String, dynamic>{
            'codigo_cuenta': linea.codigoCuenta,
            'lado': linea.lado == LadoSaldoF1.haber ? 'haber' : 'debe',
            'centavos': linea.centavos,
            'nombre': linea.nombre,
          },
      ],
    });
    notifyListeners();
    return true;
  }
}
