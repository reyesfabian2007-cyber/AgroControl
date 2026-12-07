# Scripts de base de datos

Scripts SQL de PostgreSQL usados en clase para crear y probar la base `agrocontrol`.
El backend **no** ejecuta estos archivos: Flyway usa su propia copia en
`backend/src/main/resources/db/migration/`.

## Orden de ejecución manual (DataGrip / psql)

| Orden | Archivo | Conectado como | Qué hace |
|-------|---------|----------------|----------|
| 1 | `00_admin_crear_usuario_y_base.sql` | `postgres` / base `postgres` | Crea el usuario `agrocontrol_admin` y la base `agrocontrol`. Cambiar la contraseña antes de ejecutar y no subirla. |
| 2 | `V1__creacion_completa_agrocontrol.sql` | `agrocontrol_admin` / `agrocontrol` | Crea el schema `agrocontrol` con 18 tablas y la vista de bitácora por parcela. |
| 3 | `V2__datos_semilla.sql` | `agrocontrol_admin` / `agrocontrol` | Datos semilla mínimos: roles, usuarios de ejemplo, predios, parcelas, cultivos, campañas, labores e insumos. |
| 4 | `03_verificacion_y_pruebas.sql` | `agrocontrol_admin` / `agrocontrol` | Consultas de verificación y pruebas negativas de restricciones. Ejecutar bloque por bloque. |

## Referencia

- `esquema_actual.sql`: el esquema **completo y actual** que usa la aplicación (43 tablas), sacado con `pg_dump` después de aplicar Flyway V1 a V29. Es el archivo para mirar "cómo es la base de datos hoy". Se regenera con:

  ```bash
  docker compose exec db pg_dump -U postgres -d agrocontrol --schema-only --no-owner --no-privileges -n agrocontrol
  ```

## Cuál es la fuente de verdad

El esquema que usa la aplicación es el de **Flyway** (`backend/src/main/resources/db/migration/`, V1 a V29); `esquema_actual.sql` es su foto completa. `V1__creacion_completa_agrocontrol.sql` es el script de la clase y crea el modelo de clase: además de las 15 tablas iniciales tiene `historial_estado_labor`, `unidad_medida`, `usuario_rol` y la vista `vw_bitacora_parcela`, que el backend no usa. Sirve para practicar consultas, no para levantar la app.

| Migración Flyway | Qué hace |
|---|---|
| V1 | Esquema `agrocontrol` con las 15 tablas |
| V2 | Datos semilla (roles, usuarios, predios, parcelas, campañas, labores, insumos, cosecha) |
| V3 | Contraseñas BCrypt reales para los usuarios semilla (`agro123`) y el supervisor |
| V4 | `CHECK` de estado en `campana`, `labor` y `parcela` |
| V5 | Índices de `auditoria` (por entidad y por fecha) |
| V6 | Estado `EN_CURSO` en labores; estado, resolución y fecha de resolución en incidencias |
| V7 | Categoría y stock mínimo de insumos; carga de ejemplo de diésel, gasolina, aceite, grasa y repuestos (con sus movimientos) |
| V8 | Versión de token y contraseña pendiente en `usuario` |
| V9 | Estados nuevos y anulaciones en cosechas, consumos, movimientos e incidencias; enlaza salidas con consumos e inserta el "Saldo inicial" |
| V10 | Unidades de cosecha normalizadas y parcelas alineadas con sus campañas |
| V11 | Qué se sembró de verdad en cada campaña |
| V12 | Tipo de incidencia y calidad de cosecha |
| V13 | Responsable y fotos de incidencias, humedad, compras y equivalencias de insumos |
| V14 | Clave de idempotencia de consumos |
| V15 | Costos y gastos de campaña |
| V16 | Costos de ejemplo (demo) |
| V17 | Varias empresas con Row Level Security |
| V18 | Maquinaria, personal, contratistas y presupuesto |
| V19 | Almacenes, lotes, recetas y órdenes de trabajo |
| V20 | Tipo de cambio, cuentas por pagar y ventas de grano |
| V21 | Contorno de parcelas y GPS de fotos; V21.1 pone ubicaciones de ejemplo (demo) |
| V22 | Envíos idempotentes y avisos al celular |
| V23 | Doble factor y datos del plan de cada empresa |
| V24 | Una fila no puede apuntar a datos de otra empresa |
| V25 | Uso de pantallas y comentarios |
| V26 | Cuánto queda de cada lote |
| V27 | Trazabilidad Origen con QR |
| V28 | Columna `version` de predio y parcela (409 si se edita una versión vieja) |
| V29 | Tabla `token_renovacion` de la app móvil: solo el hash SHA-256, rotación y revocación por familia (RLS por empresa) |

V2, V3, V7, V16 y V21.1 están en `db/demo/`. El perfil `produccion` los reemplaza por `db/produccion/` (solo los 5 roles y la estructura de V7).
