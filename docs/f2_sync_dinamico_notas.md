# F2-7 · Sincronización del inventario dinámico

## Alcance de esta entrega

La app hace PUSH de tipos, atributos, vínculo producto-tipo y valores usando el cliente REST existente. No agrega dependencia de Supabase Flutter, no modifica Drift y no descarga datos de nube. Cada paso es independiente y tolera fallos según el patrón de `SyncEngine`.

## Orden de subida

Productos → tipos → atributos → vínculos y valores. Los cuatro destinos se validan como tablas de negocio en el cliente REST: cada fila debe incluir `negocio_id` y el cliente exige JWT vigente. Cada sincronizador vuelve a verificar la licencia operativa.

## Activación en Supabase

1. Revisar `docs/supabase_fase2_dinamico.sql` y ejecutarlo en SQL Editor.
2. Las cuatro tablas quedan con RLS activado y sin políticas de acceso; por diseño, eso deniega el acceso hasta que un administrador copie y adapte las políticas verificadas de `public.productos`.
3. Confirmar que las políticas restringen lectura y escritura al negocio autorizado y que la clave anon no obtiene permisos de escritura.
4. Iniciar sesión con conexión y verificar los pasos en el log del `SyncEngine`.

No activar escritura pública ni políticas basadas en `auth.uid()` sin verificar que el JWT del proyecto contiene la identidad y los claims que espera la política de productos. La app obtiene el JWT mediante su Edge Function y en este repositorio no está disponible la definición remota de sus claims/RLS.

## Mapeo del espejo

| Tabla local | Tabla remota | Conflicto |
|---|---|---|
| `tipos_producto_dinamicos` | `tipos_producto_dinamicos` | `negocio_id,id_local` |
| `atributos_producto_dinamicos` | `atributos_producto_dinamicos` | `negocio_id,id_local` |
| `producto_tipo_dinamico` | `producto_tipo_dinamico` | `negocio_id,producto_id_local` |
| `producto_atributos_dinamicos` | `producto_atributos_dinamicos` | `negocio_id,producto_id_local,atributo_id_local` |

Los IDs son de SQLite local. Por eso esta primera fase requiere un origen de escritura por negocio; dos instalaciones locales independientes pueden reutilizar esos números. No habilitar esta estrategia para escritura multi-dispositivo hasta migrar las claves a identificadores estables y definir una política de conflictos. El pull, el mapeo de IDs y el borrado remoto no están incluidos.

## Privacidad

Los valores personalizados se envían tal como están guardados. No almacenar contraseñas, secretos, datos financieros sensibles ni otros datos que el negocio no quiera subir a la nube. Los códigos/series de unidad física siguen fuera de estas tablas.

## Validación

```bash
flutter analyze --no-pub
flutter test test/core/contabilidad --no-pub
flutter test test/inventario --no-pub
```
