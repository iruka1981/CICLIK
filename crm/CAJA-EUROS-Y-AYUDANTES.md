# Caja en euros y cuenta de ayudante

## Alcance

Nueva opción **Venta en euros / Venda en euros** en el panel operativo de `index.html`, tanto para `admin` como para `operator`. No se modifica la aplicación de CRM de consulta `admin.html`, que sigue siendo solo para administradores.

- Catálogo vigente del 19/12/2026: 8 categorías a 1, 3, 5, 8, 10, 12, 15 y 20 euros, según el cartel aprobado. Las tarifas iniciales quedan inactivas y se conservan para el historial.
- Carrito con cantidades y ocho precios fijos; importes enteros en céntimos.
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
- Verificación de servidor actual: 8 categorías activas; funciones instaladas; RLS en ventas y cuentas de ayudante; ejecución anónima denegada; sin lectura directa de ventas ni escritura directa de cuentas para el navegador.
- Las pruebas no crean cuentas, ventas ni abonos reales. La administradora gestiona la contraseña de su cuenta de ayudante desde la aplicación.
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

## Usuarios, colaboración y pantalla de ayudante

La administradora dispone de **Personas usuarias** en Administración: búsqueda literal por nombre o correo, páginas de 25 y ficha con preferencias y últimos 50 movimientos. Cada apertura de ficha registra únicamente actor, miembro y fecha. No se devuelven credenciales ni datos de autenticación; las direcciones internas de los accesos compartidos quedan ocultas.

La ficha permite **Abonar 90 Cicliks por colaboración** al usuario personal seleccionado. Requiere confirmación con nombre y fecha; importe fijo en servidor, fecha no futura, motivo breve sin datos sensibles. Un abono por persona y jornada; UUID de petición y bloqueos transaccionales evitan duplicaciones por reintento, doble pulsación o dos administradoras simultáneas. No hay abono automático por seleccionar persona. La instalación no concede ningún saldo real. Los Cicliks de colaboración están disponibles inmediatamente y el bloqueo de bienvenida sigue aplicándose solo a los nuevos 30 de bienvenida.

Los accesos de ayudante (rol `operator`, independientemente del correo) abren un inicio mínimo con **EL MEU QR / MI QR** y **OPERACIONS / OPERACIONES**. El QR se carga bajo demanda para el propio usuario autenticado mediante el diálogo existente. Operaciones muestra **ENTRADA / SORTIDA DE ROBA** y **CALCULADORA / VENDA EN EUROS**. La calculadora es la misma caja probada, con categorías, total, Bizum, efectivo y recuento. Todos los botones de este espacio usan mayúsculas y la misma familia tipográfica.

El inicio sigue reducido a QR/OPERACIONES. Dentro de operaciones hay un desplegable de MIEMBROS DE CICLIK ACTUALIZADOS, también disponible en administración, con botón de actualizar. La RPC `ciclik_staff_member_options` devuelve páginas de hasta 100 nombres e identificadores; el cliente carga todas las páginas sin almacenar la lista en localStorage. Solo acceden admin/operator. No devuelve correos, saldos ni fichas; elegir un nombre en ayudante no registra asistencia ni abona Cicliks. En administración la selección abre la ficha autorizada y auditada. Las fichas y los abonos de 90 siguen disponibles solo para administración. Las operaciones se registran con el acceso compartido autenticado; si se necesita atribución individual verificada deben usarse accesos personales separados.

`supabase-ciclik-admin-members.sql` añade las cinco RPC y tres tablas privadas con RLS sin acceso directo del navegador. La autorización se comprueba en servidor en cada llamada. Los registros de consulta y selección se purgan al superar 90 días cuando se produce la siguiente consulta o selección; no se elimina el historial contable de recompensas. HTTPS, roles y minimización de datos no requieren contratar una VPN. Estas medidas técnicas no sustituyen revisar avisos de privacidad, bases jurídicas y obligaciones de protección de datos.

Pruebas locales adicionales: `tests/admin-members-fixture.sql`, `tests/admin-members.sql`, `tests/admin-members-concurrency.py`, `tests/admin-members-ui.cjs`. PostgreSQL aislado sin red y datos ficticios; el navegador utiliza respuestas simuladas. El test de concurrencia utiliza el contenedor `ciclik-members-test` después de cargar fixtures, caja, migración y pruebas SQL.

Publicación: los commits se guardan y envían únicamente a `feature/crm-admin-panel-20261021`. El despliegue automático de esa rama es Preview. Actualizar `www.ciclik.com` requiere promover el despliegue verificado en Vercel con acceso al proyecto; no basta con que GitHub muestre un despliegue correcto de Preview. No modificar `main` para salvar una falta de acceso de Vercel.

Corrección de acceso: `tests/helper-role-ui.cjs` prueba el cargador real de roles con correos internos, personales y ausentes. `tests/service-worker.test.cjs` verifica navegación con versión actual en línea y copia de respaldo sin conexión; no intercepta Supabase. Caché de aplicación v8.

## Catálogo de ropa del 19/12/2026

`supabase-ciclik-clothing-catalog-20261219.sql` instala ocho categorías nuevas con valores 1, 3, 5, 8, 10, 15, 20 y 25 Cicliks según el cartel. Las ocho filas anteriores pasan a inactivas y se conservan sin cambiar sus nombres ni valores. Las operaciones históricas siguen vinculadas a sus categorías y sus valores de detalle originales. No se actualizan movimientos, saldos ni la caja en euros. Las nuevas operaciones toman los valores activos del servidor.

Pruebas: `tests/clothing-catalog.sql` comprueba aplicación idempotente, total de las ocho categorías (87), una operación de ejemplo (31) e historial intacto; `tests/clothing-ui.cjs` verifica cantidades, valores y respuesta de la RPC. `tests/member-options.sql` verifica roles, directorio mínimo y paginación; la prueba UI cubre más de 100 miembros tanto en ayudante como en administración.

## Precios en euros del 19/12/2026

`supabase-ciclik-euro-catalog-20261219.sql` activa las ocho categorías del segundo cartel a 1, 3, 5, 8, 10, 12, 15 y 20 euros. La tabla de Cicliks permanece independiente a 1, 3, 5, 8, 10, 15, 20 y 25. El catálogo anterior se conserva inactivo; los tickets guardan sus nombres e importes originales. La validación rechaza nuevas ventas con categorías o precios retirados, pero un reintento de una venta anterior confirmada sigue devolviendo su recibo original antes de validar el catálogo actual.

La interfaz conserva la petición pendiente ante fallos de red. Solo descarta la cesta si el servidor responde con un error de validación de categoría/precio que revierte la operación: recarga tarifas y pide revisar el cobro y volver a elegir prendas, sin recalcular el importe silenciosamente. `tests/euro-catalog-20261219.sql` y el caso de tarifas retiradas de `tests/euro-sales-ui.cjs` verifican este comportamiento. Ejemplo actual: dos camisetas (3 € cada una) y una chaqueta (12 €) suman 18 €.

## Correcciones de cantidades y destinatario

Al pulsar +/− en ropa se actualizan las cantidades y el total sin sustituir las filas o los botones: se mantienen el foco y el desplazamiento. La cantidad tiene un indicador de alto contraste y anuncio accesible; las filas seleccionadas se destacan.

Una recarga de permisos para la misma cuenta conserva al miembro identificado como destinatario y las cantidades. Los eventos SIGNED_IN/TOKEN_REFRESHED de una sesión que ya está cargada no reconstruyen el flujo. Cambiar de cuenta o perder permisos borra el destinatario. Se conserva la validación del miembro al confirmar, y la RPC recibe el identificador de ese miembro, nunca el del ayudante por defecto.

`tests/clothing-ui.cjs` comprueba tres pulsaciones seguidas, bajada a cero, foco, posición y desplazamiento a anchuras móvil/escritorio. `tests/clothes-member-session.cjs` reproduce el refresco de sesión y verifica el destinatario de la petición, la limpieza por cambio de cuenta/rol y los eventos de autenticación. Solo datos y RPC simulados: no abona Cicliks a personas reales.

Persistencia de posición en móvil: los controles de cantidad capturan la posición antes de que el navegador enfoque el botón y la restauran tras la actualización y en el siguiente fotograma si ha cambiado. Se limita a la pulsación; no bloquea el desplazamiento manual. Un refresco de perfil no ejecuta scrollIntoView cuando hay una operación visible. Se añade `tests/clothes-mobile-scroll.cjs`, que ejecuta el HTML, estilos y scripts completos con Supabase simulado y gestos táctiles, además de la prueba de salto de foco de 180 píxeles. La prueba completa también verifica que el arranque no invoque el actualizador de eventos antes de su definición.
