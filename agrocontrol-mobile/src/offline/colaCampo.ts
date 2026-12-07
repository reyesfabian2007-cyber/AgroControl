import { Directory, File, Paths } from "expo-file-system";
import type { SQLiteDatabase } from "expo-sqlite";
import { conJson, pedir } from "../infra/http/apiClient";
import { mensajeDe } from "../infra/http/errores";
import type { FotoDto, TipoIncidencia } from "../infra/http/incidenciasApi";
import type { Incidencia, Labor } from "../models/agro";
import { base } from "./db";
import { conReintentos, detieneLaRonda, nuevaClave } from "./politicaSync";
import { extensionDe, guardarParaDespues, type AccionLabor } from "./reglasCampo";

// Cola del campo: lo que el operario hace sin señal (iniciar o terminar una labor, registrar una incidencia,
// sacarle fotos) se guarda en SQLite y se envía solo al volver la red.
// Cada cambio lleva su Idempotency-Key DESDE EL PRIMER INTENTO: si el envío en línea llegó al servidor pero la
// respuesta se perdió, el reintento desde la cola usa la misma clave y el backend no lo duplica.

type FilaAccion = { local_id: number; labor_id: number; accion: AccionLabor; fecha: string | null; titulo: string; clave: string; intentos: number; ultimo_error: string | null };
type FilaIncidencia = { local_id: number; parcela_id: number; tipo: TipoIncidencia; descripcion: string; lugar: string; fecha: string; clave: string; intentos: number; ultimo_error: string | null };
type FilaFoto = { local_id: number; incidencia_id: number | null; incidencia_local: number | null; archivo: string; clave: string; intentos: number; ultimo_error: string | null };

export type TipoCola = "labor" | "incidencia" | "foto";
export type ElementoCola = { tipo: TipoCola; localId: number; titulo: string; intentos: number; ultimoError: string | null };
export type IncidenciaPendiente = { localId: number; descripcion: string; tipo: TipoIncidencia; lugar: string; fecha: string; fotos: number; intentos: number; ultimoError: string | null };
// aviso = se envió, pero algo secundario no (por ejemplo, la foto de una incidencia que sí se creó).
export type Envio<T> = { enviado: true; datos: T; aviso?: string } | { enviado: false };

const conClave = (pedido: RequestInit, clave: string): RequestInit => ({
  ...pedido,
  headers: { ...(pedido.headers as Record<string, string> | undefined), "Idempotency-Key": clave },
});

// ---------- Copia de consultas de solo lectura ----------

// Intenta en línea; si responde, guarda la copia. Sin señal devuelve la última copia (y cuándo se guardó).
export async function conCopia<T>(nombre: string, consulta: () => Promise<T>): Promise<{ datos: T; copiaDel: string | null }> {
  try {
    const datos = await consulta();
    const db = await base();
    await db.runAsync("INSERT OR REPLACE INTO consulta_cache (nombre, json, guardado) VALUES (?, ?, ?)", nombre, JSON.stringify(datos), new Date().toISOString());
    return { datos, copiaDel: null };
  } catch (e) {
    if (!guardarParaDespues(e)) throw e;
    const fila = await (await base()).getFirstAsync<{ json: string; guardado: string }>("SELECT json, guardado FROM consulta_cache WHERE nombre = ?", nombre);
    if (!fila) throw e; // nunca se descargó: no hay copia que mostrar
    return { datos: JSON.parse(fila.json) as T, copiaDel: fila.guardado };
  }
}

// ---------- Labores ----------

const pedidoLabor = (laborId: number, accion: AccionLabor, fecha: string | null, clave: string): [string, RequestInit] =>
  accion === "iniciar"
    ? [`/api/labores/${laborId}/iniciar`, conClave({ method: "POST" }, clave)]
    : [`/api/labores/${laborId}/ejecutar`, conClave(conJson("POST", { fechaEjecucion: fecha }), clave)];

export async function accionLabor(laborId: number, accion: AccionLabor, titulo: string, fecha: string | null): Promise<Envio<Labor>> {
  const db = await base();
  // Si esa labor ya tiene algo en cola, esta acción va detrás: el orden importa (iniciar antes que terminar)
  const enCola = await db.getFirstAsync<{ n: number }>("SELECT COUNT(*) AS n FROM labor_accion WHERE labor_id = ?", laborId);
  const clave = nuevaClave();
  if (!enCola?.n) {
    try {
      const [ruta, pedido] = pedidoLabor(laborId, accion, fecha, clave);
      return { enviado: true, datos: await pedir<Labor>(ruta, pedido) };
    } catch (e) {
      if (!guardarParaDespues(e)) throw e;
    }
  }
  await db.runAsync("INSERT INTO labor_accion (labor_id, accion, fecha, titulo, clave) VALUES (?, ?, ?, ?, ?)", laborId, accion, fecha, titulo, clave);
  return { enviado: false };
}

export async function accionesPendientes(): Promise<Map<number, AccionLabor[]>> {
  const filas = await (await base()).getAllAsync<FilaAccion>("SELECT * FROM labor_accion ORDER BY local_id");
  const mapa = new Map<number, AccionLabor[]>();
  for (const f of filas) mapa.set(f.labor_id, [...(mapa.get(f.labor_id) ?? []), f.accion]);
  return mapa;
}

// ---------- Incidencias y fotos ----------

const CARPETA_FOTOS = "fotos-pendientes";

// La foto de la cámara vive en la caché, que Android puede vaciar: se copia a documentos hasta que se suba.
async function guardarArchivo(uri: string, clave: string): Promise<string> {
  const carpeta = new Directory(Paths.document, CARPETA_FOTOS);
  carpeta.create({ idempotent: true, intermediates: true });
  const destino = new File(carpeta, `${clave}.${extensionDe(uri)}`);
  await new File(uri).copy(destino);
  return destino.uri;
}

function borrarArchivo(uri: string) {
  try {
    const archivo = new File(uri);
    if (archivo.exists) archivo.delete();
  } catch {
    // Un archivo que no se pudo borrar solo ocupa lugar; no debe frenar la sincronización
  }
}

function enviarFoto(incidenciaId: number, uri: string, clave: string): Promise<FotoDto> {
  const cuerpo = new FormData();
  // El fetch de Expo no acepta { uri, name, type }: necesita un File, que lee los bytes y deduce el tipo.
  cuerpo.append("foto", new File(uri) as unknown as Blob);
  return pedir<FotoDto>(`/api/incidencias/${incidenciaId}/fotos`, conClave({ method: "POST", body: cuerpo }, clave), 30_000);
}

export type DatosIncidencia = { parcelaId: number; tipo: TipoIncidencia; descripcion: string };

// Registra la incidencia (y su foto, si hay). Sin señal queda todo en cola; con señal se envía al momento.
export async function registrarIncidencia(datos: DatosIncidencia, lugar: string, fotoUri: string | null): Promise<Envio<Incidencia>> {
  const clave = nuevaClave();
  let creada: Incidencia | null = null;
  try {
    creada = await pedir<Incidencia>("/api/incidencias", conClave(conJson("POST", datos), clave));
  } catch (e) {
    if (!guardarParaDespues(e)) throw e;
  }
  if (creada) {
    if (!fotoUri) return { enviado: true, datos: creada };
    try {
      const foto = await subirFoto(creada.id, fotoUri); // sin señal, la foto queda en cola para esta incidencia
      return { enviado: true, datos: creada, aviso: foto.enviado ? undefined : "La foto quedó en cola: se enviará al volver la señal." };
    } catch (e) {
      // La incidencia YA está en el servidor: no se informa como fallo total, solo la foto
      return { enviado: true, datos: creada, aviso: `La incidencia se registró, pero la foto no: ${mensajeDe(e)}` };
    }
  }
  const db = await base();
  const archivo = fotoUri ? await guardarArchivo(fotoUri, `${clave}-foto`) : null;
  await db.withTransactionAsync(async () => {
    const r = await db.runAsync(
      "INSERT INTO incidencia_alta (parcela_id, tipo, descripcion, lugar, fecha, clave) VALUES (?, ?, ?, ?, ?, ?)",
      datos.parcelaId, datos.tipo, datos.descripcion, lugar, new Date().toISOString(), clave,
    );
    if (archivo) await db.runAsync("INSERT INTO foto_pendiente (incidencia_local, archivo, clave) VALUES (?, ?, ?)", r.lastInsertRowId, archivo, nuevaClave());
  });
  return { enviado: false };
}

// Foto para una incidencia que ya existe en el servidor. Sin señal, queda en cola.
export async function subirFoto(incidenciaId: number, uri: string): Promise<Envio<FotoDto>> {
  const clave = nuevaClave();
  try {
    return { enviado: true, datos: await enviarFoto(incidenciaId, uri, clave) };
  } catch (e) {
    if (!guardarParaDespues(e)) throw e;
  }
  const archivo = await guardarArchivo(uri, clave);
  await (await base()).runAsync("INSERT INTO foto_pendiente (incidencia_id, archivo, clave) VALUES (?, ?, ?)", incidenciaId, archivo, clave);
  return { enviado: false };
}

export async function fotosEnCola(incidenciaId: number): Promise<number> {
  const fila = await (await base()).getFirstAsync<{ n: number }>("SELECT COUNT(*) AS n FROM foto_pendiente WHERE incidencia_id = ?", incidenciaId);
  return fila?.n ?? 0;
}

export async function incidenciasPendientes(): Promise<IncidenciaPendiente[]> {
  const db = await base();
  const filas = await db.getAllAsync<FilaIncidencia & { fotos: number }>(
    `SELECT i.*, (SELECT COUNT(*) FROM foto_pendiente f WHERE f.incidencia_local = i.local_id) AS fotos
     FROM incidencia_alta i ORDER BY i.local_id DESC`,
  );
  return filas.map((f) => ({ localId: f.local_id, descripcion: f.descripcion, tipo: f.tipo, lugar: f.lugar, fecha: f.fecha, fotos: f.fotos, intentos: f.intentos, ultimoError: f.ultimo_error }));
}

// ---------- Vista de la cola, descarte y limpieza ----------

export async function listarColaCampo(): Promise<ElementoCola[]> {
  const db = await base();
  const acciones = await db.getAllAsync<FilaAccion>("SELECT * FROM labor_accion ORDER BY local_id");
  const incidencias = await db.getAllAsync<FilaIncidencia>("SELECT * FROM incidencia_alta ORDER BY local_id");
  const fotos = await db.getAllAsync<FilaFoto>("SELECT * FROM foto_pendiente ORDER BY local_id");
  return [
    ...acciones.map((a) => ({ tipo: "labor" as const, localId: a.local_id, titulo: `${a.accion === "iniciar" ? "Iniciar" : "Marcar como hecha"} · ${a.titulo}`, intentos: a.intentos, ultimoError: a.ultimo_error })),
    ...incidencias.map((i) => ({ tipo: "incidencia" as const, localId: i.local_id, titulo: `Incidencia · ${i.descripcion}`, intentos: i.intentos, ultimoError: i.ultimo_error })),
    ...fotos.map((f) => ({
      tipo: "foto" as const,
      localId: f.local_id,
      titulo: f.incidencia_id !== null ? `Foto de la incidencia ${f.incidencia_id}` : "Foto de una incidencia aún sin enviar",
      intentos: f.intentos,
      ultimoError: f.ultimo_error,
    })),
  ];
}

export async function descartarDeColaCampo(tipo: TipoCola, localId: number): Promise<void> {
  const db = await base();
  if (tipo === "labor") {
    // Descartar "Iniciar" deja sin sentido el "Marcar como hecha" que venía detrás de esa labor
    const fila = await db.getFirstAsync<FilaAccion>("SELECT * FROM labor_accion WHERE local_id = ?", localId);
    if (fila) await db.runAsync("DELETE FROM labor_accion WHERE labor_id = ? AND local_id >= ?", fila.labor_id, localId);
    return;
  }
  const fotos =
    tipo === "foto"
      ? await db.getAllAsync<FilaFoto>("SELECT * FROM foto_pendiente WHERE local_id = ?", localId)
      : await db.getAllAsync<FilaFoto>("SELECT * FROM foto_pendiente WHERE incidencia_local = ?", localId);
  await db.withTransactionAsync(async () => {
    for (const f of fotos) await db.runAsync("DELETE FROM foto_pendiente WHERE local_id = ?", f.local_id);
    if (tipo === "incidencia") await db.runAsync("DELETE FROM incidencia_alta WHERE local_id = ?", localId);
  });
  fotos.forEach((f) => borrarArchivo(f.archivo));
}

export async function contarColaCampo(): Promise<number> {
  const fila = await (await base()).getFirstAsync<{ total: number }>(
    "SELECT (SELECT COUNT(*) FROM labor_accion) + (SELECT COUNT(*) FROM incidencia_alta) + (SELECT COUNT(*) FROM foto_pendiente) AS total",
  );
  return fila?.total ?? 0;
}

export async function borrarColaCampo(): Promise<void> {
  await (await base()).execAsync("DELETE FROM consulta_cache; DELETE FROM labor_accion; DELETE FROM incidencia_alta; DELETE FROM foto_pendiente;");
  try {
    const carpeta = new Directory(Paths.document, CARPETA_FOTOS);
    if (carpeta.exists) carpeta.delete();
  } catch {
    // sin carpeta no hay nada que borrar
  }
}

// ---------- Envío de la cola ----------

async function anotarFallo(db: SQLiteDatabase, tabla: "labor_accion" | "incidencia_alta" | "foto_pendiente", localId: number, error: unknown) {
  await db.runAsync(`UPDATE ${tabla} SET intentos = intentos + 1, ultimo_error = ? WHERE local_id = ?`, mensajeDe(error), localId);
}

// Orden: incidencias (así sus fotos reciben el id del servidor), fotos y por último las labores, en el orden en que
// se pulsaron. Un 409/400 no se fuerza: queda en cola con el motivo, hasta que una persona lo descarte.
export async function ejecutarColaCampo(): Promise<{ correctos: number; fallidos: string[]; cortada: boolean }> {
  const db = await base();
  const r = { correctos: 0, fallidos: [] as string[], cortada: false };
  const fallo = async (tabla: Parameters<typeof anotarFallo>[1], localId: number, nombre: string, e: unknown) => {
    await anotarFallo(db, tabla, localId, e);
    r.fallidos.push(`${nombre}: ${mensajeDe(e)}`);
    r.cortada = detieneLaRonda(e);
    return r.cortada;
  };

  for (const i of await db.getAllAsync<FilaIncidencia>("SELECT * FROM incidencia_alta ORDER BY local_id")) {
    try {
      const datos: DatosIncidencia = { parcelaId: i.parcela_id, tipo: i.tipo, descripcion: i.descripcion };
      const creada = await conReintentos(() => pedir<Incidencia>("/api/incidencias", conClave(conJson("POST", datos), i.clave)));
      await db.withTransactionAsync(async () => {
        await db.runAsync("UPDATE foto_pendiente SET incidencia_id = ?, incidencia_local = NULL WHERE incidencia_local = ?", creada.id, i.local_id);
        await db.runAsync("DELETE FROM incidencia_alta WHERE local_id = ?", i.local_id);
      });
      r.correctos++;
    } catch (e) {
      if (await fallo("incidencia_alta", i.local_id, `Incidencia «${i.descripcion}»`, e)) return r;
    }
  }

  for (const f of await db.getAllAsync<FilaFoto>("SELECT * FROM foto_pendiente WHERE incidencia_id IS NOT NULL ORDER BY local_id")) {
    try {
      if (!new File(f.archivo).exists) throw new Error("El archivo de la foto ya no está en el teléfono. Descártela.");
      await conReintentos(() => enviarFoto(f.incidencia_id as number, f.archivo, f.clave));
      await db.runAsync("DELETE FROM foto_pendiente WHERE local_id = ?", f.local_id);
      borrarArchivo(f.archivo);
      r.correctos++;
    } catch (e) {
      if (await fallo("foto_pendiente", f.local_id, `Foto de la incidencia ${f.incidencia_id}`, e)) return r;
    }
  }

  // Si una acción de una labor falla, las siguientes de esa labor esperan: "Marcar como hecha" no va antes que "Iniciar"
  const conFallo = new Set<number>();
  for (const a of await db.getAllAsync<FilaAccion>("SELECT * FROM labor_accion ORDER BY local_id")) {
    if (conFallo.has(a.labor_id)) continue;
    try {
      const [ruta, pedido] = pedidoLabor(a.labor_id, a.accion, a.fecha, a.clave);
      await conReintentos(() => pedir<Labor>(ruta, pedido));
      await db.runAsync("DELETE FROM labor_accion WHERE local_id = ?", a.local_id);
      r.correctos++;
    } catch (e) {
      conFallo.add(a.labor_id);
      if (await fallo("labor_accion", a.local_id, a.titulo, e)) return r;
    }
  }
  return r;
}
