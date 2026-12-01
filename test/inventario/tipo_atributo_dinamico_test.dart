import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';

void main() {
  group('TipoProductoDinamico', () {
    test('copyWith conserva y reemplaza campos', () {
      const tipo = TipoProductoDinamico(
        id: 1,
        nombre: 'Electrónica',
        clave: 'electronica',
        activo: true,
      );
      final actualizado = tipo.copyWith(activo: false, descripcion: 'Gadgets');

      expect(actualizado.id, 1);
      expect(actualizado.activo, isFalse);
      expect(actualizado.descripcion, 'Gadgets');
      expect(tipo.esSistema, isFalse);
    });

    test('toJson/fromJson conserva valores', () {
      const tipo = TipoProductoDinamico(
        nombre: 'Repuestos',
        clave: 'repuestos',
        esSistema: true,
      );
      final vuelta = TipoProductoDinamico.fromJson(tipo.toJson());

      expect(vuelta.nombre, 'Repuestos');
      expect(vuelta.clave, 'repuestos');
      expect(vuelta.esSistema, isTrue);
    });
  });

  group('AtributoProductoDinamico', () {
    test('opciones separadas por coma limpian espacios', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Color',
        clave: 'color',
        tipoDato: AtributoProductoDinamico.opcionesTipo,
        opcionesJson: ' Rojo , Verde, Azul ',
      );

      expect(atributo.opciones, ['Rojo', 'Verde', 'Azul']);
      expect(atributo.esOpciones, isTrue);
    });

    test('opciones vacías devuelven una lista vacía', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Nota',
        clave: 'nota',
        tipoDato: AtributoProductoDinamico.texto,
      );

      expect(atributo.opciones, isEmpty);
    });

    test('copyWith permite cambiar requerido y orden', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 2,
        nombre: 'Garantía',
        clave: 'garantia',
      );
      final actualizado = atributo.copyWith(requerido: true, orden: 3);

      expect(actualizado.requerido, isTrue);
      expect(actualizado.orden, 3);
      expect(actualizado.tipoId, 2);
    });
  });
}
