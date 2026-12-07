import * as SQLite from "expo-sqlite";
import type { PredioDatos } from "../domain/validaciones";
import { aPredio, type PredioDto } from "../infra/http/adaptadores";
import { conJson, pedir } from "../infra/http/apiClient";
import { ApiError, mensajeDe } from "../infra/http/errores";
import { prediosApi } from "../infra/http/prediosApi";
import type { Predio } from "../models/agro";
import { borrarColaCampo, contarColaCampo, ejecutarColaCampo } from "./colaCampo";
import { base } from "./db";
import { bajaEnConflicto, bajaYaAplicada, conReintentos, detieneLaRonda, nuevaClave } from "./politicaSync";

// Tablas, cada una con un significado distinto:
//   predio_cache     = última copia CONFIRMADA por el servidor (solo lectura)
//   predio_pendiente = EDICIONES hechas sin conexión, todavía NO confirmadas
//   predio_alta      = ALTAS hechas sin conexión (aún no tienen id del servidor)
//   predio_baja      = BAJAS pedidas sin conexión
//   sync_estado      = por cada cambio en cola: su Idempotency-Key, intentos fallidos y último error
// Nada de esto es la fuente de verdad: lo es PostgreSQL. El teléfono guarda una copia y una cola de intenciones.
type Fila = { id: number; nombre: string; ubicacion: string; area_ha: number; activo: number; version: number };
type FilaAlta = { local_id: number; clave: string; nombre: string; ubicacion: string; area_ha: number; activo: number };
type FilaBaja = { id: number; nombre: string; version: number };
type FilaEstado = { operacion: Operacion; ref: string; clave: string; intentos: number; ultimo_error: string | null };

export type Operacion = "editar" | "alta" | "baja";
export type PredioLocal = Predio & {
  version: number;
  pendiente: boolean;
  operacion: Operacion | null; // null = igual a lo confirmado por el servidor
  intentos: number; // rondas de sincronización que fallaron para este cambio
  ultimoError: string | null;
};

// Los valores siempre van con ? (parámetros), nunca pegados al texto del SQL.
const INSERTAR = (tabla: string) =>
  `INSERT OR REPLACE INTO ${tabla} (id, nombre, ubicacion, area_ha, activo, version) VALUES (?, ?, ?, ?, ?, ?)`;
const valores = (id: number, d: PredioDatos, version: number) => [id, d.nombre, d.ubicacion, d.areaHa, d.activo ? 1 : 0, version];
const datosDe = (f: { nombre: string; ubicacion: string; area_ha: number; activo: number }): PredioDatos => ({
  nombre: f.nombre,
  ubicacion: f.ubicacion,
  areaHa: f.area_ha,
  activo: f.activo === 1,
});

const sinCola = { operacion: null, intentos: 0, ultimoError: null, pendiente: false } as const;
const aLocal = (f: Fila): PredioLocal => ({ id: f.id, ...datosDe(f), version: f.version, ...sinCola });
const conEstado = (p: PredioLocal, operacion: Operacion, estado?: FilaEstado): PredioLocal => ({
  ...p,
  pendiente: true,
  operacion,
  intentos: estado?.intentos ?? 0,
  ultimoError: estado?.ultimo_error ?? null,
});

async function fijarClave(db: SQLite.SQLiteDatabase, operacion: Operacion, ref: number | string, clave = nuevaClave()) {
  await db.runAsync(
    "INSERT OR REPLACE INTO sync_estado (operacion, ref, clave, intentos, ultimo_error) VALUES (?, ?, ?, 0, NULL)",
    operacion,
    String(ref),
    clave,
  );
}

export async function listarCache(): Promise<PredioLocal[]> {
  const db = await base();
  const copia = await db.getAllAsync<Fila>("SELECT * FROM predio_cache ORDER BY id");
  const ediciones = await db.getAllAsync<Fila>("SELECT * FROM predio_pendiente ORDER BY id");
  const altas = await db.getAllAsync<FilaAlta>("SELECT * FROM predio_alta ORDER BY local_id");
  const bajas = await db.getAllAsync<FilaBaja>("SELECT * FROM predio_baja ORDER BY id");
  const estados = await db.getAllAsync<FilaEstado>("SELECT * FROM sync_estado");
  const estadoDe = (operacion: Operacion, ref: number) => estados.find((e) => e.operacion === operacion && e.ref === String(ref));

  const editados = new Map(ediciones.map((p) => [p.id, p]));
  const borrados = new Set(bajas.map((b) => b.id));
  const lista = copia.map((c) => {
    if (borrados.has(c.id)) return conEstado(aLocal(c), "baja", estadoDe("baja", c.id));
    const editado = editados.get(c.id);
    return editado ? conEstado(aLocal(editado), "editar", estadoDe("editar", c.id)) : aLocal(c);
  });
  // Un pendiente cuyo predio ya no está en la copia se sigue mostrando, para poder descartarlo
  const ids = new Set(copia.map((c) => c.id));
  const huerfanos = ediciones.filter((p) => !ids.has(p.id)).map((p) => conEstado(aLocal(p), "editar", estadoDe("editar", p.id)));
  // Las altas aún no tienen id del servidor: se muestran con id negativo, que nunca choca con uno real
  const nuevas = altas.map((a) =>
    conEstado({ id: -a.local_id, ...datosDe(a), version: 0, ...sinCola }, "alta", estadoDe("alta", a.local_id)),
  );
  return [...lista, ...huerfanos, ...nuevas];
}

// Primero se baja todo y recién después se reemplaza la copia: si la red falla, la copia anterior queda intacta.
export async function descargarPredios(): Promise<number> {
  const remotos = await prediosApi.listar();
  const db = await base();
  await db.withTransactionAsync(async () => {
    await db.runAsync("DELETE FROM predio_cache");
    for (const p of remotos) await db.runAsync(INSERTAR("predio_cache"), valores(p.id, p, p.version ?? 0));
  });
  return remotos.length;
}

// EDICIÓN sin conexión. Si ya había un cambio pendiente, conserva la versión sobre la que se empezó a editar.
// Cada edición nueva recibe una Idempotency-Key nueva: es otro contenido, no un reintento del anterior.
export async function dejarPendiente(id: number, datos: PredioDatos, version: number): Promise<void> {
  const db = await base();
  const previo = await db.getFirstAsync<{ version: number }>("SELECT version FROM predio_pendiente WHERE id = ?", id);
  await db.withTransactionAsync(async () => {
    await db.runAsync(INSERTAR("predio_pendiente"), valores(id, datos, previo?.version ?? version));
    await fijarClave(db, "editar", id);
  });
}

// ALTA sin conexión. La clave se genera AHORA y se guarda: si el POST llega pero la respuesta se pierde,
// el reintento lleva la misma clave y el backend (IdempotenciaFilter) devuelve el registro ya creado, sin duplicarlo.
export async function crearPendiente(datos: PredioDatos): Promise<void> {
  const db = await base();
  const clave = nuevaClave();
  await db.withTransactionAsync(async () => {
    const r = await db.runAsync(
      "INSERT INTO predio_alta (clave, nombre, ubicacion, area_ha, activo) VALUES (?, ?, ?, ?, ?)",
      clave,
      datos.nombre,
      datos.ubicacion,
      datos.areaHa,
      datos.activo ? 1 : 0,
    );
    await fijarClave(db, "alta", r.lastInsertRowId, clave);
  });
}

// BAJA sin conexión. Guarda la versión que vio el usuario: si alguien lo cambia antes de sincronizar, no se borra.
export async function marcarBaja(id: number, nombre: string, version: number): Promise<void> {
  const db = await base();
  await db.withTransactionAsync(async () => {
    await db.runAsync("INSERT OR REPLACE INTO predio_baja (id, nombre, version) VALUES (?, ?, ?)", id, nombre, version);
    // Borrar un predio que además tenía una edición pendiente: la edición ya no tiene sentido
    await db.runAsync("DELETE FROM predio_pendiente WHERE id = ?", id);
    await db.runAsync("DELETE FROM sync_estado WHERE operacion = 'editar' AND ref = ?", String(id));
    await fijarClave(db, "baja", id);
  });
}

export async function descartarPendiente(id: number): Promise<void> {
  const db = await base();
  await db.withTransactionAsync(async () => {
    if (id < 0) {
      await db.runAsync("DELETE FROM predio_alta WHERE local_id = ?", -id);
      await db.runAsync("DELETE FROM sync_estado WHERE operacion = 'alta' AND ref = ?", String(-id));
      return;
    }
    await db.runAsync("DELETE FROM predio_pendiente WHERE id = ?", id);
    await db.runAsync("DELETE FROM predio_baja WHERE id = ?", id);
    await db.runAsync("DELETE FROM sync_estado WHERE operacion IN ('editar', 'baja') AND ref = ?", String(id));
  });
}

// cortada = la ronda se detuvo (sin red o sin sesión): lo que faltaba queda para la próxima.
export type ResultadoSync = { correctos: number; fallidos: string[]; cortada?: boolean };

const conClave = (metodo: "POST" | "PUT", cuerpo: unknown, clave: string): RequestInit => {
  const base = conJson(metodo, cuerpo);
  return { ...base, headers: { ...(base.headers as Record<string, string>), "Idempotency-Key": clave } };
};

async function claveDe(db: SQLite.SQLiteDatabase, operacion: Operacion, ref: number): Promise<string> {
  const fila = await db.getFirstAsync<{ clave: string }>("SELECT clave FROM sync_estado WHERE operacion = ? AND ref = ?", operacion, String(ref));
  if (fila) return fila.clave;
  // Cambio guardado por una versión anterior de la app (sin clave): se le asigna una y se guarda antes de enviar
  const clave = nuevaClave();
  await fijarClave(db, operacion, ref, clave);
  return clave;
}

async function anotarFallo(db: SQLite.SQLiteDatabase, operacion: Operacion, ref: number, error: unknown) {
  await db.runAsync(
    "UPDATE sync_estado SET intentos = intentos + 1, ultimo_error = ? WHERE operacion = ? AND ref = ?",
    mensajeDe(error),
    operacion,
    String(ref),
  );
}

let enCurso: Promise<ResultadoSync> | null = null;

// Una sola sincronización a la vez: si la dispara la reconexión automática y el usuario pulsa el botón,
// ambos reciben el mismo resultado en vez de mandar dos veces los mismos cambios.
export function sincronizar(): Promise<ResultadoSync> {
  enCurso ??= ejecutarTodo().finally(() => {
    enCurso = null;
  });
  return enCurso;
}

// Primero los predios y después lo del campo (labores, incidencias, fotos). Si la red se cae a mitad, no se sigue.
async function ejecutarTodo(): Promise<ResultadoSync> {
  const predios = await ejecutarCola();
  if (predios.cortada) return predios;
  const campo = await ejecutarColaCampo();
  return { correctos: predios.correctos + campo.correctos, fallidos: [...predios.fallidos, ...campo.fallidos], cortada: campo.cortada };
}

// Orden: ediciones, altas, bajas. Cada envío se reintenta hasta 3 veces con espera creciente si el fallo es
// transitorio (sin red, 5xx, 429). Un 409 NO se fuerza: queda pendiente hasta que una persona decida.
async function ejecutarCola(): Promise<ResultadoSync> {
  const db = await base();
  const resultado: ResultadoSync = { correctos: 0, fallidos: [] };
  type Tarea = { operacion: Operacion; ref: number; nombre: string; enviar: (clave: string) => Promise<void> };
  const tareas: Tarea[] = [];

  for (const fila of await db.getAllAsync<Fila>("SELECT * FROM predio_pendiente ORDER BY id")) {
    tareas.push({
      operacion: "editar",
      ref: fila.id,
      nombre: fila.nombre,
      enviar: async (clave) => {
        const dto = await pedir<PredioDto>(`/api/predios/${fila.id}`, conClave("PUT", { ...datosDe(fila), version: fila.version }, clave));
        const guardado = aPredio(dto);
        await db.withTransactionAsync(async () => {
          await db.runAsync("DELETE FROM predio_pendiente WHERE id = ?", fila.id);
          await db.runAsync("DELETE FROM sync_estado WHERE operacion = 'editar' AND ref = ?", String(fila.id));
          await db.runAsync(INSERTAR("predio_cache"), valores(guardado.id, guardado, guardado.version ?? 0));
        });
      },
    });
  }

  for (const alta of await db.getAllAsync<FilaAlta>("SELECT * FROM predio_alta ORDER BY local_id")) {
    tareas.push({
      operacion: "alta",
      ref: alta.local_id,
      nombre: alta.nombre,
      enviar: async (clave) => {
        const creado = aPredio(await pedir<PredioDto>("/api/predios", conClave("POST", datosDe(alta), clave)));
        await db.withTransactionAsync(async () => {
          await db.runAsync("DELETE FROM predio_alta WHERE local_id = ?", alta.local_id);
          await db.runAsync("DELETE FROM sync_estado WHERE operacion = 'alta' AND ref = ?", String(alta.local_id));
          await db.runAsync(INSERTAR("predio_cache"), valores(creado.id, creado, creado.version ?? 0));
        });
      },
    });
  }

  for (const baja of await db.getAllAsync<FilaBaja>("SELECT * FROM predio_baja ORDER BY id")) {
    tareas.push({
      operacion: "baja",
      ref: baja.id,
      nombre: baja.nombre,
      enviar: async () => {
        try {
          const actual = await prediosApi.obtener(baja.id);
          if (bajaEnConflicto(baja.version, actual.version)) {
            throw new ApiError(409, "Otro usuario modificó este predio después de que usted lo marcó para eliminar. Descargue la copia y decida de nuevo.");
          }
          await pedir<null>(`/api/predios/${baja.id}`, { method: "DELETE" });
        } catch (e) {
          if (!bajaYaAplicada(e)) throw e; // 404 = ya no existe: la baja está cumplida
        }
        await db.withTransactionAsync(async () => {
          await db.runAsync("DELETE FROM predio_baja WHERE id = ?", baja.id);
          await db.runAsync("DELETE FROM sync_estado WHERE operacion = 'baja' AND ref = ?", String(baja.id));
          await db.runAsync("DELETE FROM predio_cache WHERE id = ?", baja.id);
        });
      },
    });
  }

  for (const tarea of tareas) {
    try {
      const clave = await claveDe(db, tarea.operacion, tarea.ref);
      await conReintentos(() => tarea.enviar(clave));
      resultado.correctos++;
    } catch (e) {
      await anotarFallo(db, tarea.operacion, tarea.ref, e);
      resultado.fallidos.push(`${tarea.nombre}: ${mensajeDe(e)}`);
      if (detieneLaRonda(e)) {
        resultado.cortada = true;
        break; // sin red o sin sesión no tiene sentido seguir con los demás
      }
    }
  }
  return resultado;
}

export async function contarPendientes(): Promise<number> {
  const fila = await (await base()).getFirstAsync<{ total: number }>(
    `SELECT (SELECT COUNT(*) FROM predio_pendiente) + (SELECT COUNT(*) FROM predio_alta) + (SELECT COUNT(*) FROM predio_baja) AS total`,
  );
  return (fila?.total ?? 0) + (await contarColaCampo());
}

export async function borrarDatosLocales(): Promise<void> {
  await (await base()).execAsync(
    "DELETE FROM predio_cache; DELETE FROM predio_pendiente; DELETE FROM predio_alta; DELETE FROM predio_baja; DELETE FROM sync_estado;",
  );
  await borrarColaCampo();
}
