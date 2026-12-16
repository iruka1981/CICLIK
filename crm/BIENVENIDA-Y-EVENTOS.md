# Bienvenida diferida y cierre automático de eventos

## Estado real

Implementado y probado localmente. **No activado en Supabase ni publicado en Vercel.**

La revisión automática rechazó incluso la consulta de definiciones de funciones reales por la prohibición de SQL en producción de `.github/copilot-instructions.md`. No se ha intentado eludir el rechazo. La conexión actual a Vercel devuelve cero proyectos, incluido el equipo ciclik1, y no permite identificar el despliegue existente. No se ha creado un proyecto alternativo ni cambiado dominios.

## Eventos

Se conserva la dirección del taller ya existente en `fix/direccion-taller-automaquillatge`. Se añade su fecha de cierre (`2026-11-21`) y una alternativa que toma la fecha de `<time datetime>` si falta el atributo. Al pasar la fecha, según Europe/Madrid, la tarjeta muestra FINALITZAT/FINALIZADO y pierde el enlace de inscripción. Se actualiza al cargar, al volver a la pestaña y cada minuto. El día del evento sigue abierto; el cierre se produce a las 00:00 del día siguiente. Se incrementa la versión de caché de la PWA.

## Bienvenida

`supabase-ciclik-welcome-delay.sql` es una **propuesta para revisión e instalación posterior**, no una migración aplicada. Añade metadatos de disponibilidad al libro sin modificar cantidades ni bloquear movimientos anteriores. La bienvenida nueva de 30, identificada con el concepto `Benvinguda a Ciclik`, se desbloquea en la siguiente medianoche de Madrid, no 24 horas después. Las demás entradas quedan disponibles inmediatamente.

Un trigger común impide que cualquier débito del libro gaste saldo pendiente: ropa, talleres o transferencias. Serializa los débitos por la misma clave de monedero. Se mantiene el libro como append-only; sus correcciones deben ser apuntes compensatorios. La RPC `ciclik_my_spendable_balance()` solo devuelve el resumen del usuario autenticado y respeta sus políticas RLS. No se concede acceso directo de escritura al navegador.

El cliente mantiene el saldo total e incorpora un aviso de saldo disponible, bienvenida pendiente y fecha de desbloqueo en CA/ES. Si la RPC no está instalada o falla, muestra que no puede verificar la disponibilidad y no inventa un saldo utilizable.

## Verificaciones realizadas

- `node tests/event-status.test.cjs`: 7 pruebas de eventos aprobadas.
- `node tests/welcome-ui.cjs`: Chromium sin peticiones externas, con respuestas ficticias; total, disponible, bloqueo, hora de Madrid, CA/ES, desbloqueo y error de RPC correctos.
- PostgreSQL 17.7 local, imagen oficial `postgres:17.7` (digest `sha256:2006493727bd5277eece187319af1ef82b4cf82cf4fc1ed00da0775b646ac2a4`), contenedor sin red: fixture ficticia, propuesta SQL y `tests/welcome-delay.sql` aprobados. Pruebas de invierno/verano y ambos cambios de hora; bienvenida previa intacta; no se puede falsear el desbloqueo; ingresos ordinarios disponibles; rechazo de gastos pendientes y de modificaciones del libro; consulta autenticada propia; permisos; gasto tras desbloqueo.
- `tests/welcome-concurrency.py`: dos conexiones concurrentes, 20 disponibles y dos débitos de 15: solo uno se confirma; saldo final 5.
- Sintaxis de los scripts JavaScript y JSON-LD y `git diff --check` correctos.

La fixture SQL es exclusivamente para una base local desechable. El script de concurrencia apunta explícitamente al socket Docker local, al contenedor de pruebas y a `ciclik_test_v2`.

## Antes de activar

1. Obtener la excepción expresa a la prohibición del repositorio y autorización para inspeccionar metadatos y aplicar esta regla en producción, sin cambiar importes ni saldos existentes.
2. Inspeccionar definiciones reales de `give_ciclik_welcome_bonus`, `ciclik_initialize_new_user`, `ciclik_process_clothes`, `ciclik_transfer`, `ciclik_private.charge_workshop`, sus triggers, RLS y grants. Confirmar concepto/cantidad de bienvenida y emisión única. **La clasificación por concepto es un contrato pendiente de verificar**, no un hecho confirmado contra la base real.
3. Verificar que todas las salidas usan apuntes negativos de `ciclik_transactions` y que su suma es la fuente de `ciclik_balances`; adaptar si hay otra fuente. Revisar si hay funciones que editen apuntes existentes antes de instalar el trigger append-only.
4. Inspeccionar y guardar definiciones/privilegios previos y preparar rollback sin eliminar metadatos de bloqueos vigentes. No reactivar el staging INACTIVE ni contratar recursos sin verificar que no genera gastos. Las pruebas locales no equivalen a validar el esquema real.
5. Aplicar solo el cambio revisado, comprobar metadatos de instalación y advisors, sin inventar usuarios ni hacer transferencias reales de prueba.
6. Recuperar acceso al proyecto existente de Vercel y publicar el commit exacto una vez instalada la RPC. No desplegar la interfaz de bienvenida antes de ese paso.

## Material para el mostrador

Carteles reconstruidos con 20 cuadros de texto independientes por diseño y ocho precios comprobados. Sus iconos están separados como elementos de imagen reemplazables. Conservan los precios propuestos y no incluyen la opción de accesorios a 1 € ni cambios de reglas sin confirmar.

- Euros: https://www.canva.com/d/ue5rG66kCntI2Ir
- Cicliks: https://www.canva.com/d/x0VrdL5CK9P_7Dk
- QR A4 de acceso y registro: https://www.canva.com/d/iCVq3QWCaMOtKiJ

El QR se generó por código y se decodificó con jsQR 1.4.0, comprobando la URL exacta `https://www.ciclik.com/#comunitat`.
