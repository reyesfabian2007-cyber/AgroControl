import * as SQLite from "expo-sqlite";

// Una sola base SQLite para toda la app. Cada tabla tiene un significado distinto:
//   predio_cache / predio_pendiente / predio_alta / predio_baja = copia y cola de predios (cache.ts)
//   consulta_cache   = última respuesta de una consulta de solo lectura (labores, parcelas...), en JSON
//   labor_accion     = "Iniciar" o "Marcar como hecha" pulsados sin señal (colaCampo.ts)
//   incidencia_alta  = incidencias registradas sin señal; aún no tienen id del servidor
//   foto_pendiente   = fotos esperando subir; el archivo se copió a la carpeta de documentos de la app
//   sync_estado      = Idempotency-Key, intentos y último error de cada cambio en cola
let abierta: Promise<SQLite.SQLiteDatabase> | null = null;

async function abrir(): Promise<SQLite.SQLiteDatabase> {
  const db = await SQLite.openDatabaseAsync("agrocontrol.db");
  const columnas = `(id INTEGER PRIMARY KEY, nombre TEXT NOT NULL, ubicacion TEXT NOT NULL,
    area_ha REAL NOT NULL, activo INTEGER NOT NULL, version INTEGER NOT NULL)`;
  // CREATE IF NOT EXISTS: una instalación anterior conserva sus tablas y datos; solo se agregan las nuevas.
  await db.execAsync(`
    CREATE TABLE IF NOT EXISTS predio_cache ${columnas};
    CREATE TABLE IF NOT EXISTS predio_pendiente ${columnas};
    CREATE TABLE IF NOT EXISTS predio_alta (local_id INTEGER PRIMARY KEY AUTOINCREMENT, clave TEXT NOT NULL UNIQUE,
      nombre TEXT NOT NULL, ubicacion TEXT NOT NULL, area_ha REAL NOT NULL, activo INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS predio_baja (id INTEGER PRIMARY KEY, nombre TEXT NOT NULL, version INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS sync_estado (operacion TEXT NOT NULL, ref TEXT NOT NULL, clave TEXT NOT NULL,
      intentos INTEGER NOT NULL DEFAULT 0, ultimo_error TEXT, PRIMARY KEY (operacion, ref));
    CREATE TABLE IF NOT EXISTS consulta_cache (nombre TEXT PRIMARY KEY, json TEXT NOT NULL, guardado TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS labor_accion (local_id INTEGER PRIMARY KEY AUTOINCREMENT, labor_id INTEGER NOT NULL,
      accion TEXT NOT NULL, fecha TEXT, titulo TEXT NOT NULL, clave TEXT NOT NULL UNIQUE,
      intentos INTEGER NOT NULL DEFAULT 0, ultimo_error TEXT);
    CREATE TABLE IF NOT EXISTS incidencia_alta (local_id INTEGER PRIMARY KEY AUTOINCREMENT, parcela_id INTEGER NOT NULL,
      tipo TEXT NOT NULL, descripcion TEXT NOT NULL, lugar TEXT NOT NULL, fecha TEXT NOT NULL, clave TEXT NOT NULL UNIQUE,
      intentos INTEGER NOT NULL DEFAULT 0, ultimo_error TEXT);
    CREATE TABLE IF NOT EXISTS foto_pendiente (local_id INTEGER PRIMARY KEY AUTOINCREMENT, incidencia_id INTEGER,
      incidencia_local INTEGER, archivo TEXT NOT NULL, clave TEXT NOT NULL UNIQUE,
      intentos INTEGER NOT NULL DEFAULT 0, ultimo_error TEXT);
  `);
  return db;
}

export function base(): Promise<SQLite.SQLiteDatabase> {
  abierta ??= abrir().catch((e) => {
    abierta = null; // si falló al abrir, el próximo intento vuelve a probar
    throw e;
  });
  return abierta;
}
