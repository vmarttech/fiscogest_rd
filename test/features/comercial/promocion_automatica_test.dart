import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/comercial/domain/entities/promocion.dart';
import 'package:fiscogest_rd/features/comercial/domain/usecases/promocion/aplicar_promocion.dart';
import 'package:fiscogest_rd/features/comercial/domain/usecases/promocion/validar_promocion.dart';

void main() {
  test('aplica el porcentaje solo a productos incluidos', () {
    const promo = Promocion(
      id: 1, nombre: 'Oferta', descripcion: '', tipo: 'porcentaje',
      valor: 20, productoIds: [10],
    );
    final resultado = const AplicarPromocion().ejecutar(
      promocion: promo,
      lineas: const [
        LineaVenta(productoId: 10, cantidad: 2, precioUnitario: 100),
        LineaVenta(productoId: 20, cantidad: 1, precioUnitario: 100),
      ],
    );
    expect(resultado.montoDescuento, 40);
    expect(resultado.descuentosPorProducto, {10: 40});
  });

  test('la fecha final incluye todo el día elegido', () {
    final promo = Promocion(
      id: 1, nombre: 'Oferta', descripcion: '', tipo: 'porcentaje', valor: 10,
      fechaInicio: DateTime(2026, 12, 1), fechaFin: DateTime(2026, 12, 2),
    );
    expect(promo.estaVigente(DateTime(2026, 12, 2, 23, 59)), isTrue);
    expect(promo.estaVigente(DateTime(2026, 12, 3)), isFalse);
  });
}
