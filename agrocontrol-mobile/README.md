# AgroControl Móvil — Guías 01 a 15

App Expo 58 + React Native + TypeScript. Adapta ParkFlow360 Mobile al proyecto:
**Cliente → Predio** y **Vehículo → Parcela** (relación 1:N por `predioId`).

Tiene dos zonas, a propósito separadas:

| Zona | Rutas | Dónde viven los datos |
|---|---|---|
| Práctica local | `/predios`, `/parcelas` | Memoria (reducer). Se reinician al cerrar la app. Solo visible en desarrollo o con `EXPO_PUBLIC_MODO_PRACTICA=1`: la APK abre directo en el login |
| Sistema real | `/remoto/...` (exige sesión) | Spring Boot + PostgreSQL; copia de predios en SQLite |

## Qué guía está en qué archivo

| Guía | Archivos |
|---|---|
| 01–02 Componentes, props, estilos | `src/components/`, `src/theme/` |
| 03 Expo Router | `src/app/` (`_layout.tsx`, `[id].tsx`, `+not-found.tsx`) |
| 04 Formularios y validación | `src/domain/validaciones.ts`, `PredioForm.tsx`, `ParcelaForm.tsx` |
| 05–06 CRUD local 1:N | `src/state/agroReducer.ts`, `src/state/AgroContext.tsx` |
| 07 Capas y contratos | `src/domain/reglas.ts`, `src/domain/contratos.ts`, `src/hooks/` |
| 08 HTTP | `src/infra/http/apiClient.ts`, `errores.ts`, `src/app/diagnostico.tsx`, `src/infra/log/registro.ts` |
| 09–10 CRUD REST | `prediosApi.ts`, `parcelasApi.ts`, `adaptadores.ts`, `src/app/remoto/` |
| 11 JWT y SecureStore | `src/state/AuthContext.tsx`, `src/security/sesionStorage.ts`, `src/security/jwt.ts`, `src/app/remoto/_layout.tsx` |
| 12 Sin conexión | `src/offline/db.ts`, `src/offline/cache.ts`, `src/offline/colaCampo.ts`, `src/offline/reglasCampo.ts`, `src/offline/politicaSync.ts`, `src/hooks/useConexion.ts`, `src/components/AvisoRed.tsx`, `src/app/remoto/offline/` |
| 13 Cámara y galería | `src/app/remoto/incidencias/[id].tsx`, `incidenciasApi.ts` |
| 14 Pruebas | `tests/*.test.ts` (Vitest, reglas puras), `tests/componentes/` (Jest + Testing Library), `.maestro/` (recorridos en el teléfono) |
| 15 APK | `app.json`, `eas.json`, `.github/workflows/apk.yml` |

## Además de las guías

| Pantalla | Archivos |
|---|---|
| Mapa satelital (WebView + Leaflet dentro de la APK; las imágenes sí necesitan internet) | `src/app/remoto/mapa/`, `src/infra/mapa/`, `scripts/empaquetar-leaflet.mjs` |
| Clima, labores, insumos, maquinaria, personal y finanzas | `src/app/remoto/<módulo>/`, `src/infra/http/gestionApi.ts`, `src/domain/gestion.ts`, `src/models/gestion.ts` |
| Diseño: paisaje, barra inferior, tarjetas | `src/components/Paisaje.tsx`, `BarraInferior.tsx`, `ui.tsx`, `src/theme/` |

**Fotos:** el `fetch` de Expo 58 no acepta `{ uri, name, type }` en `FormData`. Se envía un `File` de `expo-file-system` (`incidenciasApi.ts`).

## Verificar

```bash
npm install
npx tsc --noEmit
npx vitest run        # reglas puras
npx jest              # componentes (React Native Testing Library)
npx expo lint
npx expo-doctor
```

La guía para la defensa oral (qué responder en las preguntas 06, 16, 20, 21, 22, 24 y 25 y dónde está el código) está en [`docs/DEFENSA.md`](docs/DEFENSA.md).

### Recorridos en el teléfono (Maestro)

Con la app instalada y el backend encendido: `maestro test .maestro` (o `npm run test:e2e`). `01-pestanas` entra y comprueba que las pestañas conservan su estado; `02-incidencia-sin-senal` activa el modo avión, registra una incidencia y verifica que se envía sola al volver la red. El servidor y el usuario se cambian con `-e SERVIDOR=... -e EMAIL=...`.

## Obtener la APK

- **GitHub Actions**: pestaña *Actions* → **APK Android** → *Run workflow*. Al terminar, la APK queda en *Artifacts* (`apk-agrocontrol`) junto con su SHA-256. Con una etiqueta `movil-v1.0.0` también se publica en *Releases*.
- El flujo corre `tsc`, `expo lint`, `vitest` y `jest` antes de compilar: si algo falla, no se genera la APK.
- Con los secretos de firma configurados (ver **Producción**), la APK sale firmada con la clave propia de AgroControl; sin ellos, con la de depuración y un aviso en el resumen del flujo.
- La APK no se guarda dentro del repositorio: es un binario que se regenera desde el código. Git no es un almacén de compilados.

## Compilar la APK en la PC (sin EAS)

```bash
npx expo prebuild -p android --clean
cd android
JAVA_HOME=/usr/lib/jvm/java-21-openjdk NODE_ENV=production ./gradlew assembleRelease
# app/build/outputs/apk/release/app-release.apk
adb install -r app/build/outputs/apk/release/app-release.apk
```

La APK abre sin Metro ni Expo Go. Sin las variables `AGRO_KEYSTORE*` va firmada con la clave de depuración: sirve para la defensa, no para Play Store.
En la nube: `eas build -p android --profile preview` (APK) o `production` (AAB, solo https).

## Conectar con el backend

- Emulador: `http://10.0.2.2:8080` (valor por defecto).
- Teléfono real: `http://<IP-de-la-PC>:8080`, escrito en el login, con ambos en la misma red.
- Por cable USB, sin abrir el backend a la red: `adb reverse tcp:8080 tcp:8080` y en el login `http://localhost:8080`.
- El backend necesita las migraciones `V28` (columna `version` de predio y parcela) y `V29` (tokens de renovación).

Solo el rol ADMINISTRADOR modifica predios y parcelas: la app oculta los botones, pero quien lo impide es Spring Security.

## Sin conexión: qué hace y qué no

- Android avisa los cambios de red (`@react-native-community/netinfo`). Sin red aparece una franja en todas las pantallas privadas que lleva a **Sin conexión**.
- Sin conexión se **crean, editan y eliminan** predios. Cada cambio queda en una cola en SQLite con su propia `Idempotency-Key`. El backend (`IdempotenciaFilter`) procesa cada clave una sola vez, así que un reintento nunca duplica un registro.
- Al volver la red, la cola se envía sola. También se puede enviar con **Sincronizar**. Cada envío se reintenta hasta 3 veces con espera creciente (1 s, 2 s), pero solo si el fallo es transitorio: sin red, 408, 429 o 5xx.
- Un **409** (otro usuario cambió el predio) no se fuerza ni se reintenta: queda pendiente, con el motivo y el número de intentos visibles, hasta que una persona lo descarte.
- Una baja comprueba antes la versión del servidor: si alguien editó el predio, no se borra.
- **Labores e incidencias también funcionan sin señal.** "Iniciar" y "Marcar como hecha" se guardan en cola y la labor se muestra ya cambiada, marcada *pendiente de envío*. Una incidencia nueva (con su foto, opcional) queda en el teléfono; la foto se copia a la carpeta de documentos de la app para que Android no la borre. Al volver la red se envía todo en orden: incidencias, fotos y labores.
- Cada envío lleva su `Idempotency-Key` **desde el primer intento en línea**: si la respuesta se perdió, el reintento desde la cola no duplica nada.
- Las listas de labores, incidencias y parcelas guardan su última copia: sin señal se muestran con el aviso "copia guardada hace…".
- La pantalla **Sin conexión** muestra todo lo que está en cola, con sus errores, y permite descartarlo.
- Parcelas (alta y edición) siguen necesitando conexión.

## Sesión: JWT + token de renovación

- El login de la app pide `renovable: true` y el backend (migración `V29`) entrega, además del JWT de 8 h, un **token de renovación** de 30 días. Los dos se guardan cifrados en el Keystore (SecureStore).
- Cuando el JWT vence (temporizador, al volver a la app o con un 401), la app pide uno nuevo a `/api/auth/renovar` **sin la contraseña** y reintenta el pedido. El usuario no lo nota.
- **Rotación**: cada token de renovación sirve una sola vez y el servidor entrega otro. Si llega uno ya usado (alguien lo copió), el servidor revoca toda la familia y hay que volver a entrar.
- Aunque lleguen varios 401 a la vez, la app hace **una sola** renovación (`renovarUnaVez` en `apiClient.ts`): dos con el mismo token parecerían un robo.
- Sin señal, la sesión **no** se cierra: se puede abrir la app en el campo con el JWT vencido y trabajar con lo guardado; se renueva al volver la red.
- Cambiar la contraseña o el rol, o desactivar al usuario, invalida los tokens de renovación (`token_version`). **Cerrar sesión** avisa a `/api/auth/salir`.
- El servidor guarda solo el hash SHA-256 del token, nunca el valor. Los logs de la app lo ocultan (`redactar`).
- Quien valida todo es siempre el servidor; la app solo lee el `exp` del JWT para adelantarse.

## Producción: https y firma propia

**https.** El servidor de producción ya sirve https con Caddy (`compose.prod.yaml` y `despliegue/README.md`). Para que la app **rechace** `http://`, se compila con `AGRO_SOLO_HTTPS=1` (`app.config.js` pone `usesCleartextTraffic: false`):
- EAS: el perfil `production` ya lo trae.
- GitHub Actions: variable del repositorio `AGRO_SOLO_HTTPS` = `1` (*Settings → Secrets and variables → Actions → Variables*).
- Sin esa variable se sigue permitiendo `http://`, que es lo que usa el backend de clase en la red local.

**Clave de firma.** Se crea una sola vez y se guarda fuera del repositorio (`.gitignore` excluye `*.jks`). Si se pierde, no se pueden publicar actualizaciones de la misma app:
```bash
keytool -genkeypair -v -keystore agrocontrol.jks -alias agrocontrol -keyalg RSA -keysize 2048 -validity 10000
base64 -w0 agrocontrol.jks > agrocontrol.jks.b64      # en Windows: certutil -encode agrocontrol.jks agrocontrol.jks.b64
```
En GitHub, *Settings → Secrets and variables → Actions → Secrets*:

| Secreto | Valor |
|---|---|
| `AGRO_KEYSTORE_BASE64` | contenido de `agrocontrol.jks.b64` (con `certutil`, sin las líneas `-----BEGIN/END`) |
| `AGRO_KEYSTORE_PASSWORD` | contraseña del almacén |
| `AGRO_KEY_ALIAS` | `agrocontrol` |
| `AGRO_KEY_PASSWORD` | contraseña de la clave |

`plugins/firma-release.js` escribe la firma en `android/app/build.gradle` al generarlo, leyendo esas variables. En la PC se usan igual: `AGRO_KEYSTORE=/ruta/agrocontrol.jks AGRO_KEYSTORE_PASSWORD=… AGRO_KEY_ALIAS=agrocontrol AGRO_KEY_PASSWORD=… ./gradlew assembleRelease`. El flujo de GitHub muestra la huella del certificado de cada APK.

## Límites conocidos

- Las cinco pantallas principales son pestañas de expo-router (`src/app/remoto/(tabs)/`): cada una conserva su estado al cambiar. En tablet el contenido se centra con un ancho máximo de 640 px.
- La app está fija en vertical (`orientation: portrait`): es de uso en campo, con una mano. El texto respeta el tamaño de letra del sistema; solo la barra inferior (1,3×) y el título grande (1,5×) tienen tope para no desbordarse.
- Por defecto `usesCleartextTraffic` está activo porque el backend de clase usa `http://` en la red local; para producción ver **Producción: https y firma propia**.
