class Promocion {
  const Promocion({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.tipo,
    required this.valor,
    this.fechaInicio,
    this.fechaFin,
    this.activa = true,
    this.minimoCantidad,
    this.minimoMonto,
    this.productoIds = const [],
    this.categoriaIds = const [],
  });
  final int id;
  final String nombre;
  final String descripcion;
  final String tipo;
  final double valor;
  final DateTime? fechaInicio;
  final DateTime? fechaFin;
  final bool activa;
  final int? minimoCantidad;
  final double? minimoMonto;
  final List<int> productoIds;
  final List<int> categoriaIds;
  bool estaVigente(DateTime fechaReferencia) {
    final inicio = fechaInicio;
    final fin = fechaFin;
    if (inicio != null &&
        fechaReferencia.isBefore(
          DateTime(inicio.year, inicio.month, inicio.day),
        )) {
      return false;
    }
    if (fin != null &&
        !fechaReferencia.isBefore(DateTime(fin.year, fin.month, fin.day + 1))) {
      return false;
    }
    return activa;
  }

  /// Regla de elegibilidad por prioridad:
  /// 1. Si la campaña selecciona productos, aplica solo a esos productos.
  /// 2. Si no selecciona productos, puede aplicar por las categorías elegidas.
  /// 3. Si no selecciona productos ni categorías, aplica a todos.
  bool aplicaAProducto(int? idProducto, {int? idCategoria}) {
    final tieneProductos = productoIds.isNotEmpty;
    final tieneCategorias = categoriaIds.isNotEmpty;

    if (!tieneProductos && !tieneCategorias) return true;

    final coincideProducto =
        idProducto != null && productoIds.contains(idProducto);
    final coincideCategoria =
        idCategoria != null && categoriaIds.contains(idCategoria);

    // Sin filtros de un lado, ese lado no excluye; con ambos, basta una coincidencia.
    if (tieneProductos && tieneCategorias) {
      return coincideProducto || coincideCategoria;
    }
    if (tieneProductos) return coincideProducto;
    return coincideCategoria;
  }

  bool aplicaACategoriaCliente(String? idCategoria) => true;
}
