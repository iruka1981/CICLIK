# Bienvenida diferida y cierre automático de eventos

## Estado real · 16 de diciembre de 2026

**Regla de bienvenida activada y verificada en Supabase CICLIK** mediante la migración `welcome_credits_available_next_madrid_day`, con autorización expresa del propietario para exceptuar la prohibición de SQL del repositorio. La web todavía no se ha publicado: Vercel devuelve cero proyectos accesibles en el equipo ciclik1. No se ha creado un proyecto alternativo ni cambiado dominios.

La primera propuesta fue rechazada por revisión automática por incluir inmutabilidad global del libro y retirada de permisos de tabla. Se sustituyó por una alternativa de alcance reducido, probada de nuevo y aprobada: trigger BEFORE INSERT y permisos solo para las funciones nuevas. **Se mantienen sin cambios las reglas de edición y los permisos existentes de las tablas.** No se modificaron usuarios ni cantidades de movimientos anteriores.

Se inspeccionaron exclusivamente metadatos/definiciones, no se crearon usuarios de prueba ni se ejecutaron pagos reales en producción.

## Eventos

Se conserva la dirección del taller ya existente en `fix/direccion-taller-automaquillatge`. Se añade su fecha de cierre (`2026-11-21`) y una alternativa que toma la fecha de `<time datetime>` si falta el atributo. Al pasar la fecha, según Europe/Madrid, la tarjeta muestra FINALITZAT/FINALIZADO y pierde el enlace de inscripción. Se actualiza al cargar, al volver a la pestaña y cada minuto. El día del evento sigue abierto; el cierre se produce a las 00:00 del día siguiente. Se incrementa la versión de caché de la PWA.

## Bienvenida

`supabase-ciclik-welcome-delay.sql` contiene la regla aplicada. Añade metadatos de disponibilidad al libro sin modificar cantidades ni bloquear movimientos anteriores. La bienvenida nueva de 30, identificada por el tipo estable `welcome`, se desbloquea en la siguiente medianoche de Madrid, no 24 horas después. Las demás entradas quedan disponibles inmediatamente.

Un trigger común impide que cualquier débito del libro gaste saldo pendiente: ropa, talleres o transferencias. Serializa los débitos por la misma clave de monedero. No se cambian las vías existentes de UPDATE/DELETE ni los permisos de las tablas. Las políticas RLS existentes solo conceden lectura al navegador. La RPC `ciclik_my_spendable_balance()` solo devuelve el resumen del usuario autenticado y respeta sus políticas RLS. No se concede acceso directo de escritura al navegador.

El cliente mantiene el saldo total e incorpora un aviso de saldo disponible, bienvenida pendiente y fecha de desbloqueo en CA/ES. Si la RPC no está instalada o falla, muestra que no puede verificar la disponibilidad y no inventa un saldo utilizable.

## Verificaciones realizadas

- `node tests/event-status.test.cjs`: 7 pruebas de eventos aprobadas.
- `node tests/welcome-ui.cjs`: Chromium sin peticiones externas, con respuestas ficticias; total, disponible, bloqueo, hora de Madrid, CA/ES, desbloqueo y error de RPC correctos.
- PostgreSQL 17.7 local, imagen oficial `postgres:17.7` (digest `sha256:2006493727bd5277eece187319af1ef82b4cf82cf4fc1ed00da0775b646ac2a4`), contenedor sin red: fixture ficticia, propuesta SQL y `tests/welcome-delay.sql` aprobados. Pruebas de invierno/verano y ambos cambios de hora; bienvenida previa intacta; no se puede falsear el desbloqueo; ingresos ordinarios disponibles; rechazo de gastos pendientes; consulta autenticada propia; permisos; gasto tras desbloqueo.
- `tests/welcome-concurrency.py`: dos conexiones concurrentes, 20 disponibles y dos débitos de 15: solo uno se confirma; saldo final 5.
- Sintaxis de los scripts JavaScript y JSON-LD y `git diff --check` correctos.

La fixture SQL es exclusivamente para una base local desechable. El script de concurrencia apunta explícitamente al socket Docker local, al contenedor de pruebas y a `ciclik_test_v3`.

## Validación del esquema real e instalación

Se verificó que ambas funciones de alta (`ciclik_initialize_new_user` y `give_ciclik_welcome_bonus`) emiten 30 con tipo `welcome`. El alta anidada se probó localmente con copias de esas funciones: se crea monedero y se registra una sola bienvenida. Una descripción traducida no altera el bloqueo.

Se verificó que `ciclik_balances` es una vista de la suma del libro, que las salidas de ropa, transferencias y talleres insertan débitos en él, y que ya existe un guard de saldo con el mismo lock `ciclik_wallet:`. Se conserva ese guard. La protección nueva añade la disponibilidad sin sustituir las RPC existentes.

Después de instalar se comprobaron: columna `spendable_after`, trigger BEFORE INSERT, RPC propia, EXECUTE denegado a anon y a authenticated para el guard privado, EXECUTE permitido a authenticated para su RPC, y medianoches correctas de invierno y verano. No se hicieron escrituras de prueba sobre datos reales.

Los avisos de seguridad de Supabase son los mismos anteriores al cambio: no se añadió ningún aviso nuevo. Se mantienen pendientes fuera de este alcance el search_path mutable de `set_member_profiles_updated_at`, EXECUTE anónimo de `give_ciclik_welcome_bonus` y protección de contraseñas filtradas. Referencias: https://supabase.com/docs/guides/database/database-linter?lint=0011_function_search_path_mutable y https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable .

Para reproducir el alta en la fixture local, instalar después de las pruebas base `tests/fixtures/welcome-signup-tables.sql`, `tests/fixtures/welcome-signup-functions.sql` y `tests/welcome-signup.sql`. Esas copias son fixtures locales; no se usan como migración de las funciones reales.

## Pendiente de publicación

Recuperar acceso al proyecto existente de Vercel `cik1`, equipo `ciclik1`, y publicar el commit exacto de la rama de desarrollo. No modificar main, crear proyectos alternativos ni cambiar dominios.

No retirar la protección ni borrar `spendable_after` como rollback mientras haya bienvenidas pendientes: supondría liberar saldo anticipadamente. Si hay una incidencia de interfaz, se puede revertir solo la web manteniendo la regla de servidor y sus metadatos.

## Material para el mostrador

Carteles reconstruidos con 20 cuadros de texto independientes por diseño y ocho precios comprobados. Sus iconos están separados como elementos de imagen reemplazables. Conservan los precios propuestos y no incluyen la opción de accesorios a 1 € ni cambios de reglas sin confirmar.

- Euros: https://www.canva.com/d/ue5rG66kCntI2Ir
- Cicliks: https://www.canva.com/d/x0VrdL5CK9P_7Dk
- QR A4 de acceso y registro: https://www.canva.com/d/iCVq3QWCaMOtKiJ

El QR se generó por código y se decodificó con jsQR 1.4.0, comprobando la URL exacta `https://www.ciclik.com/#comunitat`.
