class TipoProductoDinamico {
  const TipoProductoDinamico({
    this.id,
    required this.nombre,
    required this.clave,
    this.descripcion,
    this.esSistema = false,
    this.activo = true,
    this.createdAt,
  });

  factory TipoProductoDinamico.fromJson(Map<String, dynamic> json) =>
      TipoProductoDinamico(
        id: (json['id'] as num?)?.toInt(),
        nombre: json['nombre']?.toString() ?? '',
        clave: json['clave']?.toString() ?? '',
        descripcion: json['descripcion']?.toString(),
        esSistema: json['esSistema'] == true,
        activo: json['activo'] != false,
        createdAt: json['createdAt']?.toString(),
      );

  final int? id;
  final String nombre;
  final String clave;
  final String? descripcion;
  final bool esSistema;
  final bool activo;
  final String? createdAt;

  TipoProductoDinamico copyWith({
    int? id,
    String? nombre,
    String? clave,
    String? descripcion,
    bool clearDescripcion = false,
    bool? esSistema,
    bool? activo,
    String? createdAt,
  }) => TipoProductoDinamico(
    id: id ?? this.id,
    nombre: nombre ?? this.nombre,
    clave: clave ?? this.clave,
    descripcion: clearDescripcion ? null : (descripcion ?? this.descripcion),
    esSistema: esSistema ?? this.esSistema,
    activo: activo ?? this.activo,
    createdAt: createdAt ?? this.createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'clave': clave,
    'descripcion': descripcion,
    'esSistema': esSistema,
    'activo': activo,
    'createdAt': createdAt,
  };
}
