import 'package:fiscogest_rd/features/comercial/domain/entities/promocion.dart';
import 'package:fiscogest_rd/features/comercial/domain/usecases/promocion/aplicar_promocion.dart';
import 'package:fiscogest_rd/features/comercial/domain/usecases/promocion/validar_promocion.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/producto.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/detalle_venta.dart';

/// Recalcula sobre el precio base para evitar acumular ofertas y descuentos.
List<DetalleVenta> resolverOfertasCaja({
  required List<DetalleVenta> detalles,
  required List<Promocion> promociones,
  required Map<int, Producto> productos,
  required Map<int, int?> categorias,
}) {
  final base = detalles.map((d) {
    if (!d.tieneOferta && (d.descuentoPorcentaje > 0 || d.montoDescuento > 0)) {
      return d;
    }
    final bruto = double.parse(
      (d.precioUnitario * d.cantidad).toStringAsFixed(2),
    );
    return DetalleVenta(
      id: d.id,
      productoId: d.productoId,
      cantidad: d.cantidad,
      precioUnitario: d.precioUnitario,
      subtotal: bruto,
      subtotalLinea: bruto,
      nombreProducto: d.nombreProducto,
      tasaImpuesto: d.tasaImpuesto,
    );
  }).toList();

  final lineas = base
      .map(
        (d) => LineaVenta(
          productoId: d.productoId,
          categoriaId: categorias[d.productoId],
          cantidad: d.cantidad,
          precioUnitario: d.precioUnitario,
        ),
      )
      .toList();

  final mejores = <int, ResultadoDescuento>{};
  for (final promocion in promociones) {
    final resultado = const AplicarPromocion().ejecutar(
      promocion: promocion,
      lineas: lineas,
    );
    for (final entrada in resultado.descuentosPorProducto.entries) {
      if (entrada.value >
          (mejores[entrada.key]?.descuentosPorProducto[entrada.key] ?? 0)) {
        mejores[entrada.key] = resultado;
      }
    }
  }

  return base.map((d) {
    final bruto = d.precioUnitario * d.cantidad;
    final mejor = mejores[d.productoId];
    final promocionDescuento =
        mejor?.descuentosPorProducto[d.productoId] ?? 0.0;
    final producto = productos[d.productoId];
    final especial = producto?.precioEspecial;
    final descuentoEspecial =
        producto != null &&
            producto.ofertaVigente &&
            especial != null &&
            especial > 0 &&
            especial < d.precioUnitario
        ? (d.precioUnitario - especial) * d.cantidad
        : 0.0;
    final usaEspecial = descuentoEspecial > promocionDescuento;
    final descuento = double.parse(
      (usaEspecial ? descuentoEspecial : promocionDescuento).toStringAsFixed(2),
    );
    if (descuento <= 0 || bruto <= 0) return d;
    final neto = double.parse(
      (bruto - descuento).clamp(0.0, bruto).toStringAsFixed(2),
    );
    return d.copyWith(
      subtotal: neto,
      subtotalLinea: neto,
      montoDescuento: descuento,
      descuentoPorcentaje: descuento / bruto * 100,
      ofertaId: usaEspecial ? -2 : mejor!.promocionId,
      ofertaNombre: usaEspecial ? 'Precio especial' : mejor!.nombrePromocion,
      precioOriginal: d.precioUnitario,
    );
  }).toList();
}
