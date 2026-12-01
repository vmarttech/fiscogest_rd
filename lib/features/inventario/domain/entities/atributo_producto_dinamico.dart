import 'dart:convert';

class AtributoProductoDinamico {
  const AtributoProductoDinamico({
    this.id,
    required this.tipoId,
    required this.nombre,
    required this.clave,
    this.tipoDato = texto,
    this.requerido = false,
    this.opcionesJson,
    this.orden = 0,
    this.activo = true,
  });

  factory AtributoProductoDinamico.fromJson(Map<String, dynamic> json) =>
      AtributoProductoDinamico(
        id: (json['id'] as num?)?.toInt(),
        tipoId: (json['tipoId'] as num?)?.toInt() ?? 0,
        nombre: json['nombre']?.toString() ?? '',
        clave: json['clave']?.toString() ?? '',
        tipoDato: json['tipoDato']?.toString() ?? texto,
        requerido: json['requerido'] == true,
        opcionesJson: json['opcionesJson']?.toString(),
        orden: (json['orden'] as num?)?.toInt() ?? 0,
        activo: json['activo'] != false,
      );

  static const texto = 'texto';
  static const numero = 'numero';
  static const fecha = 'fecha';
  static const booleano = 'booleano';
  static const opcionesTipo = 'opciones';
  static const tiposDato = {texto, numero, fecha, booleano, opcionesTipo};

  final int? id;
  final int tipoId;
  final String nombre;
  final String clave;
  final String tipoDato;
  final bool requerido;
  final String? opcionesJson;
  final int orden;
  final bool activo;

  bool get esOpciones => tipoDato == opcionesTipo;

  /// Acepta la lista JSON canónica y el formato CSV legado si lo hubiera.
  List<String> get opciones {
    final raw = (opcionesJson ?? '').trim();
    if (raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((value) => value.toString().trim())
            .where((value) => value.isNotEmpty)
            .toList(growable: false);
      }
      return const [];
    } on FormatException {
      // Compatibilidad con valores separados por coma guardados antiguamente.
    }
    return raw
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
  }

  AtributoProductoDinamico copyWith({
    int? id,
    int? tipoId,
    String? nombre,
    String? clave,
    String? tipoDato,
    bool? requerido,
    String? opcionesJson,
    bool clearOpciones = false,
    int? orden,
    bool? activo,
  }) => AtributoProductoDinamico(
    id: id ?? this.id,
    tipoId: tipoId ?? this.tipoId,
    nombre: nombre ?? this.nombre,
    clave: clave ?? this.clave,
    tipoDato: tipoDato ?? this.tipoDato,
    requerido: requerido ?? this.requerido,
    opcionesJson: clearOpciones ? null : (opcionesJson ?? this.opcionesJson),
    orden: orden ?? this.orden,
    activo: activo ?? this.activo,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'tipoId': tipoId,
    'nombre': nombre,
    'clave': clave,
    'tipoDato': tipoDato,
    'requerido': requerido,
    'opcionesJson': opcionesJson,
    'orden': orden,
    'activo': activo,
  };
}
