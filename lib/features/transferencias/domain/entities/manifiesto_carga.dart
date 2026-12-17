class ManifiestoItemCarga {
  const ManifiestoItemCarga({
    this.productoId,
    this.codigo = '',
    this.descripcion = '',
    this.loteSerie = '',
    this.unidadMedida = 'UND',
    this.despachada = 0,
    this.recibida = 0,
    this.rechazada = 0,
    this.bultos = 0,
    this.pesoBrutoKg = 0,
    this.volumenM3 = 0,
    this.motivoNovedad = '',
    this.observacion = '',
  });

  final int? productoId;
  final String codigo;
  final String descripcion;
  final String loteSerie;
  final String unidadMedida;
  final double despachada;
  final double recibida;
  final double rechazada;
  final int bultos;
  final double pesoBrutoKg;
  final double volumenM3;
  final String motivoNovedad;
  final String observacion;
}

class ManifiestoActaCustodia {
  const ManifiestoActaCustodia({
    required this.etapa,
    this.nombre = '',
    this.documentoIdentidad = '',
    this.cargo = '',
    this.fechaHora = '',
    this.observacion = '',
  });

  final String etapa;
  final String nombre;
  final String documentoIdentidad;
  final String cargo;
  final String fechaHora;
  final String observacion;
}

class ManifiestoCargaDatos {
  const ManifiestoCargaDatos({
    this.numero = '',
    this.estado = 'completado',
    this.tipoOperacion = 'TRASLADO_INTERNO',
    this.tipoTransporte = 'FLOTA_PROPIA',
    this.empresaTransporte = '',
    this.rncTransporte = '',
    this.conductor = '',
    this.conductorDocumento = '',
    this.conductorLicencia = '',
    this.conductorTelefono = '',
    this.vehiculo = '',
    this.placa = '',
    this.precinto = '',
    this.destinoDireccion = '',
    this.documentoReferencia = '',
    this.estadoParada = 'entregado_total',
    this.observacionCarga = '',
    this.observacionRecepcion = '',
    this.recibidoPor = '',
    this.recibidoDocumento = '',
    this.items = const [],
    this.actas = const [],
  });

  final String numero;
  final String estado;
  final String tipoOperacion;
  final String tipoTransporte;
  final String empresaTransporte;
  final String rncTransporte;
  final String conductor;
  final String conductorDocumento;
  final String conductorLicencia;
  final String conductorTelefono;
  final String vehiculo;
  final String placa;
  final String precinto;
  final String destinoDireccion;
  final String documentoReferencia;
  final String estadoParada;
  final String observacionCarga;
  final String observacionRecepcion;
  final String recibidoPor;
  final String recibidoDocumento;
  final List<ManifiestoItemCarga> items;
  final List<ManifiestoActaCustodia> actas;
}
