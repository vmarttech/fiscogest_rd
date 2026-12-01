import 'package:flutter_test/flutter_test.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/atributo_producto_dinamico.dart';
import 'package:fiscogest_rd/features/inventario/domain/entities/tipo_producto_dinamico.dart';

void main() {
  group('Normalización de valores de atributos', () {
    test('limpia espacios y elementos vacíos de opciones CSV', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Estado',
        clave: 'estado',
        tipoDato: AtributoProductoDinamico.opcionesTipo,
        opcionesJson: ' Nuevo , , Usado ,  Reacondicionado  ',
      );

      expect(atributo.opciones, ['Nuevo', 'Usado', 'Reacondicionado']);
    });

    test('lee opciones JSON y elimina elementos vacíos', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Tamaño',
        clave: 'tamano',
        tipoDato: AtributoProductoDinamico.opcionesTipo,
        opcionesJson: '["Pequeño", "", "Grande"]',
      );

      expect(atributo.opciones, ['Pequeño', 'Grande']);
    });

    test('tipo de texto no expone lista de opciones', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Descripción',
        clave: 'descripcion',
        tipoDato: AtributoProductoDinamico.texto,
      );

      expect(atributo.esOpciones, isFalse);
      expect(atributo.opciones, isEmpty);
    });
  });

  group('Reglas de tipos y atributos', () {
    test('el tipo de sistema queda activo por defecto', () {
      const tipo = TipoProductoDinamico(
        nombre: 'General',
        clave: 'general',
        esSistema: true,
      );

      expect(tipo.esSistema, isTrue);
      expect(tipo.activo, isTrue);
    });

    test('el atributo usa orden cero y no es obligatorio por defecto', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Nota',
        clave: 'nota',
      );

      expect(atributo.orden, 0);
      expect(atributo.requerido, isFalse);
    });

    test('las opciones vacías se guardan como una lista vacía', () {
      const atributo = AtributoProductoDinamico(
        tipoId: 1,
        nombre: 'Color',
        clave: 'color',
        tipoDato: AtributoProductoDinamico.opcionesTipo,
      );

      expect(atributo.opciones, isEmpty);
    });
  });
}
