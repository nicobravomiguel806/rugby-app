# Modelo de dominio · fuente de verdad de las reglas

Las reglas se describen aquí en lenguaje natural. El código de Swift y Kotlin las implementa y los tests (mismo CP-xxx en ambas plataformas) las verifican.

## 0. Alcance nacional: Asociación, ligas y equipos
- La app es **nacional y multi-liga**: cubre todas las ligas, equipos y partidos de la Asociación Mexicana de Rugby, de cualquier modalidad y rama.
- Jerarquía: **Asociación → ligas (comunidades) → equipos**. En los datos, una liga es una comunidad (`communities`).
- Los **datos deportivos** (equipos, torneos, partidos, resultados, tablas y estadísticas) son visibles para cualquier usuario autenticado, sea de la liga que sea.
- Los **datos personales** siguen restringidos por rol (sección 1).
- Un **aficionado** no necesita pertenecer a una liga.
- Un **jugador o staff** entra a una liga por una **solicitud que aprueba el Director de esa liga**. Nadie elige ni cambia por su cuenta la liga de su perfil (AT-18).

## 1. Perfiles y permisos
- **Columnas que definen permisos (C-03, ronda 2 de seguridad, PO 2026-11-17).** Las columnas que definen permisos (la **liga del equipo**; la **persona**, el **equipo** y el **rol** de una afiliación) son **inmutables desde la app**. Los cambios legítimos solo los hace soporte con `service_role`. Resolver una afiliación solo cambia su estado y quién la resolvió; para otra persona, otro equipo u otro rol se pide una afiliación nueva.
- **Tipos de perfil (C-03).** Un perfil tiene uno o varios tipos: fan, jugador, entrenador, manager, médico, árbitro y padre/tutor. Fan viene marcado por defecto y se puede desmarcar si se elige otro; siempre queda al menos uno. Los tipos son **declarativos y no dan permisos**: cualquiera puede marcarse árbitro o médico. Los permisos reales llegan al validarse con un equipo o con un administrador (A-01 a A-03): por ejemplo, ver datos médicos exige ser médico aprobado de un equipo, no tener el tipo médico.
- Un **menor** (menos de 18 años) solo es visible para él mismo, sus tutores aprobados, el staff aprobado de su equipo y los administradores de su comunidad.
- La tutela la solicita el tutor y la **valida un administrador**; nadie se aprueba a sí mismo.
- Los **datos médicos** los ven el propio jugador, sus tutores y el médico de su equipo. Un registro médico no se edita: se corrige con uno nuevo.
- **Afiliación de médico (C-03, H-1 de seguridad, PO 2026-11-17).** La membresía de **médico** en un equipo la aprueba un **administrador de la liga del equipo** (MasterUser o Director), nunca el staff del equipo. Nadie resuelve su propia solicitud de afiliación, y el rol de una afiliación ya aprobada no se cambia desde la app: para otro rol se pide una afiliación nueva. Así el permiso de médico (ver datos médicos) no depende solo del equipo.
- Jerarquía administrativa: MasterUser (creado por soporte) → nombra Directores de Competencia → nombran Administradores de Torneo.
- **Cerrar sesión** cierra solo la sesión de este dispositivo. Primero borra siempre la sesión guardada en el dispositivo, aunque no haya red, y después intenta revocarla en el servidor; si la revocación falla (por ejemplo, sin red), el cierre local se mantiene, no se guarda nada en el dispositivo para reintentarla y la sesión sigue válida en el servidor: solo vence el access token (1 h); el refresh token y la sesión de Supabase Auth no vencen mientras no se configure un límite de sesión (`timebox` / `inactivity_timeout`, pendiente para T-06) o se cierre sesión con red (C-02 H-15). Cerrar sesión no cambia el aviso de privacidad (C-02, ADR 0011).
- **Registro (C-01).** Una persona crea su cuenta con correo y contraseña o con Google (Apple se agrega en SP-07). Con correo, la cuenta queda pendiente hasta que abre el enlace de verificación que recibe; sin verificar no inicia sesión. Con Google, el primer inicio de sesión crea la cuenta. Registrarse no asigna liga ni crea el perfil (C-03).
- **Datos del registro con correo.** Nombre completo de 2 a 120 caracteres, contados después de quitar los espacios del inicio y del final. Correo con formato válido, que se guarda sin espacios al inicio y al final y en minúsculas. Contraseña de 10 caracteres o más, sin reglas de composición. No se pide confirmar la contraseña; el formulario permite mostrarla.
- **El nombre del registro** se guarda en los datos de la cuenta solo para mostrarlo (saludo y precarga del perfil en C-03). Nunca decide permisos.
- **Correo ya registrado (AT-11).** Registrarse con un correo que ya tiene cuenta muestra el mismo mensaje neutro que un registro nuevo y no crea otra cuenta. La app nunca confirma si un correo existe.
- **Aviso de privacidad (RNF-10, LFPDPPP).** Nadie completa el registro sin aceptar la versión vigente del Aviso de Privacidad: con correo, en el formulario; con Google, en su primer inicio de sesión. La aceptación se guarda en el servidor con el usuario, la versión, el tipo (aviso o finalidad secundaria), la fecha y hora del servidor y el método de alta (correo o Google). Nadie la edita ni la borra; un cambio de versión pide aceptar de nuevo y crea un registro nuevo. Versión vigente: `v0-borrador`.
- **No aceptar el aviso.** Si en su primer inicio con Google la persona no acepta el aviso, se cierra la sesión en el dispositivo y no se guarda nada más: ni consentimiento ni perfil. Lo mismo aplica si lo rechaza después de verificar su correo. Si sale de la app sin aceptar ni rechazar, no se guarda nada y el aviso se vuelve a pedir en su siguiente arranque **con conexión** (C-01 CP-164d); sin red, el arranque no lo pide (C-02 H-14, pendiente para A-03; ADR 0011). **Excepción:** si la persona ya tenía guardada en el servidor la aceptación de la versión vigente (por ejemplo, porque se registró justo al volver del enlace del correo) y pulsa «No acepto», se registra la revocación como un registro nuevo del aviso con la decisión «no acepta» antes de cerrar la sesión, porque los consentimientos no se editan ni se borran. El aviso vigente de cada persona es su registro más reciente: tras la revocación vuelve a pedirse y se puede aceptar otra vez. Si no había aceptación guardada, sigue sin guardarse nada. **Aceptar o rechazar el aviso requiere conexión** (C-02, ADR 0011). Con «No acepto» y conexión, se registra la revocación si había aceptación vigente y después se cierra la sesión. Si no se puede consultar o registrar la decisión (sin red o con un error del servidor), al aceptar o al rechazar, la app muestra «No pudimos registrar tu decisión. Revisa tu conexión» con el botón «Reintentar»: la persona se queda en el aviso, no entra a la app desde el aviso, la sesión no se cierra y no se guarda nada en el dispositivo. Si cierra la app sin red, el siguiente arranque sin red no vuelve a pedir el aviso (C-02 H-14 → A-03, ADR 0011).
- **Finalidades secundarias** (notificaciones de lo que sigues, comunicaciones de las ligas o de la Asociación, estadísticas anónimas). Son opcionales y cada una tiene su propia casilla, desmarcada por defecto; el aviso indica que puedes negarte a cada una. Negarse a una o a todas no impide usar la app. Se guarda la decisión de cada una, también la negativa.
- **Crear el perfil (C-03).** El perfil se crea justo después de aceptar el aviso de privacidad, y sin perfil no se entra a la app. Hay un solo perfil por cuenta: si ya existe (por ejemplo, se creó en otro dispositivo), se muestra ese y no se crea otro. Crear el perfil requiere conexión y se guarda todo o nada: si falla la foto o el servidor, no queda un perfil a medias y se muestra «No pudimos crear tu perfil. Revisa tu conexión» con el botón «Reintentar» (el mismo texto si falla solo la foto). Al crearse, el perfil no tiene liga ni fecha de nacimiento. En el MVP la liga se obtiene con la afiliación a un equipo (E-02 / E-03); la solicitud directa a una liga (por ejemplo, árbitros o médicos sin equipo) es de otra historia. La fecha llega con C-05. Editar el perfil después es de otra historia.
- **Nombre y apellidos del perfil.** Obligatorios, en campos separados, de 1 a 50 caracteres cada uno, contados después de quitar los espacios del inicio y del final, como en el registro; se guardan ya recortados. Si la persona entró con Google, se prellenan el nombre y la foto, y los puede editar. Si la cuenta solo tiene el nombre completo (Google sin nombre y apellidos por separado, o el nombre del registro con correo), va entero en «Nombre» y «Apellidos» queda vacío: la app no parte el nombre.
- **Foto del perfil.** Opcional si el único tipo es fan; obligatoria si se elige cualquier otro tipo. Se aceptan JPEG, PNG y HEIC de hasta 5 MB. Antes de subirla, la app la recorta automáticamente en un cuadrado centrado, la reduce a 512 px y siempre la vuelve a guardar como JPEG nuevo, sin metadatos (incluida la ubicación GPS). Unirse a un equipo o cambiar a un tipo distinto de fan exige foto (regla para historias posteriores, D-9).
- **Quién ve el nombre y la foto.** Solo usuarios con sesión iniciada, nunca de forma pública. Es un límite, no un permiso: entre los usuarios con sesión, solo los ve quien puede ver el perfil según las reglas de arriba (él mismo; en su liga, los adultos; sus tutores, el staff de su equipo y los administradores de su liga).
- **Perfil sin conexión.** Al arrancar con sesión, la app pregunta al servidor si existe el perfil. Sin red, entra si este dispositivo ya confirmó antes que el perfil existe (solo guarda eso, sin datos personales, y lo borra al cerrar sesión); si no lo sabe, muestra Crear perfil con el aviso de que necesita conexión y el botón «Reintentar».
- **Inicio de sesión (C-02).** Con correo y contraseña o con Google. El correo se usa sin espacios al inicio y al final y en minúsculas; la contraseña, tal como se escribió. Un correo o una contraseña incorrectos muestran el mismo mensaje: «Correo o contraseña incorrectos.» Con demasiados intentos: «Demasiados intentos. Espera unos minutos e inténtalo de nuevo.» Una cuenta sin verificar no inicia sesión: «Confirma tu correo para entrar. Te enviamos un enlace.», con el botón «Reenviar correo». El límite es de 30 intentos por IP cada 5 minutos.
- **Recuperar la contraseña.** Se pide con el correo y siempre se muestra el mismo mensaje, exista o no la cuenta: «Si hay una cuenta con ese correo, te enviamos un enlace para restablecer tu contraseña.» También cuando el servidor ya no deja enviar más correos a esa dirección o falla el envío: eso solo pasa si la cuenta existe. «Demasiados intentos» solo aparece con el límite por IP, que es igual para cualquier correo (C-02 H-2). El enlace abre la app y pide la nueva contraseña, que sigue la regla del registro: 10 caracteres o más, sin reglas de composición. Después del cambio, la sesión queda iniciada en ese dispositivo y se cierran las sesiones en los demás. Si la persona abandona el cambio (incluso si cierra la app), se cierra la sesión de recuperación y vuelve a Iniciar sesión.
- **Enlace inválido o expirado.** Si el enlace del correo ya no sirve, la app muestra «Este enlace ya no es válido o expiró», sin detalles técnicos. Si era de verificación, ofrece «Reenviar correo»; si la app no conoce el correo (se abrió desde el enlace), lo pide antes de reenviar. Después de reenviar muestra «Si el correo está registrado y sin confirmar, te enviamos un nuevo enlace. Revisa también tu carpeta de spam.», exista o no la cuenta y responda lo que responda el servidor (el envío solo se intenta si la cuenta existe); solo se distinguen la falta de red y el límite por IP, igual que en la recuperación (C-02 H-13). Si era de recuperación, ofrece «Pedir otro enlace», que lleva a Recuperar contraseña.

## 2. Reglas por modalidad (SP-01)

| | XV (15) | 10s | 7s | Rugby 13 | Festival |
|---|---|---|---|---|---|
| Jugadores en cancha | 15 | 10 | 7 | 13 | 7* |
| Tiempos × minutos | 2 × 40 | 2 × 10 | 2 × 7 | 2 × 40 | 2 × 10* |
| Ensayo | 5 | 5 | 5 | 4 | — |
| Conversión | 2 | 2 | 2 | 2 | — |
| Penal | 3 | 3 | 3 | 2 | — |
| Drop | 3 | 3 | 3 | 1 | — |
| Ensayo de penal | 7 | 7 | 7 | no existe | — |
| Expulsión temporal (amarilla) | 10 min | 2 min* | 2 min | 10 min | — |
| Cambios permitidos | 8 | 5* | 5 | 8* | libres |
| Lleva marcador / cuenta en tabla | sí | sí | sí | sí | **no** |

\* Valores por defecto **por validar con el socio**. Todos se pueden sobrescribir por torneo en `tournament_rules`.

Reglas de secuencia:
- Una **conversión** solo es válida si el último evento del partido fue un ensayo del mismo equipo.
- Con **tarjeta roja** el equipo juega con uno menos el resto del partido; el jugador no vuelve.
- Con **amarilla** el jugador vuelve al cumplirse los minutos de la modalidad.
- Un jugador expulsado (temporal o definitivo) no puede anotar ni ser parte de un evento.
- Los festivales no aceptan anotaciones: solo registran participación.

## 3. Eventos del partido (RNF-13)
- El estado del partido (marcador, jugadores en cancha) **se deriva** de la lista de eventos; nunca se guarda a mano.
- Los eventos son de **solo inserción**. Corregir = registrar un evento `anulacion` que apunta al evento anulado.
- Cada evento guarda: id generado en el dispositivo, autor (lo asigna el servidor), minuto, hora del dispositivo, secuencia del dispositivo y hora del servidor.

## 4. Sincronización offline (SP-02)
- **Qué funciona sin red (PO 2026-11-13, T-06):** solo el registro del partido (eventos) funciona sin conexión. Cuentas, registro, inicio de sesión, perfil y aviso de privacidad **requieren conexión**: sin red, la app lo dice y ofrece reintentar, sin guardar nada en el dispositivo para enviarlo después (excepción ya decidida: cerrar sesión borra la sesión local aunque no haya red, §1). Toda historia nueva responde en su Puerta 1 qué pasa sin red, con una falla del servidor, con la misma cuenta en dos dispositivos y sin configuración (`Secrets.xcconfig` / `local.properties` ausentes, como en el CI).
- El evento se guarda primero en el dispositivo; la red nunca bloquea la captura.
- Se envía en el orden de captura, en lotes de hasta 50 (el servidor acepta hasta 200).
- Reenviar es seguro: el servidor ignora ids que ya tiene.
- Si falla, se reintenta con espera exponencial 1, 2, 4… hasta 60 s.
