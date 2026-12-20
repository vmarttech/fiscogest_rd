import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/promocion.dart';
import 'package:fiscogest_rd/features/ventas/domain/entities/detalle_venta.dart';
import 'package:fiscogest_rd/features/ventas/domain/services/resolver_ofertas_caja.dart';

void main() {
  const linea = DetalleVenta(
    productoId: 10,
    cantidad: 2,
    precioUnitario: 100,
    subtotal: 200,
  );
  const promo = Promocion(
    id: 1,
    nombre: 'Oferta',
    descripcion: '',
    tipo: 'porcentaje',
    valor: 20,
    productoIds: [10],
  );

  test('la oferta sustituye el descuento manual fijo o porcentual', () {
    for (final manual in [
      linea.copyWith(ofertaId: -1, montoDescuento: 30, subtotal: 170),
      linea.copyWith(
        ofertaId: -1,
        descuentoPorcentaje: 10,
        montoDescuento: 20,
        subtotal: 180,
      ),
    ]) {
      final resultado = resolverOfertasCaja(
        detalles: [manual],
        promociones: [promo],
        productos: {},
        categorias: {},
      ).single;
      expect(resultado.tieneOferta, isTrue);
      expect(resultado.ofertaId, 1);
      expect(resultado.montoDescuento, 40);
      expect(resultado.subtotal, 160);
    }
  });

  test('las ofertas de distintos productos se aplican independientemente', () {
    const otra = Promocion(
      id: 2,
      nombre: 'Otra',
      descripcion: '',
      tipo: 'montoFijo',
      valor: 15,
      productoIds: [20],
    );
    final resultado = resolverOfertasCaja(
      detalles: [
        linea,
        const DetalleVenta(
          productoId: 20,
          cantidad: 1,
          precioUnitario: 100,
          subtotal: 100,
        ),
      ],
      promociones: [promo, otra],
      productos: {},
      categorias: {},
    );
    expect(resultado.map((d) => d.subtotal), [160, 85]);
  });

  test(
    'sin oferta conserva el descuento manual y al vencer restaura el precio',
    () {
      final manual = linea.copyWith(
        ofertaId: -1,
        montoDescuento: 15,
        subtotal: 185,
      );
      expect(
        resolverOfertasCaja(
          detalles: [manual],
          promociones: [],
          productos: {},
          categorias: {},
        ).single.subtotal,
        185,
      );
      final aplicada = resolverOfertasCaja(
        detalles: [linea],
        promociones: [promo],
        productos: {},
        categorias: {},
      );
      final vencida = resolverOfertasCaja(
        detalles: aplicada,
        promociones: [],
        productos: {},
        categorias: {},
      ).single;
      expect(vencida.subtotal, 200);
      expect(vencida.tieneOferta, isFalse);
    },
  );
}
