import { ApiError } from "../infra/http/errores";
import type { EstadoLabor } from "../models/agro";

// Reglas PURAS de la cola del campo (labores, incidencias, fotos): sin SQLite ni red, se prueban con Vitest.

export type AccionLabor = "iniciar" | "ejecutar";

// Solo se deja en cola lo que falló por NO haber respuesta (sin señal o tiempo agotado).
// Un 400/403/409 es una respuesta del servidor: guardarlo para después no lo arreglaría.
export function guardarParaDespues(error: unknown): boolean {
  return error instanceof ApiError && error.status === 0;
}

// Cómo se ve una labor mientras sus acciones esperan señal: el operario ve lo que hizo, marcado como pendiente.
export function estadoConAcciones(estado: EstadoLabor, acciones: readonly AccionLabor[]): EstadoLabor {
  return acciones.reduce<EstadoLabor>((actual, accion) => {
    if (accion === "iniciar" && (actual === "PLANIFICADA" || actual === "ASIGNADA")) return "EN_CURSO";
    if (accion === "ejecutar" && actual === "EN_CURSO") return "EJECUTADA";
    return actual;
  }, estado);
}

// Qué botón corresponde según el estado ya con lo pendiente aplicado (null = ninguno).
export function siguienteAccion(estado: EstadoLabor): AccionLabor | null {
  if (estado === "PLANIFICADA" || estado === "ASIGNADA") return "iniciar";
  if (estado === "EN_CURSO") return "ejecutar";
  return null;
}

// Extensión del archivo elegido (jpg, png, heic...), para que el tipo de la foto se deduzca bien al subirla.
export function extensionDe(uri: string): string {
  const ext = /\.([a-z0-9]{2,5})(?:[?#].*)?$/i.exec(uri)?.[1];
  return ext ? ext.toLowerCase() : "jpg";
}

// Texto de "copia guardada" para avisar que los datos no son de este momento.
export function textoCopia(guardadoIso: string, ahora: Date = new Date()): string {
  const guardado = new Date(guardadoIso);
  const minutos = Math.max(0, Math.round((ahora.getTime() - guardado.getTime()) / 60_000));
  const hace = minutos < 1 ? "hace un momento" : minutos < 60 ? `hace ${minutos} min` : minutos < 1440 ? `hace ${Math.round(minutos / 60)} h` : `el ${guardadoIso.slice(0, 10)}`;
  return `Sin conexión: se muestra la copia guardada ${hace}.`;
}
