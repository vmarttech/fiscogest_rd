// F2-2 · Modelos de dominio puros para los reportes fiscales DGII.
// Sin UI, sin persistencia: agregación y validación de montos en RD$.
// Conviven con domain/kpi_models.dart (KpiPeriodo, DashboardSnapshot, ...)
// sin reutilizar ni modificar esos tipos.

/// Redondeo monetario a centenos (RD$ 0.01) sobre doble precisión.
double redondearCentenas(double valor) => (valor * 100).roundToDouble() / 100.0;

/// Renglón del libro de ventas DGII 607 (ingresos · débito fiscal de ITBIS).
class RenglonLibroVentas607 {
  const RenglonLibroVentas607({
    this.fecha,
    required this.documento,
    this.esCotizacion = false,
    this.clienteNombre = 'Consumidor Final',
    this.clienteRncCedula = '',
    required this.total,
    required this.itbis,
    this.formaPago = '',
  });

  /// Adaptador desde el mapa que entrega
  /// `ReportesRepository.reporteVentas` / `reporte607`.
  factory RenglonLibroVentas607.desdeRegistro(
    Map<String, dynamic> m, {
    DateTime? fecha,
  }) {
    final total = (m['total'] as num?)?.toDouble() ?? 0.0;
    final itbis = (m['itbis'] as num?)?.toDouble() ?? 0.0;
    final doc = (m['documento'] ?? m['ncf'] ?? '').toString().trim();
    final clienteRaw = (m['cliente'] ?? '').toString().trim();
    final rncRaw = m['clienteRncCedula'] ?? m['rncCedula'] ?? m['rnc'] ?? '';
    return RenglonLibroVentas607(
      fecha: fecha,
      documento: doc,
      clienteNombre: clienteRaw.isEmpty ? 'Consumidor Final' : clienteRaw,
      clienteRncCedula: rncRaw.toString().trim(),
      total: total,
      itbis: itbis,
      formaPago: (m['formaPago'] ?? '').toString().trim(),
    );
  }

  final DateTime? fecha;

  /// NCF (si existe); en su defecto, número de cotización.
  final String documento;
  final bool esCotizacion;
  final String clienteNombre;
  final String clienteRncCedula;

  /// Total facturado (bruto cobrado) en RD$.
  final double total;

  /// ITBIS trasladado (débito fiscal) en RD$.
  final double itbis;
  final String formaPago;

  /// Base gravada = total − ITBIS, redondeada a centenos.
  double get baseGravada => redondearCentenas(total - itbis);

  /// Cuadre renglón: base + ITBIS ≈ total (tolerancia RD$0.05).
  bool get cuadra => (baseGravada + itbis - total).abs() <= 0.05;
}

/// Renglón del libro de compras DGII 606 (costos · crédito fiscal de ITBIS).
class RenglonLibroCompras606 {
  const RenglonLibroCompras606({
    this.fecha,
    required this.ncf,
    this.numeroComprobante = '',
    required this.proveedorNombre,
    this.proveedorRnc = '',
    required this.baseGravada,
    required this.itbis,
    required this.total,
    this.condicionPago = '',
  });

  /// Adaptador desde el mapa que entrega
  /// `ReportesRepository.reporteCompras` / `reporte606`.
  factory RenglonLibroCompras606.desdeRegistro(
    Map<String, dynamic> m, {
    DateTime? fecha,
  }) {
    final total = (m['total'] as num?)?.toDouble() ?? 0.0;
    final itbis = (m['itbis'] as num?)?.toDouble() ?? 0.0;
    final ncf = (m['ncf'] ?? '').toString().trim();
    final documento = (m['documento'] ?? '').toString().trim();
    final proveedorRaw = (m['proveedor'] ?? '').toString().trim();
    final rncRaw = m['proveedorRnc'] ?? m['rnc'] ?? '';
    final fp = (m['formaPago'] ?? '').toString().trim();
    return RenglonLibroCompras606(
      fecha: fecha,
      ncf: ncf,
      numeroComprobante: documento,
      proveedorNombre: proveedorRaw.isEmpty ? 'Proveedor' : proveedorRaw,
      proveedorRnc: rncRaw.toString().trim(),
      baseGravada: redondearCentenas(total - itbis),
      itbis: itbis,
      total: total,
      condicionPago: fp,
    );
  }

  final DateTime? fecha;
  final String ncf;
  final String numeroComprobante;
  final String proveedorNombre;
  final String proveedorRnc;
  final double baseGravada;
  final double itbis;
  final double total;
  final String condicionPago;

  /// Cuadre renglón: base + ITBIS ≈ total (tolerancia RD$0.05).
  bool get cuadra => (baseGravada + itbis - total).abs() <= 0.05;
}

/// Totales de un libro (606 o 607) en RD$.
class TotalesLibro {
  const TotalesLibro({
    required this.cantidad,
    required this.baseGravada,
    required this.itbis,
    required this.total,
  });

  static const TotalesLibro cero = TotalesLibro(
    cantidad: 0,
    baseGravada: 0,
    itbis: 0,
    total: 0,
  );

  final int cantidad;
  final double baseGravada;
  final double itbis;
  final double total;

  bool get vacio => cantidad == 0;
}

/// Declaración mensual de ITBIS: débito fiscal (607 ventas) menos
/// crédito fiscal (606 compras).
class DeclaracionItbisMensual {
  const DeclaracionItbisMensual({
    required this.anio,
    required this.mes,
    required this.ventas,
    required this.compras,
  });

  final int anio;
  final int mes;

  /// Libro de ventas 607 → débito fiscal.
  final TotalesLibro ventas;

  /// Libro de compras 606 → crédito fiscal.
  final TotalesLibro compras;

  /// ITBIS debitado en ventas del mes.
  double get debitosFiscales => ventas.itbis;

  /// ITBIS acreditado en compras del mes.
  double get creditosFiscales => compras.itbis;

  /// Saldo neto: > 0 = ITBIS a pagar; < 0 = saldo a favor del contribuyente.
  double get saldoNeto => redondearCentenas(debitosFiscales - creditosFiscales);

  bool get esPagar => saldoNeto > 0.05;
  bool get esFavor => saldoNeto < -0.05;

  bool get vacio => ventas.vacio && compras.vacio;

  /// Clave DGII tipo YYYYMM.
  String get periodoYyyymm =>
      '$anio${mes.toString().padLeft(2, '0')}';
}
