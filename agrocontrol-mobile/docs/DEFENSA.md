# Defensa final: qué responder y dónde está el código

Cubre las preguntas que tenían huecos (06, 16, 20, 21, 22, 24 y 25). Para cada una: qué se hizo, dónde está y cómo demostrarlo en la APK.

---

## 25 · APK y recorrido de extremo a extremo

- **Archivo**: `AgroControl-movil-<versión>-<commit>.apk`, generado por `.github/workflows/apk.yml` (*Actions → APK Android → Run workflow → Artifacts*). Va con su SHA-256.
- **Identificador**: `bo.edu.upsa.agrocontrol` (`app.json → expo.android.package`), `versionCode 1`.
- **Proceso**: `expo prebuild` genera `android/` desde `app.json` → `./gradlew assembleRelease` empaqueta el JS dentro de la APK (Hermes) → no necesita Metro ni Expo Go.
- **APK, AAB y Expo Go**:
  - APK: se instala directo en el teléfono.
  - AAB: formato para Play Store, que genera las APK por dispositivo.
  - Expo Go: una app ajena que descarga el JS desde Metro. Si se apaga la PC, deja de funcionar.
- **Prueba sin Metro**: instalar con `adb install -r <apk>`, apagar la PC o desconectar el cable y abrir la app. Debe iniciar y mostrar el login.
- **Flujo para recorrer** (editar predio):
  1. `PredioForm.tsx` (validación con `validarPredio`).
  2. `prediosApi.editar` → `apiClient.pedir` (PUT con `version` y token).
  3. `PredioController` (Spring Boot) → PostgreSQL.
  4. Respuesta 200 con la versión nueva → `useEnvio` → `router.back()` → `useConsulta` recarga al enfocar → render.

## 22 · Sin conexión y sincronización

| Mínimo | Respuesta y evidencia |
|---|---|
| 1. Tipos de dato | Estado React (`useState`), SecureStore (sesión cifrada), SQLite (`predio_cache` = copia confirmada; `predio_pendiente`, `predio_alta`, `predio_baja` = cola sin confirmar; `sync_estado` = clave e intentos). |
| 2. Qué se protege | El token va en SecureStore (Keystore). SQLite solo guarda predios, nunca credenciales. Al cambiar de usuario o servidor se borra la copia (`AuthContext.entrar`). |
| 3. Qué funciona sin red | Consultar la copia, y crear, editar o eliminar predios como **pendientes**. Descargar y sincronizar necesitan al servidor: el botón se apaga y aparece un aviso. Parcelas, incidencias y gestión necesitan red. |
| 4. Confirmado o local | Cada tarjeta dice **PENDIENTE**, **ALTA PENDIENTE** o **BAJA PENDIENTE**. Las altas aún no tienen id del servidor (se muestran con id negativo). |
| 5. Estrategia | Cola en SQLite. `Idempotency-Key` por cambio, guardada antes de enviar. Hasta 3 reintentos con espera exponencial solo en fallos transitorios (`politicaSync.ts`). `version` para detectar conflictos. Una sola ronda a la vez (`sincronizar()` comparte la promesa en curso). |
| 6. Dos dispositivos | A y B editan el predio en versión 3. A sincroniza primero (pasa a versión 4). El PUT de B lleva versión 3 → **409**. El cambio de B queda pendiente con el motivo visible y **no se sobrescribe**. Lo mismo pasa con una baja: si la versión cambió, no se borra. |
| 7. Demostración | Modo avión → aparece la franja *Sin conexión* → editar o crear un predio → se ve PENDIENTE. Quitar el modo avión → la franja muestra *Conexión recuperada. N cambio(s) confirmados*. |

**Repregunta (POST sin idempotencia)**: si el POST llegó y se perdió la respuesta, reintentarlo crea un segundo predio. Aquí cada alta guarda su `Idempotency-Key` al crearse. El reintento envía la misma clave y `IdempotenciaFilter` (backend) devuelve la respuesta original sin volver a insertar. Un DELETE repetido que recibe 404 se toma como cumplido (`bajaYaAplicada`).

Código: `src/offline/cache.ts`, `src/offline/politicaSync.ts`, `src/hooks/useConexion.ts`, `src/components/AvisoRed.tsx`, `src/app/remoto/offline/`.

## 16 · Diagnóstico de errores

- **Clasificación** (`apiClient.pedir`). Son cuatro casos con mensajes distintos:
  - Sin red en el teléfono (dato de NetInfo).
  - Servidor inalcanzable (URL o backend caído).
  - Tiempo agotado (`AbortController`, 10 s).
  - HTTP con estado (`errorDeRespuesta`, que lee el `detail` del ProblemDetail).
- **Ya no hay `catch` vacíos**: los que antes se tragaban el error ahora lo registran y avisan.
  - Sesión ilegible → `registrarError` + aviso "No se pudo recuperar la sesión guardada".
  - Contar pendientes al cerrar sesión → ya no supone 0: registra el error y pide confirmación.
- **Registro**: `src/infra/log/registro.ts`. Guarda los últimos 20 errores, en memoria y redactados. Se ven en *Diagnóstico → Últimos errores registrados*. `useEnvio` y `useConsulta` registran cada fallo.
- **Respuestas fuera de orden**: `useConsulta` numera cada pedido y descarta los viejos. `apiClient` solo cierra la sesión si el 401 corresponde al token actual.

## 20 · JWT y almacenamiento seguro (mínimo 7)

Medidas activas para no exponer el token:

1. **ESLint `no-console: error`** en `src/`: un `console.log(token)` rompe el lint y el CI.
2. **`redactar()`** reemplaza los JWT (`eyJ…`), los `Bearer …` y los campos `token`/`password` por `[TOKEN OCULTO]` antes de guardar o mostrar cualquier error (probado en `tests/seguridad.test.ts`).
3. Los tests usan un JWT de prueba armado en el propio test; no hay tokens reales en el repo.
4. `.gitignore` excluye `.jks`, `.p12`, `.key`, `.pem` y `.env*.local`.

`usesCleartextTraffic`: se mantiene porque el backend de clase usa `http://` en la red local. Para producción, compilar con `AGRO_SOLO_HTTPS=1` lo desactiva (`app.config.js`; el perfil `production` de EAS ya lo trae) y el servidor sirve https con Caddy. El token de renovación tampoco aparece nunca en los logs (`redactar` cubre `tokenRenovacion`).

## 21 · Sesión vencida (mínimo 5)

- **Token de renovación** (backend `V29`, `RenovacionService`): el login de la app entrega un JWT de 8 h y un token opaco de 30 días. El servidor guarda solo su hash.
- `src/security/jwt.ts` lee el `exp` del JWT (sin verificar la firma: eso lo hace el servidor) con 30 s de margen:
  - Con la app abierta, un temporizador pide un JWT nuevo al llegar el `exp`.
  - Al volver del segundo plano (`AppState`) se vuelve a comprobar.
  - Al abrir la app con el JWT vencido se entra igual y se renueva; sin señal, se sigue trabajando con lo guardado.
- 401 del servidor → `renovarUnaVez()` en `apiClient.ts`: una sola renovación aunque fallen varios pedidos a la vez, y se reintenta el pedido.
- **Rotación y robo**: cada token de renovación sirve una vez. Si llega uno ya usado, el servidor revoca toda la familia.
- Solo si el servidor **rechaza** la renovación → `expirar()`: borra la sesión, avisa y `remoto/_layout` redirige al login. Los cambios offline **no** se borran: siguen para el mismo usuario.
- Cambiar la contraseña o el rol invalida los tokens de renovación (`token_version`). Pruebas: `tests/renovacion.test.ts` (app) y `RenovacionServiceTest` + `RenovacionPostgresTest` (backend).

## 06 · Adaptación de pantalla

- **Texto grande**: todo el texto respeta la escala de fuente de Android. Solo tienen tope:
  - Las etiquetas de la barra inferior: 1,3× y una línea; el lector de pantalla usa `accessibilityLabel`.
  - El título del Hero: 1,5×.
  - La franja de red: 1,4×.
  - Para validarlo: *Ajustes → Pantalla → Tamaño de fuente → máximo* y recorrer Inicio y un formulario.
- **Orientación**: vertical fija, por decisión de uso en campo con una mano. `KeyboardAvoidingView` + `ScrollView` evitan que el teclado tape *Guardar*. `SafeArea` respeta el notch y la barra de gestos.

## 24 · Calidad

- **CI** (`.github/workflows/ci.yml`): `tsc` + `expo lint` + **`vitest run`**, en cada push y en cada PR.
- **Pruebas**: 6 archivos, 51 casos.
  - Validaciones, reducer, cliente HTTP y reglas de gestión.
  - **Política de sincronización** (reintento, 409, claves, bajas).
  - **Seguridad** (redacción de tokens, vencimiento del JWT, mensaje sin red frente a servidor caído).
- **Tres casos para la defensa**:
  1. Válido: un 503 se reintenta y al segundo intento resuelve `ok` (`sincronizacion.test.ts`).
  2. Error controlado: sin red → `status 0` y mensaje "no tiene conexión" (`seguridad.test.ts`).
  3. Regla de negocio: un 409 no se reintenta y la baja no se aplica si cambió la versión (`sincronizacion.test.ts`).
- **No cubierto**: pruebas de componentes y de punta a punta en dispositivo (Detox o Maestro). En su lugar hay un procedimiento manual sobre la APK release: modo avión → editar → volver la red → ver la confirmación.
