# Bunkerdwell — App Flutter (Android + iOS)

Marketplace inmobiliario de Bunkerdwell (bunkerdwell.com): explorar propiedades,
favoritos, vender/publicar, agendar citas, calculadora hipotecaria, WhatsApp y
panel de administración para aprobar publicaciones.

Paleta **Búnker Premium**: negro `#111111`, dorado `#C9A96A`, crema `#F7F3EC`,
gris piedra `#6B6B6B`. Tipografía: Cormorant Garamond (titulares) + Manrope (cuerpo).

## 1. Generar las carpetas de plataforma (una sola vez)

Este proyecto trae `lib/`, `pubspec.yaml` y este README. Las carpetas
`android/` e `ios/` se generan con Flutter sin sobrescribir el código:

```bash
cd bunkerdwell-flutter
flutter create --org com.bunkerdwell --project-name bunkerdwell .
flutter pub get
```

> Si `flutter create` pregunta por archivos existentes, conserva `lib/` y
> `pubspec.yaml` de este proyecto (no los reemplaces).

## 2. Correr en Android

Requisitos: Flutter SDK, Android Studio (o VS Code + extensión Flutter) y un
emulador o teléfono Android con depuración USB.

```bash
flutter devices
flutter run
```

En VS Code / Android Studio: abre la carpeta del proyecto, elige el dispositivo
y pulsa ▶ Run.

## 3. Generar APK para probar / compartir

```bash
flutter build apk --release
# Resultado: build/app/outputs/flutter-apk/app-release.apk
```

Ese APK se puede instalar directo en cualquier Android para pruebas.

## 4. Publicar en Google Play

1. Crea la cuenta de desarrollador en Google Play Console (**$25 USD, pago único**).
2. Crea una llave de firma (keystore) y configúrala en `android/key.properties`
   + `android/app/build.gradle` según la guía oficial de Flutter
   ("Build and release an Android app"). **Guarda el keystore y sus contraseñas
   en un lugar seguro: si se pierden, no se puede actualizar la app.**
3. Genera el paquete firmado:

```bash
flutter build appbundle --release
# Resultado: build/app/outputs/bundle/release/app-release.aab
```

4. Sube el `.aab` a Play Console, completa ficha (ícono, capturas, descripción,
   política de privacidad) y envía a revisión (horas a pocos días).

## 5. iOS (cuando toque)

- Se necesita una **Mac con Xcode** y cuenta **Apple Developer ($99 USD/año)**.
- En la Mac: `flutter pub get`, abrir `ios/Runner.xcworkspace` en Xcode,
  seleccionar el equipo (Signing & Capabilities) y correr en iPhone o
  archivar para TestFlight / App Store.
- El mismo código Dart sirve; no hay que reescribir pantallas.

## 6. Datos y backend

Hoy la app funciona **sin backend**: favoritos, citas, publicaciones, usuarios
y valuaciones se guardan localmente con `shared_preferences`
(`lib/data/repository.dart`). Las 4 propiedades semilla son las reales de
bunkerdwell.com (precios de ejemplo: ajustar antes de publicar).

Para producción, conectar **Supabase** (recomendado) o Firebase:

1. Crear proyecto Supabase; tablas `properties`, `profiles`, `appointments`,
   `valuations`, `favorites`.
2. Auth con email/Google; Storage para fotos de publicaciones.
3. Row Level Security: lectura pública de propiedades aprobadas; solo el admin
   (`axelsanchez607@gmail.com`) aprueba/rechaza.
4. Implementar `BunkerdwellRepository` con el SDK de Supabase manteniendo las
   mismas firmas: la UI no cambia. El TODO detallado está en
   `lib/data/repository.dart`.

## 7. Panel de administración

Regístrate en la app con el correo `axelsanchez607@gmail.com` y aparecerá la
pestaña **Panel**: aprobar/rechazar publicaciones pendientes, ver usuarios,
citas y valuaciones.

## Estructura

```
lib/
  main.dart                 # app + navegación inferior
  theme.dart                # paleta Búnker Premium + tipografías
  models/models.dart        # Property, UserProfile, Appointment, ValuationRequest
  data/repository.dart      # interfaz + implementación local + datos semilla
  widgets/property_card.dart
  screens/
    explore_screen.dart     # buscador y filtros
    detail_screen.dart      # galería, hipoteca, cita, WhatsApp
    other_screens.dart      # favoritos, citas, vender, perfil, panel admin
```

## 8. Recorrido virtual (video + 360°)

Cada propiedad puede tener `videoUrl` (video rápido) y `panorama360Urls`
(fotos equirectangulares 360, una por cuarto). En el detalle aparece el botón
dorado **Recorrido virtual** sobre la foto; abre pantalla completa con
pestañas **Video** (autoplay silenciado, controles, botón Agendar cita) y
**360°** (arrastra para mirar alrededor, selector de cuartos). En Explorar,
las propiedades con recorrido muestran la insignia **360° / Video**. El
formulario Vender ya captura las URLs y quedan en la publicación pendiente
de aprobación.

> ⚠️ Las 4 propiedades semilla traen video y panoramas **de ejemplo**
> (Pexels/Wikimedia) para ver cómo se siente. Reemplázalos por material real
> de cada propiedad antes de publicar.

### Cómo grabar el video (30-60 segundos, vertical)
1. Celular en vertical, lente limpio, luz de día, abre cortinas y enciende luces.
2. Empieza en la entrada y camina lento: sala → cocina → recámaras → baños → vista/roof.
3. Movimientos suaves, sin zooms bruscos; 3-5 segundos por espacio.
4. Exporta en MP4 (1080×1920 ideal) y súbelo; pega la URL en Vender
   (en producción: subida directa a Supabase Storage, TODO en el código).

### Cómo tomar fotos 360
- **Con celular:** usa el modo panorámica esférica de Google Street View /
  apps 360 gratuitas, parado en el centro de cada cuarto, girando despacio.
- **Profesional:** cámara 360 (p. ej. Insta360 X-series): un disparo por
  cuarto desde el centro, a 1.5 m de altura, sal del cuarto o escóndete.
- Exporta cada foto como JPG equirectangular 2:1 (mínimo 4096×2048),
  súbelas y pega las URLs separadas por coma en Vender, en orden de recorrido.

Dependencias: `video_player` + `chewie` (video). El visor 360° es código propio
sin paquetes externos: el paquete `panorama` se quitó porque su dependencia
`motion_sensors` usa jcenter() y rompía la compilación en Codemagic/Gradle moderno.

## 9. Tipos de inmueble, login y aprobación con feedback

- **Tipos de inmueble** (`PropertyKind`): Casa, Departamento, Local
  comercial, Terreno, Oficina y Bodega. El fuerte de Bunkerdwell son las
  casas de lujo en buenas zonas, sin limitarse a casas. Hay filtro por tipo
  en Explorar y selector en el formulario Vender.
- **Login**: botones Continuar con Apple, Continuar con Google y
  correo/contraseña en Perfil. Hoy el correo entra local; al conectar
  Firebase Auth o Supabase Auth se activan los sociales (TODO en código).
  Ojo: en iOS, si ofreces login social, **Sign in with Apple es obligatorio**
  (App Store Guideline 4.8). Exige verificación de correo antes de aprobar
  publicaciones.
- **Aprobación con feedback**: toda publicación de vendedor entra pendiente
  y no se muestra hasta que Axel la aprueba en el Panel. Al rechazar, el
  Panel pide motivo/feedback (fotos no acordes a lujo, detalles
  incompletos, correo no verificado, etc.). El vendedor ve estado
  (En revisión/Aprobada/Rechazada) y feedback en **Mis publicaciones**
  (desde Perfil), puede editar y reenviar a revisión.
- **Recorrido virtual externo** (`externalTourUrl`): en Vender se pega el
  enlace de la página de recorridos que ya se usa en bunkerdwell.com; en la
  ficha aparece el botón "Recorrido virtual externo" que lo abre en el
  navegador, además del video/360 internos.

## 10. Modelo tipo LuxuryEstate: tipos de cuenta y verificación

Como LuxuryEstate: en el marketplace de Bunkerdwell publican
**inmobiliarias** y **vendedores independientes**; Axel es el jefe de todo
desde su Panel. Al registrarse, cada quien elige su tipo de cuenta
(`AccountType` en `UserProfile`, con descripción de cada uno en el
registro):

| Tipo de cuenta | Puede publicar | Qué hace |
|---|---|---|
| **Inmobiliaria** | Sí, tras verificación | Publica su cartera de inmuebles de lujo |
| **Vendedor independiente** | Sí, tras verificación | Asesor o dueño que publica por su cuenta |
| **Comprador** | No | Explora, guarda favoritos y agenda citas |
| **Comprar y vender** | Sí, tras verificación | Publica como vendedor independiente y además compra |

Reglas implementadas:

- **Verificación obligatoria para publicar**: las cuentas de inmobiliaria,
  vendedor independiente y comprar-y-vender nacen sin verificar. En la
  pestaña **Vender** ven un mensaje elegante de "cuenta en revisión" y no
  pueden publicar hasta que Axel las verifica en su **Panel →
  Verificación de cuentas** (botón VERIFICAR / QUITAR). Al comprador, la
  pestaña Vender le explica el modelo. El tipo de cuenta queda fijo al
  registrarse (ver sección 14).
- **Ficha de propiedad**: muestra quién publica — nombre, tipo
  (Inmobiliaria / Vendedor independiente) e insignia dorada **Verificado**
  cuando la cuenta está verificada (`publisherName`, `publisherType`,
  `publisherVerified` en `Property`; las 4 propiedades semilla publican
  como Bunkerdwell, inmobiliaria verificada). Quitar la verificación a una
  cuenta también quita la insignia de sus publicaciones.
- **Panel de Axel**: además de aprobar/rechazar publicaciones con
  feedback, lista las cuentas publicadoras con su tipo y estado, y
  verifica o quita la verificación con un toque.
- **Compatibilidad**: el JSON guardado con el rol anterior
  (comprador/vendedor/ambos) se mapea solo al nuevo tipo de cuenta; las
  publicaciones viejas sin datos de publicador se muestran como
  Bunkerdwell.

En producción (Supabase/Firebase): columnas `profiles.account_type` y
`profiles.verified`; Row Level Security debe impedir insertar en
`properties` si la cuenta no es publicadora verificada, y solo el admin
puede cambiar `verified` y aprobar publicaciones.

## 11. Bloques finales de Explorar

Al final de **Explorar** hay tres tarjetas oscuras con acento dorado y copy
profesional:

1. **¿Tienes un inmueble para vender?** → pestaña **Vender**.
2. **¿Buscas rentar?** → aplica el filtro **Renta** en Explorar y regresa
   al inicio de la lista.
3. **¿Eres una agencia inmobiliaria?** → pestaña **Perfil** con el tipo de
   cuenta **Inmobiliaria** preseleccionado en el registro
   (`ProfileScreen.initialAccountType`).

## 12. Navegación libre sin cuenta

Explorar, abrir fichas y ver el recorrido virtual (video y 360°) es
libre, sin registro, como en LuxuryEstate. El registro/login solo
aparece al intentar una acción que requiere cuenta, con el motivo en
pantalla y los tipos de cuenta (Inmobiliaria, Vendedor independiente,
Comprador, Comprar y vender); al terminar, la acción continúa:

- **Guardar favorito** (tarjeta o ficha) → se guarda al registrarse.
- **Agendar cita** (ficha o recorrido) → sigue el selector de fecha.
- **Contactar por WhatsApp** → abre el chat tras registrarse.
- **Publicar** (pestaña Vender o bloque "¿Tienes un inmueble para
  vender?") → registro como publicador; regresa a Vender (formulario
  si la cuenta ya está verificada, aviso de revisión si aún no).

Implementación: `ensureAccount()` en `lib/screens/auth_gate.dart`
empuja el registro (`ProfileScreen` con `reason` y `onAuthenticated`)
y devuelve si hay sesión para continuar la acción. Favoritos y Citas
sin cuenta muestran estado vacío con botón de crear cuenta.

## 13. Cómo administras tu marketplace (sin ayuda de nadie)

Entra con tu correo de admin (axelsanchez607@gmail.com) y abre la pestaña
**Panel**. Desde ahí controlas todo:

**Agregar el recorrido virtual a una propiedad que ya existe**
1. Panel → **Todas las publicaciones** → busca el inmueble → **EDITAR**.
2. Pega el enlace de tu página de recorridos en "Enlace de recorrido
   virtual externo" (o la URL del video MP4 y/o las fotos 360).
3. **GUARDAR CAMBIOS**. Se ve al instante en la ficha; no pasa por
   aprobación porque eres el admin.

**Crear una propiedad nueva tú mismo**
1. Panel → **NUEVA PROPIEDAD**.
2. Llena título, ciudad, colonia, dirección, precio, tipo de inmueble,
   recámaras/baños/m², URLs de fotos (separadas por coma), descripción,
   amenidades y, si lo tienes, video / fotos 360 / enlace de recorrido.
3. **PUBLICAR AHORA**: aparece de inmediato en Explorar, sin revisión.

**Editar cualquier publicación** (tuya, de una inmobiliaria o de un
vendedor): Panel → **EDITAR** en su tarjeta. Puedes cambiar precio,
descripción, fotos, video, 360 y enlace de recorrido. El estado
(publicada/en revisión) se conserva y el dueño original no cambia.

**Despublicar**: botón **DESPUBLICAR** → deja de verse en el marketplace
pero no se borra; con **VOLVER A PUBLICAR** regresa tal cual estaba.

**Eliminar**: botón **ELIMINAR** → pide confirmación y se borra para
siempre (también sale de favoritos).

**Aprobar lo que otros publican**: en "Publicaciones pendientes" apruebas
con ✓ o rechazas con motivo/feedback que el vendedor ve en su panel.
En "Verificación de cuentas" decides qué inmobiliarias y vendedores
independientes pueden publicar.

Nota: hoy los datos viven en el teléfono (shared_preferences) y las fotos/
videos se pegan como URLs. Al conectar Supabase (sección 6) esto mismo
funcionará para todos los usuarios y podrás subir archivos directo.

## 14. Bienvenida, animaciones premium, amenidades y citas con calendario

- **Pantalla de bienvenida**: la primera vez que se abre la app sin
  sesión aparece una pantalla premium negra con el logo **B dorado** y
  botones **Continuar con Google / Apple / correo**, más **Explorar sin
  cuenta** (la navegación libre se mantiene: el registro solo se pide al
  publicar, guardar favorito, agendar cita o contactar). Si ya hay
  sesión, entra directo. La bienvenida se muestra una sola vez
  (`welcome_seen` en shared_preferences).
- **Animaciones premium** (`lib/widgets/premium.dart`): transiciones
  fade+slide suaves entre pantallas y pestañas, tarjetas de Explorar con
  aparición escalonada, hero en la foto al abrir la ficha, botones y
  tarjetas con escala al presionar y shimmer elegante mientras cargan
  las fotos.
- **Logo e ícono**: dentro de la app va el **logo oficial de
  bunkerdwell.com** (`assets/logo/logo.png` blanco y
  `assets/logo/logo_gold.png` dorado `#C9A96A`, declarados en
  `pubspec.yaml`) vía `BunkerLogo`/`BunkerWordmark`
  (`lib/widgets/bunker_logo.dart`): dorado sobre negro en bienvenida y
  header, y sobre placa negra con borde dorado en Perfil/registro y
  confirmación de cita (fondos claros). El **ícono de la app en el
  celular** es distinto: la **"B" dorada sobre fondo negro**
  (`assets/icon/icon.png` 1024×1024, con `icon_foreground.png`
  transparente para el ícono adaptativo de Android), aplicado con
  `flutter_launcher_icons` (config en `pubspec.yaml`). En Codemagic ya
  es un paso automático antes de compilar; en local:
  `dart run flutter_launcher_icons`.
- **Tipo de cuenta fijo**: se elige al registrarse y **ya no se puede
  cambiar en la app** (se quitó "Cambiar tipo de cuenta"). En Perfil y en
  Vender se indica que para solicitar un cambio hay que escribir a
  **bunkerdwell@gmail.com** (botón que abre el correo con asunto y texto
  prellenados). Axel decide y, con backend, lo cambia en la base de datos.
- **Amenidades por tipo de inmueble**: en Publicar, chips seleccionables
  según el tipo elegido (`amenitiesForKind` en `lib/models/models.dart`):
  casa (jardín, alberca, roof garden, cuarto de servicio, seguridad
  24 h…), departamento (gimnasio, elevador, balcón…), local comercial
  (frente comercial, bodega, estacionamiento para clientes…), terreno
  (uso de suelo, servicios, escriturado…), oficina y bodega. Al cambiar
  el tipo se conservan solo las amenidades del nuevo catálogo. Los
  detalles finos van en la descripción (nota en el formulario).
- **Citas con modalidad y calendario**: al agendar se elige **Virtual
  por Zoom** o **Presencial**; al confirmar aparece una pantalla elegante
  con el resumen y botones **Agregar a Google Calendar** y **Descargar
  .ics** (Apple/Outlook) con fecha, hora, inmueble y modalidad. En "Mis
  citas" se ve la modalidad. **Pendiente con backend**: correo de
  confirmación automático y enlace Zoom real (`Appointment.zoomLink` y
  `confirmationEmailSent` ya están en el modelo; conectar Supabase/
  Firebase + Resend/SendGrid + Zoom API).

## 15. Calendly conectado (agendar citas)

Al tocar **Agendar cita** (en la ficha o dentro del recorrido virtual),
tras la compuerta de cuenta se abre **Calendly dentro de la app**
(`webview_flutter`, pantalla elegante con header negro y logo,
`lib/screens/calendly_screen.dart`):

- Enlace de Axel: https://calendly.com/axelsanchez607/bunkerdwell-asesoria
  (constante `defaultCalendlyUrl` en `lib/config.dart`, un solo lugar).
- **Prefill por URL**: nombre y correo del usuario registrado
  (`name`/`email`), color primario dorado `#C9A96A`, sin banner GDPR, y
  el inmueble como `utm_content` para identificarlo en Calendly.
- El cliente elige día, hora y modalidad (presencial o virtual) según
  la disponibilidad real de Axel; Calendly manda la confirmación por
  correo y sincroniza calendarios automáticamente.
- **Alternativa interna**: botón "Prefiero agendar aquí" (y pantalla de
  error con reintentar/abrir en navegador si Calendly no carga) regresa
  al flujo interno de siempre: modalidad Zoom/presencial + fecha/hora +
  agregar a Google Calendar/.ics.
- **Editable sin código**: Panel Admin → "Enlace de Calendly" permite a
  Axel cambiar el enlace (se guarda local en shared_preferences y tiene
  prioridad sobre la constante; vacío = enlace por defecto) y probarlo.

## 16. Backend Supabase (cuentas y datos reales)

La app ya trae el backend preparado y **ya está configurado**
(2026-12-23): `lib/config.dart` ya tiene la Project URL y la
publishable key del proyecto `bunkerdwell` de Axel, así que al
compilar usa Supabase real. Solo falta el **Paso 2** (pegar
`supabase/schema.sql` en el SQL Editor) si aún no se ha corrido:
sin eso, las tablas no existen y la app no podrá leer datos.
Con Supabase: cuentas reales
(correo/contraseña, Google y Apple), base de datos compartida, y tus
reglas blindadas en el servidor — tú, Axel Sánchez, eres el único
administrador; solo inmobiliarias y vendedores independientes que tú
verifiques pueden publicar, y cada publicación espera tu aprobación
(con feedback si la rechazas); el tipo de cuenta queda fijo.

### Paso 1. Crea tu proyecto (gratis, 5 minutos) — YA HECHO
1. Entra a **supabase.com** → **Start your project** → regístrate
   (con GitHub o correo).
2. **New project**: nombre `bunkerdwell`, crea una contraseña de base
   de datos (guárdala), región la más cercana (p. ej. US West) y
   **Create new project**. Espera a que termine de crearse.

### Paso 2. Pega el schema (tablas + seguridad)
1. En el menú izquierdo de Supabase: **SQL Editor** → **New query**.
2. Abre el archivo **`supabase/schema.sql`** de este proyecto, copia
   **todo** su contenido, pégalo en el editor y dale **Run**.
3. Debe decir que se ejecutó sin errores. Con eso quedan creadas las
   tablas (profiles, properties, favorites, appointments, valuations),
   las reglas de seguridad (RLS) y los espacios para fotos, video y
   360° (Storage). Si lo corres otra vez no pasa nada: es seguro.

### Paso 3. Copia tus 2 datos a la app — YA HECHO
La Project URL y la publishable key ya están en `lib/config.dart`.
⚠️ La llave **secret/service_role** nunca va en la app ni se comparte.
Sube el código a GitHub y recompila en Codemagic. Al abrir la app
ya estás en el backend real. Regístrate con
**axelsanchez607@gmail.com**: esa cuenta es automáticamente la
administradora única y verás tu Panel.

### Paso 4. Correo y contraseña (ya viene activo)
En Supabase → **Authentication → Providers → Email** viene encendido.
Por defecto pide confirmar el correo al registrarse (llega un enlace);
si quieres entrar sin confirmar mientras pruebas, apaga
**Confirm email** en esa misma pantalla. En
**Authentication → URL Configuration → Redirect URLs** agrega:
`com.bunkerdwell.app://login-callback`

### Paso 5. Google (opcional, cuando quieras)
1. En **console.cloud.google.com** crea un proyecto, activa la
   pantalla de consentimiento OAuth y crea credenciales **OAuth
   Client ID** tipo **Web application**. En *Authorized redirect URIs*
   pega la URL que te muestra Supabase en el siguiente paso.
2. En Supabase → **Authentication → Providers → Google**: enciéndelo y
   pega el Client ID y Client Secret de Google. Ahí mismo Supabase te
   muestra la *Callback URL* que va en Google (paso anterior).
3. Recompila. El botón "Continuar con Google" ya funciona; la cuenta
   nace como **comprador** (si es inmobiliaria/vendedor, tú le cambias
   el tipo tras su solicitud por correo, como manda la regla).

### Paso 6. Apple (para publicar en iOS)
Requiere tu cuenta de **Apple Developer** ($99 USD/año), la misma de
la App Store. En Supabase → **Authentication → Providers → Apple** te
guía: se crea un *Services ID* y una llave en
developer.apple.com y se pegan ahí. Recuerda: en iOS, ofrecer Google
obliga a ofrecer también Apple (regla 4.8 de la App Store).

### Qué sigue después de conectar
- Las 4 propiedades de ejemplo ya no vienen precargadas: publícalas tú
  desde tu Panel (se publican al instante) o espera a captar las
  reales. Sube fotos/video/360° a los buckets `property-photos`,
  `property-videos` y `property-360` de **Storage** y pega sus URL
  públicas en el formulario, igual que hoy.
- Correos automáticos (aprobación/rechazo, confirmación) y
  notificaciones: siguiente fase, con Resend + Edge Functions de
  Supabase. Calendly ya manda la confirmación de citas por su cuenta.
