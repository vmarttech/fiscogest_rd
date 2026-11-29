// F2-2 · Consolidación del libro de ventas DGII 607 (débito fiscal).
// Servicio puro: no toca repositorios ni UI; recibe renglones ya filtrados
// por la capa de aplicación (solo documentos facturados, sin anulados).
import 'package:fiscogest_rd/features/reportes/domain/models/declaracion_fiscal_models.dart';

class LibroVentas607 {
  const LibroVentas607._();

  /// Agrega base, ITBIS y total de los renglones válidos del mes.
  static TotalesLibro consolidar(List<RenglonLibroVentas607> renglones) {
    var base = 0.0;
    var itbis = 0.0;
    var total = 0.0;
    var validos = 0;

    for (final r in renglones) {
      if (r.total <= 0.0 && r.itbis <= 0.0) continue;
      base += r.baseGravada;
      itbis += r.itbis;
      total += r.total;
      validos++;
    }

    return TotalesLibro(
      cantidad: validos,
      baseGravada: redondearCentenas(base),
      itbis: redondearCentenas(itbis),
      total: redondearCentenas(total),
    );
  }
}
