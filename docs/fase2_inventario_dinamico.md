# Fase 2 · Inventario dinámico

## Alcance

La Fase 2 agrega clasificación y atributos configurables a los productos y mantiene compatibles los productos que no usan esta función. Los datos se guardan localmente con Drift/SQLite; la sincronización de estas cuatro tablas con Supabase no forma parte de esta fase.

La base local registra las tablas `tipos_producto_dinamicos`, `atributos_producto_dinamicos`, `producto_tipo_dinamico` y `producto_atributos_dinamicos` en el esquema v96.

## Uso en la aplicación

1. En Inventario, abre **Tipos y atributos personalizados**.
2. Crea un tipo, por ejemplo “Repuestos”, con una clave única en minúsculas.
3. Abre el tipo y crea sus atributos. Cada atributo tiene nombre, clave, tipo de dato, orden y condición de obligatorio. Los tipos admitidos son texto, número, fecha, Sí/No y opciones.
4. En Registrar o Editar producto, selecciona el tipo y completa los campos que correspondan.
5. Al guardar un producto editado, los valores existentes se vuelven a cargar. Cambiar de tipo permite escoger otra clasificación antes de guardar.

Los atributos opcionales vacíos no crean un registro de valor. Si se quita el tipo del producto, la transacción elimina la asignación y sus valores. Al cambiar a otro tipo, se eliminan los valores del tipo anterior. Guardar un producto sin tipo sigue el flujo habitual.

Los tipos y atributos se desactivan en lugar de borrarse. Los valores guardados para atributos inactivos se conservan al actualizar otros atributos del mismo tipo. Un producto que ya tenía asignado un tipo posteriormente desactivado conserva su asignación y valores; no se puede asignar ese tipo a otro producto.

## Validación y persistencia

- El formulario valida campos obligatorios, números finitos, fechas, opciones existentes y respuestas Sí/No.
- La asociación de tipo y el guardado de valores de atributos ocurren en una misma transacción local. Una falla revierte ambas operaciones.
- El registro principal del producto se guarda en una transacción separada. Si el guardado de atributos falla después, el formulario informa que el producto quedó guardado y conserva su identificador para que el reintento lo actualice en vez de insertar un duplicado.
- Los valores de texto admiten hasta 2,000 caracteres.
- La clave de cada tipo es única; la clave de un atributo es única dentro de su tipo. Los tipos de sistema no se pueden renombrar ni desactivar desde la interfaz.

## Rutas

| Ruta | Función |
| --- | --- |
| `/inventario/tipos-dinamicos` | Administrar tipos de producto |
| `/inventario/atributos-dinamicos/:tipoId` | Administrar atributos de un tipo |

Ambas pantallas están disponibles desde Inventario y se adaptan a móvil. La pantalla de atributos conserva el retorno al listado de tipos.

La administración de tipos muestra una guía breve para explicar la relación entre tipos, atributos y productos. En la pantalla de atributos, la acción **Nuevo atributo** pasa debajo del título en anchos menores a 520 px. Los diálogos liberan sus controladores después del cierre visual del formulario para evitar errores de ciclo de vida. El orden del atributo se convierte con parseo seguro; el formulario de producto conserva visible una opción anterior que ya no está disponible y pide reemplazarla antes de guardar.

## Archivos principales

- `lib/features/inventario/domain/entities/tipo_producto_dinamico.dart`
- `lib/features/inventario/domain/entities/atributo_producto_dinamico.dart`
- `lib/features/inventario/data/repositories/valores_atributos_repository.dart`
- `lib/features/inventario/presentation/providers/inventario_dinamico_providers.dart`
- `lib/features/inventario/presentation/pages/tipos_producto_dinamicos_page.dart`
- `lib/features/inventario/presentation/pages/atributos_producto_dinamicos_page.dart`
- `lib/features/inventario/presentation/pages/nuevo_producto_page.dart`
- `lib/core/navigation/app_router.dart`

## Verificación

Pruebas puras de entidades:

```bash
flutter test test/inventario --no-pub
```

Regresión general y de contabilidad:

```bash
flutter analyze --no-pub
flutter test test/core/contabilidad --no-pub
```

Estas pruebas cubren contratos y normalización de entidades. La persistencia Drift se debe verificar adicionalmente en una base local de prueba o durante la validación de la aplicación; las pruebas puras no sustituyen esa comprobación.

## Respaldo y reversión

Los cambios del código deben revertirse de forma selectiva con el sistema de control de versiones, revisando antes el diff para no eliminar trabajo ajeno a esta fase. Los scripts de aplicación externa pueden crear respaldos `*.bak_<fecha_hora>`; esta implementación manual no generó respaldos automáticos de los archivos Dart.

Antes de retirar tablas o migraciones de una instalación que ya tenga datos, respalda la base local del negocio. Revertir la interfaz no borra los datos; retirar las tablas sin migrar o exportar sus registros sí los perdería. La instalación existente debe conservar las migraciones de Drift que permiten abrir el esquema v96.
