// F2-2 · Declaración mensual de ITBIS: débito (607 ventas) − crédito (606 compras).
// Servicio puro que consolida los dos libros del mismo período.
import 'package:fiscogest_rd/features/reportes/domain/models/declaracion_fiscal_models.dart';
import 'package:fiscogest_rd/features/reportes/domain/services/libro_compras_606.dart';
import 'package:fiscogest_rd/features/reportes/domain/services/libro_ventas_607.dart';

class DeclaracionItbisMensualServicio {
  const DeclaracionItbisMensualServicio._();

  static DeclaracionItbisMensual construir({
    required int anio,
    required int mes,
    required List<RenglonLibroVentas607> ventas,
    required List<RenglonLibroCompras606> compras,
  }) {
    if (anio < 2000 || mes < 1 || mes > 12) {
      throw ArgumentError('Período inválido: $anio-$mes');
    }

    final totalesVentas = LibroVentas607.consolidar(ventas);
    final totalesCompras = LibroCompras606.consolidar(compras);

    return DeclaracionItbisMensual(
      anio: anio,
      mes: mes,
      ventas: totalesVentas,
      compras: totalesCompras,
    );
  }
}
