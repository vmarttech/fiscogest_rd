# Plano reutilizable: pagos con Supabase como backend

## Propósito

Usar el flujo de licencias PayPal de FiscoGest como referencia para integrar otro proveedor de pagos sin incluir credenciales privadas en Flutter. Flutter inicia el proceso; una Supabase Edge Function crea y confirma el pago; la base de datos registra el resultado y aplica el beneficio comercial.

Este documento describe la implementación que existe en el proyecto y establece requisitos adicionales para que otra IA adapte el patrón a un proveedor, producto o regla de negocio distintos.

## Cómo está implementado en FiscoGest

### Archivos de referencia

- `lib/features/licencias/data/paypal_service.dart`: cliente Flutter para invocar Supabase con la sesión autenticada. No contiene el secreto PayPal.
- `lib/features/licencias/presentation/pages/licencia_comprar_page.dart`: inicia el pedido, muestra el checkout y sincroniza la licencia después de la confirmación.
- `lib/features/licencias/presentation/pages/paypal_checkout_page.dart`: presenta la aprobación PayPal en un WebView e intercepta retorno/cancelación.
- `lib/features/licencias/domain/paypal_config.dart`: URLs de retorno para el WebView; no contiene credenciales.
- `supabase/functions/paypal-pago/index.ts`: creación y captura de órdenes, validación del usuario, verificación del importe y conexión con PayPal.
- `supabase/migraciones/2026120401_paypal_pago_seguro.sql`: tabla de pagos, permisos y función transaccional que activa la licencia.
- `supabase/config.toml`: exige JWT para invocar la función.
- `scripts/configurar_paypal_supabase.sh`: carga credenciales como secretos remotos y despliega la función. El archivo temporal se crea con permisos restringidos y se elimina al salir.
- `scripts/publicar_version.sh`: compila sin incluir credenciales PayPal como `--dart-define`.

### Recorrido del pago

1. Flutter renueva o recupera el JWT de la sesión del negocio.
2. Flutter envía a `paypal-pago` el plan y, si aplica, el identificador de una campaña. No envía un precio confiable ni una credencial PayPal.
3. La Edge Function valida el JWT con Supabase Auth, obtiene `negocio_id` y `username` de los metadatos autenticados y comprueba que el usuario siga activo en `public.usuarios`.
4. El servidor determina el precio del plan. Si hay descuento, vuelve a consultar la campaña vigente y valida elegibilidad y plan. El valor local de la pantalla no autoriza el cobro.
5. La Edge Function obtiene un token OAuth de PayPal usando `PAYPAL_CLIENT_ID` y `PAYPAL_SECRET` almacenados como secretos de Supabase, y crea la orden en modo `live` o `sandbox` según `PAYPAL_ENV`.
6. Se registra una orden pendiente en `public.pagos_paypal`. Flutter abre el enlace de aprobación que devolvió el servidor.
7. Al volver de PayPal, Flutter solicita la captura al backend. El backend consulta/captura con PayPal y verifica estado completado, moneda, importe y referencias de la orden contra el registro pendiente.
8. Solo después de verificar el cobro, el backend llama a `confirmar_pago_paypal`. La función SQL bloquea el registro, evita aplicar dos veces el mismo capture y actualiza conjuntamente el negocio, el pedido de licencia y el estado del pago.
9. Flutter vuelve a leer la licencia desde `public.negocios` y actualiza su base local. La interfaz no concede la licencia por su cuenta.

### Qué queda en cada lugar

| Lugar | Contenido |
| --- | --- |
| Flutter / APK | URL pública de Supabase, clave pública necesaria para la API, sesión del usuario, `order_id` y presentación del checkout. |
| Supabase Edge Function Secrets | `PAYPAL_CLIENT_ID`, `PAYPAL_SECRET`, `PAYPAL_ENV`. |
| Variables administradas por Supabase | `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`; se usan en servidor. Nunca copiar `service_role` a Flutter. |
| Base de datos | Orden externa, negocio, plan, importe, moneda, campaña, estado y capture ID; RLS habilitado y acceso restringido a servidor. |
| Proveedor de pagos | Procesa el pago usando las credenciales de la aplicación/merchant que se crearon en el portal del proveedor. Supabase las guarda de forma segura, pero no sustituye ni elimina la cuenta del proveedor. |

## Requisitos para adaptar el patrón

La IA que haga otra integración debe inspeccionar primero el flujo actual de ventas/licencias, autenticación, perfiles, base remota y sincronización local. Debe mantener la regla comercial y el método de pago existentes y modificar solo las capas necesarias.

1. **Definir el beneficio:** qué se activa al pagar, duración, renovación, reembolso, impuestos, moneda y qué ocurre si el pago se confirma pero la app queda sin conexión.
2. **Servidor como autoridad:** precio, producto, descuentos, moneda y elegibilidad se calculan o verifican en Edge Function; nunca confiar en el importe suministrado por el cliente.
3. **Aislar credenciales:** proveedor, API privada y `service_role` solo en secretos/servidor. Nunca en código fuente, archivo `.env` versionado, APK, `--dart-define`, registros o respuestas al cliente.
4. **Autenticar y autorizar:** validar JWT, vincular pedido al usuario y negocio correctos, comprobar estado/rol vigente y no aceptar un `negocio_id` arbitrario enviado por Flutter.
5. **Persistir antes de procesar:** guardar orden pendiente con referencia interna única, proveedor, importe calculado, moneda, estado y tiempos. Consultar siempre esa fila durante la captura.
6. **Verificar con el proveedor:** confirmar el estado final del cobro desde API servidor-servidor o webhook autenticado; comparar importe, moneda, comercio, orden, referencia interna y beneficiario.
7. **Aplicar de forma transaccional e idempotente:** actualizar pago y beneficio en una única transacción. Bloquear filas cuando corresponda, poner restricciones únicas sobre IDs externos/capturas e impedir duplicar cobros o concesiones.
8. **Cubrir recuperación:** contemplar cancelación, respuesta perdida, reintento, orden duplicada, captura ya completada, usuario que cierra la app y demora de sincronización. Para producción, usar clave de idempotencia del proveedor y webhook firmado cuando el proveedor lo permita.
9. **Proteger datos:** RLS activa; revocar acceso a `anon`/`authenticated` sobre tablas de pago; conceder solo al rol de servidor lo imprescindible; usar `SECURITY DEFINER` con `search_path` fijo y validar el rol autorizado dentro de la función SQL.
10. **Errores seguros:** devolver códigos de error controlados, traducirlos en la app y no exponer secretos, tokens, respuestas completas del proveedor ni detalles internos de SQL.
11. **Despliegue por etapas:** ejecutar migración en el proyecto correcto; configurar secretos del ambiente; desplegar función; probar con sandbox; compilar y publicar la app; activar `live` solo después de validar el flujo.
12. **Mantener una fuente de verdad:** si importes o límites aparecen tanto en TypeScript como en SQL, centralizarlos o comprobarlos para evitar que diverjan.

## Límites observados en la implementación actual

- La creación de órdenes tiene una protección de volumen (máximo de órdenes pendientes recientes), pero no una clave persistente de idempotencia para que dos solicitudes repetidas de creación devuelvan siempre la misma orden.
- El retorno del WebView inicia la captura; no se ve un webhook PayPal implementado. Una integración que requiera recuperación fiable aunque el usuario cierre la app debe agregar un webhook con verificación criptográfica y tratamiento idempotente.
- Los límites del plan están duplicados entre la Edge Function TypeScript y la función SQL; los precios se fijan en TypeScript y la app mantiene precios para mostrarlos. Si cambian planes, hay que sincronizar esas fuentes o moverlas a una única configuración autoritativa.
- Los planes, precios y campos de `pedidos_licencia` de la migración son propios de FiscoGest. No copiarlos literalmente a otro sistema sin inspeccionar su esquema y reglas.
- Para validar comercialmente la integración se debe probar cancelación, doble solicitud, respuesta perdida después de captura, capture repetido, importe/moneda alterados, campaña vencida y refresco de licencia. Un análisis estático por sí solo no valida una transacción real.

## Secuencia de entrega

1. Presentar el mapa de archivos y los supuestos antes de editar.
2. Preparar migración SQL reversible/idempotente acorde al esquema real.
3. Implementar Edge Function y secretos requeridos, con autenticación y autorización.
4. Conectar el cliente Flutter a la función y eliminar llamadas directas al proveedor desde la app.
5. Adaptar checkout, cancelación, errores, refresco y navegación sin alterar otras reglas comerciales.
6. Analizar Dart/TypeScript/SQL y probar sandbox, incluyendo reintentos y doble captura.
7. Entregar los archivos, los pasos exactos para Supabase y el comando de compilación sin secretos.
8. No afirmar que el pago está en producción hasta confirmar migración, secretos, despliegue, prueba en sandbox y publicación de la app.

## Prompt listo para otra IA

> Analiza este proyecto y diseña una integración de pagos siguiendo el patrón documentado en `docs/plano_integracion_pagos_backend_supabase.md` y la referencia existente de PayPal. Primero identifica el proveedor solicitado, el flujo comercial actual, la autenticación, las tablas y los efectos del pago. No cambies nada hasta presentar el mapa de componentes y los riesgos. Luego implementa el flujo completo con Supabase Edge Functions como única ubicación de credenciales privadas: el cliente Flutter solo debe enviar identificadores de producto/plan, invocar la función con su JWT, mostrar el checkout y refrescar el estado desde el servidor. El servidor debe calcular el importe, autorizar negocio y usuario, crear y persistir una orden pendiente, confirmar el estado directamente con el proveedor, verificar comercio, importe, moneda y referencias, y activar el beneficio en una transacción idempotente. Usa RLS y privilegios mínimos; no incluyas secretos en código, APK, `.env` versionado, argumentos de compilación, logs ni respuestas al cliente. Implementa recuperación ante doble solicitud, reintento, respuesta perdida, cancelación y cierre de la app; agrega webhook firmado e idempotencia del proveedor cuando estén disponibles. Inspecciona el esquema antes de crear SQL y adapta todas las reglas, importes, límites y estados a este producto; no copies los valores de FiscoGest. Presenta una lista de archivos, migración y secretos antes de despliegue, prueba primero en sandbox y no declares producción hasta comprobar cada etapa. Respeta los cambios existentes y no edites módulos ajenos al pago.
