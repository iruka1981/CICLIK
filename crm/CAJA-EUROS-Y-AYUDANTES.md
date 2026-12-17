# Caja en euros y cuenta de ayudante

## Alcance

Nueva opción **Venta en euros / Venda en euros** en el panel operativo de `index.html`, tanto para `admin` como para `operator`. No se modifica la aplicación de CRM de consulta `admin.html`, que sigue siendo solo para administradores.

- Catálogo final de 12 categorías: 1, 3, 5, 10, 10, 10, 12, 18, 25 y 30 euros; bolsos/calzado especiales entre 15 y 25 euros según etiqueta.
- Carrito con cantidades y precios especiales; importes enteros en céntimos.
- Confirmación manual de cobro por Bizum o efectivo. No existe conexión bancaria, cargo automático ni devolución automática.
- Recuento por fecha de Madrid, separado por método, número de ventas y prendas.
- Anulación auditada con motivo; un operador solo anula ventas de su cuenta del día actual. El administrador puede anular cualquier venta.
- Dos dispositivos de una misma cuenta mantienen carritos independientes. Cada venta tiene UUID propio. Los reintentos reutilizan el UUID y payload, evitando duplicados. El ticket pendiente se conserva por pestaña en sessionStorage, sin contraseñas.
- El resumen se calcula en servidor sobre las ventas activas; nunca se sobrescribe un contador compartido. Se muestran las 200 ventas más recientes, pero el total comprende todas las del día.
- No se escriben movimientos, saldos ni valores de ropa de Cicliks. Tampoco se descuenta inventario ni se genera una recompensa por pagar en euros.

## Ayudante

Se utiliza el rol existente `operator` para que siga funcionando la entrada/salida de ropa. Se ocultan las opciones de conversión de Cicliks físicos y movimientos globales reservadas a administración.

La administradora puede crear `ayudante` y escoger una contraseña de 12–128 caracteres en la pantalla, o restablecer la contraseña de una cuenta de ayudante que ya haya creado. No se piden contraseñas en el chat.

El nombre se traduce internamente a `ayudante@helpers.ciclik.invalid`, un identificador de Auth sin buzón real. No se envían correos a una dirección inventada. La cuenta la crea el servicio protegido de Supabase con confirmación administrativa. La recuperación de contraseña del ayudante corresponde a la administradora; no al correo.

El servicio `manage-helper` valida JWT y consulta el rol real `admin` en cada llamada. Solo crea cuentas nuevas con rol `operator`. El restablecimiento se limita a las cuentas presentes en `ciclik_helper_accounts` y que continúen siendo operadores. No concede poderes de administración ni permite restablecer contraseñas de cuentas ajenas a ese registro. La clave de servicio solo existe como variable de entorno de Supabase, nunca en el navegador.

Se permite el origen principal y el alias de preview conocido del proyecto; otros orígenes requieren añadirlos a `CICLIK_HELPER_ALLOWED_ORIGINS` en el servidor. No hay comodines. Nunca almacenar ni registrar contraseñas.

La salida de sesión de los operadores usa scope local para no cerrar la sesión del otro dispositivo. Ambos trabajan bajo la misma identidad y no se distingue cuál de las dos personas hizo una operación. No se han alterado las políticas de sesiones de Supabase; la simultaneidad de sesiones reales deberá comprobarse cuando la administradora cree la cuenta y entre en ambos dispositivos.

## Estado de activación

- Migración `euro_sales_register_and_managed_helper_accounts`: aplicada en CICLIK, solo tablas nuevas y funciones para esta función; no se modificaron usuarios o saldos existentes.
- Edge Function `manage-helper`: ACTIVE, versión 1, `verify_jwt=true`.
- Verificación de servidor: 12 categorías; funciones instaladas; RLS en ventas y cuentas de ayudante; ejecución anónima denegada; sin lectura directa de ventas ni escritura directa de cuentas para el navegador.
- No se ha creado ninguna cuenta real de ayudante, ni ventas reales de prueba. La administradora elegirá su contraseña desde la aplicación.
- La web debe publicarse desde la rama de desarrollo. La conexión de Vercel todavía devuelve cero proyectos, por lo que un push solo garantiza crear el despliegue que configure la integración Git; no garantiza promoverlo a producción.

## Pruebas

PostgreSQL 17.7 local, contenedor `ciclik-cash-test` sin red:

1. `tests/euro-sales-fixture.sql`: base ficticia, roles y usuarios simulados.
2. `supabase-ciclik-euro-sales.sql`: instalación de las tablas y funciones nuevas.
3. `tests/euro-sales.sql`: restricciones de acceso, total 28 euros, precios del servidor, rangos especiales, cantidades inválidas, idempotencia, anulaciones y comprobación de que el libro de Cicliks sigue vacío.
4. `tests/euro-sales-concurrency.py`: dos conexiones de la misma cuenta generan dos ventas distintas; dos reintentos de una venta producen un ticket, no dos.

Navegador local y lógica del servicio:

- `node tests/euro-sales-ui.cjs`: importes, entrada con alias, dos dispositivos, carrito independiente, reintento tras perder la respuesta, controles de ayudante, precios especiales, móvil/escritorio y limpieza al cerrar sesión. Backend simulado, sin tráfico real.
- `node --test tests/helper-handler.test.mjs`: 5 pruebas de creación autorizada, rechazo de operador, token/origen/contraseña inválidos y prevención de restablecer otra clase de cuenta. Admin API simulada: no crea usuarios reales.
- `node tests/profile-navigation.cjs`: navegación anterior sigue correcta.
- Revisión de sintaxis JavaScript/JSON-LD y `git diff --check`.

Advisors: las tablas privadas nuevas tienen RLS sin políticas de acceso directo intencionadamente (INFO), y las cuatro RPC nuevas son SECURITY DEFINER autenticadas con control explícito admin/operator (WARN esperado). No hay nuevas funciones ejecutables por anon. Los avisos previos ajenos a la caja no se han modificado.

## Dependencia y publicación

El cliente reutiliza el SDK existente del sitio. La Edge Function fija `@supabase/supabase-js` a 2.49.8. No se han contratado servicios ni habilitado planes de pago. El registro no sustituye un comprobante fiscal ni verifica la llegada de dinero al banco.
