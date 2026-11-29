// F2-2 · Consolidación del libro de compras DGII 606 (crédito fiscal).
// Servicio puro: la capa de aplicación excluye borradores y anuladas antes
// de entregar los renglones aquí.
import 'package:fiscogest_rd/features/reportes/domain/models/declaracion_fiscal_models.dart';

class LibroCompras606 {
  const LibroCompras606._();

  /// Reconoce compra a crédito por forma de pago o condición de pago.
  static bool esCredito(String formaPago, [String condicionPago = '']) {
    final fp = formaPago.toLowerCase().trim();
    final cp = condicionPago.toLowerCase().trim();
    const variantesCredito = {'credito', 'crédito', 'creditos', 'créditos'};
    return variantesCredito.contains(fp) ||
        variantesCredito.contains(cp) ||
        cp.contains('credito') ||
        cp.contains('crédito');
  }

  /// Agrega base, ITBIS y total de los renglones válidos del mes.
  static TotalesLibro consolidar(List<RenglonLibroCompras606> renglones) {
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
