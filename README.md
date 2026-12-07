<p align="center"><img src=".github/banner.svg" width="100%" alt="Banner de AgroControl"/></p>

# AgroControl

[![CI](https://github.com/NeckHurtttt/AgroControl/actions/workflows/ci.yml/badge.svg)](https://github.com/NeckHurtttt/AgroControl/actions/workflows/ci.yml)
![Java 21](https://img.shields.io/badge/Java-21-orange)
![Spring Boot](https://img.shields.io/badge/Spring%20Boot-3-6DB33F)
![React](https://img.shields.io/badge/React-TypeScript-3178C6)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-336791)

Sistema de gestión agrícola, web y móvil: predios, parcelas, campañas, labores, insumos y cosechas, más mapa satelital, clima, maquinaria, personal, finanzas y trazabilidad con QR.

## Inicio rápido (sin instalar Java, Node ni PostgreSQL)

Solo hace falta **Docker** ([Docker Desktop](https://www.docker.com/products/docker-desktop/) en Windows/Mac).

| Sistema | Encender | Apagar |
|---|---|---|
| Windows | doble clic en **`iniciar.cmd`** | doble clic en `detener.cmd` |
| Linux / Mac | `./iniciar.sh` | `./detener.sh` |

Se abre solo en **http://localhost:8080**. La primera vez tarda unos minutos porque arma todo; después arranca en segundos y los datos quedan guardados.

| Entrar como | Email | Contraseña |
|---|---|---|
| Administrador (ve todo) | `sergio@agrocontrol.com` | `agro123` |
| Jefe de campo | `jefe@agrocontrol.com` | `agro123` |
| Operario | `operario1@agrocontrol.com` | `agro123` |
| Almacenero | `almacen@agrocontrol.com` | `agro123` |
| Supervisor | `supervisor@agrocontrol.com` | `agro123` |

En la pantalla de login también hay un botón por rol que completa el usuario. Para empezar con la base limpia: `docker compose down -v` y volver a iniciar.

### ¿Algo no anda?

| Mensaje | Qué hacer |
|---|---|
| "Falta Docker" / "Docker no está abierto" | Instalar o abrir Docker Desktop y esperar a que diga *running* |
| "port is already allocated" (8080 o 5433) | Otra cosa usa ese puerto: cerrar el backend que esté corriendo con `mvn`/IntelliJ, o el otro Postgres |
| "No respondió a tiempo" | Ver el error con `docker compose logs app` |
| La web dice "Debe iniciar sesión" | La sesión venció (dura 8 h): volver a entrar |
| La app se reinicia sola y el log dice `UnknownHostException: db` | La base quedó apagada: volver a ejecutar `iniciar` |

### Actualizar a una versión nueva

Tus datos se conservan: al arrancar, Flyway aplica solo las migraciones que falten.

```bash
docker compose exec db pg_dump -U postgres agrocontrol > respaldo.sql   # 1. con la app encendida, por si acaso
git pull                                                                # 2. baja la versión nueva
./iniciar.sh                                                            # 3. o doble clic en iniciar.cmd
```

Si una migración falla, el error sale en `docker compose logs app`. V10 se detiene a propósito si encuentra una cosecha con una unidad distinta de t, kg o qq (o sus variantes en palabras).

### Para programar

```bash
docker compose up -d db                          # 1. solo la base (puerto 5433)
cd backend                                       # 2. API en http://localhost:8080
AGROCONTROL_DB_URL=jdbc:postgresql://localhost:5433/agrocontrol ./mvnw spring-boot:run
cd frontend && npm install && npm run dev        # 3. en otra terminal: web en http://localhost:5173
```

`./mvnw` (o `mvnw.cmd` en Windows) descarga Maven solo: no hace falta instalarlo. Las pruebas: `./mvnw test` en `backend/` y `npm run test:run` en `frontend/`, y los recorridos en navegador con `npm run test:e2e` (la primera vez, `npx playwright install chromium`; necesitan la app arriba); GitHub las corre en cada PR (`.github/workflows/ci.yml`).

## Recorridos

**Registrar un predio y su parcela**

![Alta de un predio y una parcela en la web](docs/gifs/web-registro.gif)

**Mapa, clima, maquinaria y finanzas**

![Recorrido por los módulos de gestión](docs/gifs/web-gestion.gif)

**Buscar con `Ctrl K` y elegir cómo navegar**

![Buscador y modos de navegación](docs/gifs/web-navegacion.gif)

**App móvil en un teléfono Android** (rol jefe de campo)

<p align="center"><img src="docs/gifs/movil.gif" width="300" alt="App móvil: inicio, mapa, labores, predios y clima"/></p>

## Estructura del repositorio

```
AgroControl/
├── iniciar.sh / .cmd   Arranca todo con Docker (y detener.sh / .cmd lo apaga)
├── compose.yaml        Base de datos + aplicación
├── backend/            API REST · Java 21 + Spring Boot + JPA + Flyway
├── frontend/           Web · React + TypeScript + Vite
├── agrocontrol-mobile/  App móvil de las guías · React Native + TypeScript (Expo)
├── database/           Scripts SQL de clase y foto del esquema (ver database/README.md)
├── despliegue/         Guía para subirlo a un servidor con HTTPS
└── docs/               Visión, glosario, requerimientos y decisiones
```

## 1. Problema
Reemplazar el registro manual y disperso de la operación agrícola por un sistema digital que dé trazabilidad completa — quién hizo qué, cuándo, con qué insumos, y con qué resultado — a nivel de parcela y campaña, sin tomar decisiones agronómicas por el usuario.
## 2. Objetivo del MVP 
Desarrollar un sistema web/móvil para planificar campañas, registrar labores e insumos, controlar responsables y capturar cosechas, ofreciendo una bitácora completa por parcela. 

## 3. Actores principales
- Administrador
- Jefe de campo 
- Operario 
- Almacenero 
- Supervisor
 ## 4. Alcance inicial 
- Predios y parcelas 
- Cultivos
- Campañas 
- Labores
- Asignaciones 
- Insumos 
- Movimientos de insumos
- Bitacora de campo 
- Cosecha
- Incidentes 
- Dashboard 

Agregado después del MVP: mapa y clima, costos y finanzas, maquinaria, personal, almacenes y recetas, varias empresas, importación desde Excel y trazabilidad con QR.
## 5. Fuera de alcance
 - Sensores IoT
- Facturación fiscal
- GPS en tiempo real 
- IA para prescribir dosis o tratamientos (RN-10)
 ## 6. Stack objetivo del semestre 
- Backend: Java 21 + Spring Boot
- Base de datos: PostgreSQL + Flyway 
- Web: React + TypeScript 
- Móvil: React Native + TypeScript 
- Pruebas API: Postman
- Contenedores: Docker / Docker Compose 
- Versionado: Git + GitHub 
- CI: GitHub Actions
- IA: asistente opcional con la API de Claude (solo con `ANTHROPIC_API_KEY`); no prescribe dosis (RN-10)
 ## 7. Estado actual 
- Documentación de visión, glosario, backlog y modelo relacional v0.1.
- Base de datos PostgreSQL versionada con Flyway.
- Backend con API REST, login JWT, permisos por rol, auditoría, validación, CORS y Swagger.
- Frontend web conectado a la API para todo el flujo: predio → parcela → campaña → labores e insumos → cosecha, y los módulos de gestión de la sección 11.
- App móvil (Expo) con las guías 01 a 15, mapa, clima, labores, insumos, maquinaria, personal y finanzas. APK probada en un teléfono Android real: login, CRUD con conflicto 409, modo sin conexión, cámara y rol jefe de campo.
- Pruebas al 02/12/2026: 304 de backend, 105 de web, 15 recorridos en navegador y 33 de móvil.
- Sin probar en teléfono: elegir foto de la galería, iniciar una labor y los roles operario, almacenero y supervisor.
 ## 8. Documentación 
- `docs/01-vision/vision-v0.1.md` 
- `docs/01-vision/glossary-v0.1.md` 
- `docs/02-requirements/backlog-v0.1.md`
- `docs/02-requirements/model-relational-v0.1.md`
- `docs/02-requirements/matriz-rf-rn-parcial1.md` (18 RF y 10 RN del banco, con corte, estado y evidencia)
- `docs/02-requirements/casos-de-uso-flujo1.md` (casos de uso del primer flujo en Given-When-Then)
- `docs/03-decisions/` 
## 9. Regla de trabajo
 Cada cambio importante debe ser comprensible, trazable y defendible. El repositorio es la fuente de verdad del proyecto

## 10. Base de datos
El backend (`backend/`) usa Spring Boot + Spring Data JPA + Flyway sobre PostgreSQL.

1. Crea una base de datos local vacía llamada `agrocontrol` en PostgreSQL (Flyway crea el esquema `agrocontrol` y sus tablas al arrancar, con las migraciones V1 a V29; ver [`database/README.md`](database/README.md)). Con Docker también sirve `docker compose up -d`, que levanta Postgres 17 en el puerto 5433.
2. Configura las credenciales por variables de entorno (opcional, ya tienen valores por defecto para desarrollo local):
   - `AGROCONTROL_DB_URL` (por defecto `jdbc:postgresql://localhost:5432/agrocontrol`)
   - `AGROCONTROL_DB_USER` (por defecto `postgres`)
   - `AGROCONTROL_DB_PASSWORD` (por defecto `postgres`)
3. Ejecuta la clase `com.agrocontrol.AgroControlApplication` (no `Main`, que sigue siendo solo una demo en memoria sin base de datos). Al iniciar, Flyway aplica la migración y la app imprime cuántos roles hay en la base de datos, confirmando la conexión.

Las migraciones que ejecuta Flyway viven en `backend/src/main/resources/db/migration/` y son la única fuente de verdad; `database/esquema_actual.sql` es la foto completa del esquema resultante (V1 a V29) para consultarlo de un vistazo.

**Cambio del 02/12/2026:** la columna `version` de predio y parcela pasó de `V14` a `V28`. Una base que aplicó la `V14` anterior (rama `feat/movil-final`) no arranca con esta versión: hay que crearla de nuevo (`docker compose down -v` **borra los datos**; antes, sacar un respaldo). Una base que solo tenía hasta V13 se actualiza sola.

Los demás scripts de `database/` (creación manual, semilla y pruebas) se describen en [`database/README.md`](database/README.md).

## 11. API REST
Con el backend en marcha (`http://localhost:8080`). Swagger UI: `http://localhost:8080/swagger-ui.html`. Ejemplos listos en [`requests.http`](requests.http).

| Recurso | Endpoints | Reglas principales |
|---------|-----------|--------------------|
| Roles | `GET/POST /api/roles`, `GET/PUT/DELETE /api/roles/{id}` | Nombre único (409); no se borra un rol con usuarios (409) |
| Login | `POST /api/auth/login`, `GET /api/auth/me`, `POST /api/auth/cambiar-password` | Email o contraseña incorrectos dan el mismo 401; usuario inactivo no entra. Cambiar la clave exige la actual (400), 8 a 72 caracteres y devuelve un token nuevo |
| Usuarios | `GET/POST /api/usuarios`, `GET/PUT /api/usuarios/{id}`, `POST /api/usuarios/{id}/desactivar`, `/activar`, `/restablecer-password` | Rol existente (404); email único (409); contraseña con BCrypt. Solo el administrador escribe. Nadie se desactiva a sí mismo y siempre queda un administrador activo (409). Restablecer genera una clave temporal de 12 caracteres que se muestra una sola vez |
| Predios | `GET/POST /api/predios`, `GET/PUT/DELETE /api/predios/{id}` | No se borra un predio con parcelas (409) |
| Parcelas | `GET/POST /api/parcelas?predioId=`, `GET/PUT/DELETE /api/parcelas/{id}` | Código único por predio (409); no se borra con campañas (409) |
| Cultivos | `GET/POST /api/cultivos` | Nombre único (409) |
| Campañas | `GET/POST /api/campanas?parcelaId=`, `POST /{id}/iniciar`, `POST /{id}/finalizar`, `GET /{id}/avance` | Una campaña abierta por parcela (409); transiciones PLANIFICADA → EN_CURSO → FINALIZADA |
| Labores | `GET/POST /api/labores?campanaId=`, `POST /{id}/iniciar`, `POST /{id}/ejecutar`, `GET/POST /{id}/consumos`, `GET /asignaciones`, `POST /{id}/asignaciones` | No se planifica, ejecuta ni consume en una campaña finalizada (409); el consumo descuenta stock y registra una SALIDA en la misma transacción; el operario solo toca sus labores asignadas (403) |
| Insumos | `GET/POST /api/insumos`, `PUT /api/insumos/{id}`, `GET /api/insumos/salidas?desde=&hasta=`, `GET/POST /api/insumos/{id}/movimientos` | El stock solo cambia por movimientos; no puede quedar negativo (409); la fila se bloquea (`SELECT … FOR UPDATE`) para que dos movimientos simultáneos no se pisen. Cada insumo tiene categoría (semillas, fertilizantes, agroquímicos, **combustibles**, **aceites y grasas**, **repuestos**, otros) y stock mínimo que avisa "por agotarse"; `/salidas` suma lo que salió del almacén en el período (por defecto, el mes) |
| Cosechas | `GET/POST /api/cosechas?campanaId=` | Solo campañas EN_CURSO o FINALIZADA (409) |
| Incidencias | `GET/POST /api/incidencias?parcelaId=`, `POST /{id}/atender`, `POST /{id}/resolver` | Parcela, campaña o labor (al menos una) y coherentes entre sí; ABIERTA → EN_ATENCION → RESUELTA (resolver pide cómo); las cierran administrador, jefe y supervisor |
| Bitácora de campo | `GET/POST /api/labores/{id}/bitacora`, `GET /api/parcelas/{id}/bitacora` | RF-09 y RF-14. Se cierra cuando la campaña se finaliza (409); el operario solo anota en sus labores (403) |
| Auditoría | `GET /api/auditoria?entidad=&idEntidad=` | RF-16, solo ADMINISTRADOR. Se llena sola: los casos de uso marcados con `@Auditable` (crear, editar o borrar predios y parcelas, transiciones de campaña y labor, stock, cosechas, usuarios y roles) dejan quién, qué y cuándo |

### Módulos de gestión

Qué rol entra a cada ruta lo decide `SecurityConfig`. El detalle de cada petición está en Swagger.

| Módulo | Rutas principales | Para qué |
|---|---|---|
| Mapa | `GET /api/mapa`, `PUT /api/parcelas/{id}/geo` | Contorno y centro de cada parcela sobre imagen satelital |
| Costos | `/api/campanas/{id}/costos` (gastos, presupuesto, precio) | Cuánto cuesta y cuánto deja cada campaña |
| Finanzas | `/api/finanzas/...` (tipo de cambio, cuentas, ventas, comparativo, libro) | Deudas, pagos y ventas de grano |
| Almacenes | `/api/almacenes/...`, `/api/recetas`, `/api/labores/{id}/orden` | Depósitos, traspasos, lotes por vencer, recetas y órdenes con firma |
| Maquinaria | `/api/maquinas/...` | Horas, uso y mantenimiento |
| Personal | `/api/personal/...` | Jornales, trabajadores y contratistas |
| Origen | `/api/campanas/{id}/origen`, `GET /api/publico/origen/{token}` | Trazabilidad del lote con QR; la consulta pública no pide cuenta |
| Empresas | `POST /api/registro`, `GET /api/empresa` | Varias empresas en una instalación, separadas con Row Level Security |
| Importar y resumen | `/api/importar/...`, `GET /api/resumen-semanal` | Cargar planillas y ver lo hecho en la semana |
| Avisos | `/api/push/...` | Notificaciones web |
| Asistente | `GET/POST /api/asistente` | Opcional, con `ANTHROPIC_API_KEY` |
| Fotos | `GET/POST /api/incidencias/{id}/fotos` | Multipart, hasta 5 MB |

`PUT` de predio y parcela acepta `version`: si otro lo cambió antes, responde **409** y no pisa el dato.

- Errores con formato `ProblemDetail` (`type`, `title`, `status`, `detail`, `instance` y `errores` por campo en los 400), desde `GlobalExceptionHandler`.
- CORS autoriza `http://localhost:5173` (web) y `http://localhost:8081` (Expo web) por defecto; se cambia con `AGROCONTROL_CORS_ORIGINS`.
- Tests: `mvn test` corre los unitarios (Mockito y MockMvc con la seguridad real) y `PersistenciaPostgresTest`, que levanta un PostgreSQL 17 con Testcontainers para probar migraciones, mapeos y el bloqueo de stock. Sin Docker ese test se salta.

### Login y permisos por rol
Toda la API (salvo `POST /api/auth/login`, `/api/health` y Swagger) exige `Authorization: Bearer <token>`. El token es un JWT HS256 que dura 8 h; su `sub` es el id del usuario, y el backend lo usa como "quién registra" en cosechas, consumos, movimientos e incidencias (el cliente ya no manda `usuarioId`). `SecurityConfig` aplica la matriz de permisos: **401** sin token y **403** si el rol no puede hacer la operación. La web oculta además lo que el rol no puede usar.

| Rol | Email | Ve / puede |
| --- | --- | --- |
| Administrador | sergio@agrocontrol.com | Todo, incluidas las pantallas Usuarios y Auditoría; único que edita predios y parcelas |
| Jefe de campo | jefe@agrocontrol.com | Cultivos, campañas, planificar labores y asignar operarios, cosechas, incidencias y bitácora |
| Operario | operario1@agrocontrol.com | "Mis labores" (solo las asignadas): ejecutar, registrar insumos usados, anotar en la bitácora y reportar incidencias |
| Almacenero | almacen@agrocontrol.com | Insumos y movimientos, registrar cosechas |
| Supervisor | supervisor@agrocontrol.com | Todo en lectura e indicadores; además registra incidencias y observaciones de campo (RF-09, RF-12) |

Contraseña de demo de todos: `agro123` (migración `V3__usuarios_login.sql`). La clave de firma se cambia con `AGROCONTROL_JWT_SECRET` (mínimo 32 caracteres) y la duración con `AGROCONTROL_JWT_HORAS`.

Cada petición con token se compara con la cuenta real (`EstadoCuentaFilter`): un usuario desactivado o con la clave, o el rol, recién cambiados pierde su sesión al instante (401), y con la clave pendiente solo puede cambiarla (403 en lo demás).

### Corregir y anular

Nada se borra (RN-09): lo planificado se edita y lo que ya pasó se anula con motivo, y queda tachado en el historial y fuera de los totales. Todo pasa por `@Auditable`.

| Recurso | Rutas | Reglas |
|---|---|---|
| Labores | `PUT /api/labores/{id}`, `POST /{id}/cancelar`, `POST /{id}/reabrir` | Editar antes de empezar; cancelar pendientes; reabrir ejecutadas. Exigen campaña abierta. Asignar un operario la pasa a `ASIGNADA` (RN-03) |
| Campañas | `PUT /api/campanas/{id}`, `POST /{id}/cancelar`, `/marcar-perdida`, `/reabrir` | Editar y cancelar una planificada; finalizar o perder una en curso, y sus labores pendientes se cancelan; reabrir una finalizada o perdida si la parcela no tiene otra abierta |
| Cultivos | `PUT /api/cultivos/{id}` | Nombre único |
| Cosechas | `POST /api/cosechas/{id}/anular`; `fecha` opcional al registrar | Solo en campañas en curso (RN-06); la fecha no puede ser futura ni anterior al inicio |
| Consumos | `POST /api/labores/{laborId}/consumos/{id}/anular` | Devuelve el stock con una entrada compensatoria |
| Movimientos | `POST /api/insumos/{id}/movimientos/{movId}/anular`, `POST /api/insumos/{id}/ajustes` | Solo los `MANUAL` y `AJUSTE`; crea el inverso. 409 si dejaría stock negativo. El ajuste registra la diferencia con el conteo físico |
| Incidencias | `POST /api/incidencias/{id}/anular` | Desde `ABIERTA` o `EN_ATENCION` |

Cada anulación exige `motivo` (200 caracteres; el del ajuste, 150) y anular dos veces responde 409. `stock_actual` siempre es igual a entradas menos salidas, contando anulados e inversos.

### Datos veraces

- **Unidades:** las cosechas se registran en `t`, `kg` o `qq` (46 kg). `GET /api/cosechas` y `/api/campanas/{id}/avance` ya traen las toneladas calculadas (RN-07, ADR-003).
- **Hora:** la imagen corre en `America/La_Paz` y la base guarda UTC.
- **Parcela:** iniciar o reabrir una campaña la pasa a `EN_PRODUCCION`; finalizar o perderla, a `DISPONIBLE`. Una parcela `EN_DESCANSO` no admite campañas (409), `EN_PRODUCCION` no se pide a mano (409) y con campaña en curso no se cambia el estado (409).

### Instalación en producción

El perfil `produccion` arranca sin datos de ejemplo: Flyway usa `db/migration` + `db/produccion` (solo los 5 roles) en vez de `db/migration` + `db/demo`. **Requiere una base vacía**: una base creada con un perfil no abre con el otro. Hasta completar la Parte 3 (HTTPS, copias, puertos) no debe exponerse a internet.

| Variable | Uso |
|---|---|
| `SPRING_PROFILES_ACTIVE=produccion` | Activa el perfil; sin ella arranca la demo |
| `AGROCONTROL_JWT_SECRET` | Obligatoria, mínimo 32 caracteres; sin ella no arranca |
| `AGROCONTROL_ADMIN_EMAIL`, `AGROCONTROL_ADMIN_PASSWORD` | Primer administrador, mínimo 8 caracteres; deberá cambiar la clave al entrar. Se ignoran si ya hay usuarios |
| `AGROCONTROL_DB_PORT`, `AGROCONTROL_APP_PORT` | Puertos publicados por Compose (5433 y 8080 por defecto) |

Con esas variables en un archivo: `docker compose --env-file .env.produccion.local up -d --build`.

Si cambian de carpeta las migraciones y `mvn` falla con "more than one migration with version", hay que borrar `backend/target` (`./mvnw clean`).

### Arquitectura por módulo
```
<modulo>/
├── domain/                       Entidad + puerto de salida (<Entidad>Repository)
├── application/                  Casos de uso (<Entidad>Service, sin anotaciones de Spring salvo @Transactional)
└── infrastructure/
    ├── config/                   @Bean que crea el servicio
    └── adapter/
        ├── in/web/               @RestController + DTOs (records)
        └── out/persistence/      JpaRepository + PersistenceAdapter (implementa el puerto)
```
El dominio no conoce JPA: cada entidad tiene su `*JpaEntity` y su `*PersistenceMapper` en `out/persistence/`, y los estados son `enum` del dominio (ver `docs/06-defensa/notas-capitulo-05.md`).

## 12. Frontend web
React + TypeScript + Vite en `frontend/`, organizado por features: `auth`, `predios`, `parcelas`, `cultivos`, `campanas`, `labores`, `insumos`, `cosechas`, `incidencias`, `usuarios`, `mapa`, `operacion` (maquinaria y personal), `finanzas`, `almacen`, `origen`, `campo` y otros. `Ctrl K` busca cualquier sección. Se entra con login, y el menú, las rutas y los botones dependen del rol. El panel de inicio resume la operación con datos en vivo.

```bash
cd frontend
npm install
npm run dev
```

La URL de la API se configura en `frontend/.env.development` (`VITE_API_URL=http://localhost:8080/api`). Las variables `VITE_` terminan en el navegador: nunca guardar secretos ahí.

### Una sola aplicación (entrega / despliegue)
El perfil Maven `fullstack` compila el frontend y lo mete en el jar del backend, que sirve la web y la API desde el mismo puerto (sin CORS):

```bash
cd backend
./mvnw -Pfullstack package
java -jar target/AgroControl-1.0-SNAPSHOT.jar   # web en http://localhost:8080, API en /api, Swagger en /swagger-ui.html
```

El perfil descarga su propio Node en `backend/target/` (no hace falta tenerlo instalado) y construye con `npm run build:jar`, que usa `frontend/.env.jar` (`VITE_API_URL=/api`). Las rutas de React (`/predios`, `/parcelas`...) las resuelve `SpaConfig`, que responde `index.html`. Para desarrollar se siguen usando `./mvnw spring-boot:run` y `npm run dev` por separado. El `Dockerfile` de la raíz hace exactamente esto dentro de un contenedor (lo usan `iniciar.sh` / `iniciar.cmd`).

## 13. App móvil
Expo + React Native + TypeScript en `agrocontrol-mobile/`, la app de las guías móviles 01 a 15. Adapta ParkFlow360 Mobile al dominio de AgroControl (Predio → Parcela, 1:N): práctica local, CRUD contra la API con login JWT, modo sin conexión, fotos de incidencias, mapa, clima, módulos de gestión y APK. Detalle de cada guía en [`agrocontrol-mobile/README.md`](agrocontrol-mobile/README.md).

```bash
cd agrocontrol-mobile
npm install
emulator -avd AgroControl &   # o encenderlo desde el Device Manager de Android Studio
npm run android               # instala Expo Go en el emulador y abre la app
```

Expo encuentra el emulador con `ANDROID_HOME` (normalmente `~/Android/Sdk`). Si dice "No Android connected device found", falta esa variable o el emulador no está encendido.

## 14. Estrategia Git
- `main` es la rama estable: siempre compila y arranca.
- Cada tema se trabaja en una rama propia (`feat/...`, `fix/...`, `docs/...`, `defensa/...`) y entra a `main` con un pull request revisado por otro integrante; una vez unida, la rama se borra.
- Los commits siguen Conventional Commits (`feat(api): ...`, `fix: ...`, `docs: ...`, `chore: ...`), un cambio coherente por commit.
- Remotos del equipo: `origin` (SalinasMiguel/AgroControl) y el fork `NeckHurtttt/AgroControl`.


## 15. Licencia
[MIT](LICENSE).
