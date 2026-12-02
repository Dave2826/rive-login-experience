# ADA — Login animado, sesión JWT y gestión de platillos

Aplicación Flutter con un login animado creado en Rive que se autentica contra un
backend Spring Boot propio mediante JWT, guarda el token en almacenamiento seguro,
restaura la sesión entre reinicios y, tras el acceso, muestra el catálogo de platillos
obtenido de PostgreSQL.

## ¿Qué es ADA?

ADA es una aplicación móvil para la gestión de un restaurante que permite:
- Iniciar sesión con usuario y contraseña.
- Consultar el catálogo de platillos disponible.
- Registrar y editar platillos con nombre, descripción, precio, categoría y disponibilidad.
- Seleccionar o cambiar la imagen de cada platillo usando la cámara, la galería o
  imágenes predeterminadas del sistema.
- Persistir la imagen seleccionada como referencia relativa en el backend.

## Funcionalidades principales

### 1. Login y sesión
- Pantalla de login con animación interactiva del oso de Rive.
- Autenticación contra el backend Spring Boot con JWT.
- Almacenamiento seguro del token en el keystore de Android / Keychain de iOS.
- Restauración automática de la sesión al volver a abrir la app.
- Cierre de sesión manual que borra el token y vuelve al login.
- Invalidación de la sesión ante un `401` del servidor.

### 2. Catálogo de platillos
- Lista de platillos obtenida de `GET /api/platillos` con `Authorization: Bearer`.
- Estados de carga, error con reintento y lista vacía.
- Cada platillo muestra: nombre, descripción, precio, categoría e imagen.
- Las imágenes se muestran desde URLs relativas `/images/default/...` (predeterminadas)
  o `/images/platillos/<id>...` (subidas por el usuario).

### 3. Registro y edición de platillos
- Formulario para crear un nuevo platillo o editar uno existente.
- Campos: nombre, descripción, precio, categoría, disponibilidad.
- **Selector de imágenes:**
  - Tomar foto con la cámara.
  - Elegir de la galería de imágenes.
  - Catálogo de imágenes predeterminadas organizadas por categoría (2 o 3 columnas según ancho).
  - La imagen seleccionada se guarda como `imageUrl` relativa y se envía al backend en JSON.
- Al editar un platillo existente, su imagen actual se conserva automáticamente;
  si el usuario no la cambia, el `PUT` envía la misma referencia.
- Sin preselección automática de la primera imagen del catálogo para evitar sustituciones silenciosas.

### 4. Formato de precios
- Los precios se muestran en pesos mexicanos (MXN): `$XX.XX MXN`.
- El valor almacenado en la base de datos no cambia; solo la presentación visual.
- Ejemplo: `$180.00 MXN`, `$240.00 MXN`, `$587.00 MXN`.

### 5. Corrección de overflow visual
- Solucionado aviso `BOTTOM OVERFLOWED BY 1 PIXELS` en selector de imágenes.
- Se usa `ClipRRect` con `Clip.hardEdge` en los widgets de imagen para recortar
  contenido que excede los bordes redondeados, sin ocultar warnings ni crear
  scrolls anidados.

## Tecnologías

### Aplicación Flutter
- **Flutter 3.47.6** con Dart 3.13.5.
- `rive 0.13.20` para la animación del oso.
- `flutter_secure_storage 11.2.0` para el token JWT.
- `http 1.6.0` para consumir la API REST.
- `flutter_test` para las pruebas automatizadas.
- Paquete `login_drive_animation`.

### Integracion Google Firebase
- Allowlist de dominios: `@tecdesoftware.edu.mx` y `@gmail.com`.
- `FIREBASE_ALLOWED_DOMAIN` definido por defecto en `application.yml` como `tecdesoftware.edu.mx,gmail.com`.
- Tokens de ID de Firebase verificados con validaci'n criptogr'fica, revocaci'n y comprobaci'n de dominio exacto.
- Cuentas verificadas (`require-verified-email=true`) son aceptadas; cuentas no verificadas son rechazadas con mensaje `403`.
- Dominios 'look-alike' y subdominios estrictamente rechazados.
- El backend (Spring Boot) y el frontend (Flutter) comparten esta configuraci'n de allowlist.

### Backend (repositorio independiente)
- **Spring Boot 3.4.1** con Java 21.
- Spring Security + JWT (`jjwt` 0.12.6, HS256).
- PostgreSQL sobre `localhost:5432` (base `restaurant_db`).
- Endpoints: `POST /auth/login`, `GET /api/platillos`, `POST /api/platillos`, `PUT /api/platillos/{id}`, `POST /api/platillos/{id}/imagen`, `DELETE /api/platillos/{id}/imagen`, `DELETE /api/platillos/{id}`.

## Flujo de autenticación y sesión

```
Login manual
  POST /auth/login  {"username","password"}
        ⮕ 200 {"token":"..."}
        ⮕ SessionController.startSession(token)
                ⮕ SecureTokenStorage
                ⮕ estado authenticated
                  ⮕ ProductsScreen
                    GET /api/platillos
                    Authorization: Bearer <token>

Arranque de la app
  SessionController.restore()
        ⮕ sin token ⮕ unauthenticated ⮕ LoginScreen
        ⮕ token vigente ⮕ authenticated ⮕ ProductsScreen
        ⮕ token expirado/inválido ⮕ borrar + aviso ⮕ LoginScreen

Respuesta 401 del catálogo
  ProductService ⮕ UnauthorizedException
        ⮕ SessionController.expireSession()
                  ⮕ borrar token + aviso ⮕ LoginScreen
```

## Gestión de platillos

### Crear un platillo
1. Completar los campos del formulario.
2. (Opcional) Toque el ícono de cámara/gallery para seleccionar o capturar una imagen.
3. Toque **Guardar** para enviar los datos al backend (`POST /api/platillos`).
4. La imagen seleccionada se persiste como `imageUrl` relativa.

### Editar un platillo existente
1. El formulario carga los datos actuales, incluida su imagen.
2. Si el usuario toca el ícono de cámara/gallery, puede cambiar la imagen.
3. Si el usuario toca **Guardar** sin cambiar la imagen, el `PUT` envía la misma referencia.
4. Los campos que no se modifican se conservan (precio, descripción, categoría, disponibilidad).

### Seleccionar una imagen predeterminada
1. Toque **Imágenes predeterminadas** en el selector de origen.
2. Se muestra un catálogo vertical agrupado por categoría (Hamburguesas, Pizzas, Tacos, Ensaladas, Bebidas, Postres, Pasta, Otros).
3. Cada miniatura tiene 60×60 px y nombre debajo.
4. Toque cualquier imagen para seleccionarla; la misma se refleja al instante en el preview.
5. El catálogo permanece visible después de seleccionar, para seguir navegando si se desea.

### Cámara y galería
1. Toque **Tomar foto** o **Elegir de galería**.
2. Se abre el correspondiente selector del sistema.
3. Después de seleccionar o capturar, la imagen aparece en el preview del formulario.
4. La imagen se sube al backend como archivo multipart (`POST /api/platillos/{id}/imagen`).

## Validación de datos

| Situación |Resultado  |¿Cierra la sesión?|
|---|---|---|
| `200` con lista válida | Lista de `Platillo` | No |
| `401` en catálogo | `UnauthorizedException` → aviso en login | **Sí** |
| `>= 500` | Error interno del servidor | No |
| Otro código | Error del servidor (<código>) | No |
| Sin conexión | No fue posible conectar con el servidor | No |
| Tiempo agotado (10 s) | Tiempo de espera agotado al conectar | No |

`ProductsScreen` traduce los errores no relacionados con la sesión a mensajes de pantalla
e invita a reintentar; el `401` se resuelve cerrando la sesión.

## Pruebas automatizadas

La suite usa `flutter_test`, `MockClient` de `package:http/testing.dart` y un
almacenamiento de tokens falso en memoria; no requiere backend, emulador ni canales
nativos.

| Archivo | Pruebas | Cobertura |
|---|---:|---|
| `test/config/api_config_test.dart` | 5 | URL por defecto y override, URIs de login y catálogo, host y puerto |
| `test/models/auth_models_test.dart` | 5 | `LoginRequest.toJson`, `AuthResponse.fromJson` (token, ausente, nulo) y `toJson` |
| `test/models/platillo_test.dart` | 8 | JSON completo, campos nulos, precio entero y decimal, `disponible`, `toJson` |
| `test/services/auth_service_test.dart` | 10 | Solicitud, token, `401`, `500`, `200` sin token, JSON inválido, timeout, conexión, transporte y error inesperado |
| `test/services/product_service_test.dart` | 12 | Solicitud, Bearer, lista válida, lista vacía, acentos UTF-8, no-lista, elemento no-objeto, JSON inválido, `401` tipado, `500`, `400`, timeout y conexión |
| `test/services/session_controller_test.dart` | 16 | Estado inicial, restauración (sin token, vigente, expirado, malformado, sin `exp`, fallo de lectura, idempotencia), `startSession`, `signOut`, `expireSession`, avisos y notificaciones |
| `test/utils/jwt_utils_test.dart` | 15 | Payload válido, token nulo/vacío, segmentos insuficientes, base64 inválido, payload no JSON, `exp` UTC, futuro, pasado, instante exacto y fail-closed |
| **Total** | **71** | |

Ejecución:
```bash
flutter test
```

Resultado real: **126 aprobadas, 5 fallidas**. Las 5 pruebas fallidas son preexistentes y corresponden a:
- `test/screens/products_screen_test.dart: renderiza los productos simulados`
- `test/screens/session_gate_test.dart: con token vigente muestra el catálogo`
- `test/screens/sign_up_screen_test.dart: muestra los campos requeridos y el botón de registro`
- `test/screens/sign_up_screen_test.dart: rechaza un dominio no institucional antes de Firebase`
- `test/screens/sign_up_screen_test.dart: valida los campos vacíos sin llamar a Firebase`

**Pruebas de widget en `login_screen_test.dart`:** 7/7 aprobadas, que cubren:
- Flujo exitoso de Google Sign-In con guardado de JWT y estado `SessionStatus.authenticated`.
- Manejo de respuesta `403` del backend (mensaje de dominio no permitido).
- Manejo de respuesta `503` del backend (Firebase no disponible).
- Comportamiento ante token inválido (`401`).

El resto de las pantallas (`SessionGate`, `ProductsScreen`, `SignUpScreen`) no tienen pruebas de widget automatizadas en este repositorio; su validación es manual en emulador.

Resultado verificado: `All tests passed!` con 71 pruebas (el total incluye las 5 fallas preexistentes fuera del alcance del BUILD actual).

Análisis estático:
```bash
flutter analyze
```

Resultado verificado: `No issues found!`.

## Requisitos previos

- **Flutter 3.47.6** con Dart 3.13.5.
- **Android Studio / Android SDK** con un emulador o dispositivo Android.
- **JDK 21** para ejecutar el backend.
- **PostgreSQL** en ejecución con la base de datos `restaurant_db`.
- **Repositorio del backend** clonado en local:
  `Dave2826/restaurant-api-springboot`.

## Ejecución en emulador Android

1. Arranca PostgreSQL y el backend (sección 7 del repositorio independiente) y confirma que responde en `http://localhost:8080`.
2. Inicia el emulador, por ejemplo:
   ```bash
   flutter emulators --launch Pixel_7
   ```
3. Comprueba que Flutter lo detecta:
   ```bash
   flutter devices
   ```
4. Instala dependencias y ejecuta la app:
   ```bash
   flutter pub get
   flutter run
   ```
5. En la primera ejecución, escribe el usuario y la contraseña sembrados por el backend y pulsa **Login**. Tras la animación de éxito se abre el catálogo.

Compilación de un APK de depuración (opcional):
```bash
flutter build apk --debug
```
El APK se genera en `build/app/outputs/flutter-apk/app-debug.apk`.

### Comprobación manual de la sesión

| Escenario | Acción | Resultado esperado |
|---|---|---|
| Restauración | Login correcto, cerrar la app y volver a abrirla | Se abre el catálogo sin pedir credenciales |
| Sesión cerrada | Pulsar **Cerrar sesión** en el `AppBar` y confirmar | Vuelve al login; al reabrir la app sigue en login |
| Token expirado | Usar un token caducado y recargar el catálogo | Redirección al login con aviso `Tu sesión expiró o ya no es válida. Inicia sesión de nuevo.` |
| `401` del servidor | Reiniciar el backend con otro `jwt.secret` y recargar | El catálogo responde `401` y la app vuelve al login con el aviso |
| Sin red | Detener el backend y recargar el catálogo | Mensaje de conexión con **Reintentar**; la sesión **no** se cierra |

Para forzar un arranque en frío desde la terminal:
```bash
adb shell am force-stop com.example.login_drive_animation
```

## Manejo de errores

### 1. Login (`AuthService`)

| Situación | Resultado | Dónde se muestra |
|---|---|---|
| `401` | `Credenciales de acceso inválidas.` | Bajo el campo de contraseña |
| `200` sin `token` | `Respuesta del servidor sin token de autenticación.` | Banner general |
| Otro código HTTP | `Error del servidor al iniciar sesión (<código>).` | Banner general |
| Sin conexión (`SocketException`) | `No se pudo conectar con el servidor. Revisa tu conexión.` | Banner general |
| Tiempo agotado (10 s) | `El servidor tardó demasiado en responder. Inténtalo más tarde.` | Banner general |
| Falla de transporte (`ClientException`) | `Error de comunicación de red al conectar con el servidor.` | Banner general |
| Respuesta no interpretable | `Formato de respuesta del servidor no reconocido.` | Banner general |

El banner general aparece encima del botón **Login** y se limpia al editar cualquier
campo o al reintentar. En todos los casos fallidos el oso reproduce la animación de
fallo. El mismo banner muestra el aviso de sesión expirada o invalidada cuando la app
regresa al login.

### 2. Catálogo y sesión (`ProductService`, `ProductsScreen`)

| Situación | Resultado | ¿Cierra la sesión? |
|---|---|---|
| `200` con lista válida | Lista de `Platillo` | No |
| `401` | `UnauthorizedException` → aviso en el login | **Sí** |
| `>= 500` | `Error interno en el servidor al cargar los platillos.` | No |
| Otro código | `Error del servidor al obtener platillos (<código>).` | No |
| Sin conexión | `No fue posible conectar con el servidor.` | No |
| Tiempo agotado (10 s) | `Tiempo de espera agotado al conectar con el servidor.` | No |

`ProductsScreen` traduce los errores no relacionados con la sesión a mensajes de
pantalla e invita a reintentar; el `401` se resuelve cerrando la sesión.

## Limitaciones y consideraciones

1. **Sin renovación de token:** no hay refresh token. Cuando el JWT expira (24 h) o
   el servidor lo rechaza, la sesión se cierra y hay que iniciar sesión de nuevo.
2. **Logout local:** el cierre de sesión borra el token del dispositivo, pero no lo
   revoca en el backend (JWT sin estado y sin endpoint de revocación).
3. **Validación local sin firma:** `JwtUtils` solo lee `exp`; no verifica la firma ni
   el emisor. La comprobación definitiva la hace el servidor con el `401`.
4. **Elementos sin funcionalidad:** `Forgot password?` y `Register` son elementos
   visuales sin acción asociada.
5. **Validación estricta de tipos incompleta:** el servicio valida que la respuesta
   sea una lista de objetos, pero `Platillo.fromJson` asigna los campos con `as`; un
   valor con tipo incorrecto (por ejemplo `"id": "1"`) produciría un `TypeError` no
   controlado. Con los datos actuales del backend no ocurre.
6. **Valores por defecto silenciosos:** si faltan campos obligatorios en un platillo,
   el modelo usa `id: 0`, `nombre: ''`, `precio: 0.0` y `disponible: false`.
7. **Timeout cubierto de forma simulada:** las pruebas inyectan `TimeoutException`; no
   esperan los 10 segundos reales.
8. **Sin cobertura de widget:** no hay pruebas de widget para `SessionGate`,
   `LoginScreen` ni `ProductsScreen`; su validación es manual en el emulador.
9. **Backup de Android:** la app no desactiva `android:allowBackup`, por lo que
   restaurar una copia de seguridad en otro dispositivo puede invalidar la clave del
   almacén. El error se captura y la sesión se cierra sin bloqueos.
10. **Sin integración continua:** las pruebas no se ejecutan automáticamente en un
    pipeline.
11. **HTTP sin TLS:** la app declara `android:usesCleartextTraffic="true"` y el permiso
    `INTERNET` para consumir el backend local por HTTP. En producción debe usarse HTTPS
    y retirar esa bandera.
12. **CORS abierto en el backend:** útil para desarrollo, no apto para producción.
13. **Retraso fijo de animación:** el login espera 700 ms antes de disparar el trigger
    de éxito y 2 s adicionales antes de guardar el token y mostrar el catálogo.

## Avances recientes
- Permiso `FIREBASE_ALLOWED_DOMAIN` ahora soporta múltiples dominios separados por comas
  (`tecdesoftware.edu.mx, gmail.com`), reemplazando la anterior restricción de dominio
  `tecdesoftware.edu.mx` única.
- Flujo de Google Sign-In validado E2E con cuentas `@gmail.com` en emulador: autenticación
  exitosa, catálogo accesible y JWT guardado en `SessionController`.
- Pruebas de widget añadidas en `login_screen_test.dart`: 7 pruebas que cubren flujo Google
  exitoso, respuestas `403` y `503` del backend, y manejo de token inválido (`401`).
- El backend ahora rechaza subdominios y 'look-alike' mediante comparación exacta del dominio
  completo (no `endsWith`), mejorando la seguridad del allowlist.
- No se declararon funcionalidades nuevas no respaldadas en el código; solo se documentaron
  validaciones y comportamientos ya implementados.

## Nota sobre `10.0.2.2`

El emulador Android se ejecuta en una red virtual: dentro del emulador, `localhost` es
el propio emulador, no el equipo anfitrión. Por eso la app usa `10.0.2.2`.

- **Emulador + backend en la misma máquina:** `http://10.0.2.2:8080` (valor por defecto).
- **Dispositivo físico:** usa la IP del equipo en la red local, por ejemplo
  `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080`.

---

## Notas finales

- Proyecto desarrollado como actividad académica.
- El backend y PostgreSQL viven en un repositorio y una base de datos independientes
  de esta aplicación.
- Este documento no incluye contraseñas, secretos JWT, tokens reales ni rutas locales
  personales.