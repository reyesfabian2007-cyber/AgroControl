import { estadoRed } from "../red/estadoRed";
import { ApiError, errorDeRespuesta } from "./errores";

const TIEMPO_MAXIMO_MS = 10_000;

// Resultado de pedir un JWT nuevo con el token de renovación:
//   renovada = hay token nuevo (se reintenta el pedido) · rechazada = el servidor no lo aceptó (se cierra la sesión)
//   sinRed = no se pudo preguntar (se conserva la sesión; se vuelve a intentar en el próximo 401)
export type ResultadoRenovacion = "renovada" | "rechazada" | "sinRed";

// AuthContext fija estos datos al iniciar o recuperar la sesión; el token nunca se escribe en logs.
let conexion: { url: string; token: string | null; alExpirar: () => void; renovar: () => Promise<ResultadoRenovacion> } = {
  url: "",
  token: null,
  alExpirar: () => {},
  renovar: async () => "rechazada",
};

export function configurarConexion(nueva: Partial<typeof conexion>) {
  conexion = { ...conexion, ...nueva };
}

// Una sola renovación a la vez: si cinco pedidos reciben 401 juntos, se pide UN token nuevo y los cinco lo usan.
// Dos renovaciones con el mismo token de renovación el servidor las tomaría como robo y cerraría la sesión.
let renovando: Promise<ResultadoRenovacion> | null = null;
export function renovarUnaVez(): Promise<ResultadoRenovacion> {
  renovando ??= conexion.renovar().catch((): ResultadoRenovacion => "sinRed").finally(() => {
    renovando = null;
  });
  return renovando;
}

export const limpiarUrl = (url: string): string => url.trim().replace(/\/+$/, "").replace(/\/api$/, "");
export const urlDe = (ruta: string): string => `${conexion.url}${ruta}`;
export const cabeceraAuth = (): Record<string, string> => (conexion.token ? { Authorization: `Bearer ${conexion.token}` } : {});

// anonimo = sin cabecera Authorization (renovar y cerrar sesión: un JWT vencido haría responder 401 a Spring).
type Extra = { anonimo?: boolean; reintento?: boolean };

// Único lugar que usa fetch: URL, token, tiempo máximo, JSON y errores.
export async function pedir<T>(ruta: string, opciones: RequestInit = {}, tiempoMs = TIEMPO_MAXIMO_MS, extra: Extra = {}): Promise<T> {
  const tokenUsado = extra.anonimo ? null : conexion.token;
  const control = new AbortController();
  const reloj = setTimeout(() => control.abort(), tiempoMs);
  try {
    let respuesta: Response;
    let texto: string;
    try {
      respuesta = await fetch(urlDe(ruta), {
        ...opciones,
        signal: control.signal,
        headers: { Accept: "application/json", ...(extra.anonimo ? {} : cabeceraAuth()), ...(opciones.headers as Record<string, string>) },
      });
      texto = await respuesta.text(); // 204 llega vacío: no se intenta leer JSON
    } catch {
      // Tres causas distintas, tres mensajes distintos: no todo fallo es "no hay internet".
      throw new ApiError(
        0,
        control.signal.aborted
          ? "El servidor tardó demasiado en responder."
          : estadoRed() === false
            ? "El teléfono no tiene conexión (Wi-Fi o datos apagados). Los predios se pueden editar en «Sin conexión»."
            : `No se pudo conectar con ${conexion.url}. Revise la dirección, la red y que el backend esté encendido.`,
      );
    }
    let datos: unknown = null;
    if (texto) {
      try {
        datos = JSON.parse(texto);
      } catch {
        if (respuesta.ok) throw new ApiError(respuesta.status, "El servidor no envió JSON válido.");
      }
    }
    if (!respuesta.ok) {
      if (respuesta.status === 401 && tokenUsado && !extra.reintento) {
        // Otro pedido ya renovó el token mientras este viajaba: se reintenta con el nuevo
        if (conexion.token && conexion.token !== tokenUsado) return pedir<T>(ruta, opciones, tiempoMs, { reintento: true });
        // Solo si el token rechazado sigue siendo el actual: una respuesta vieja no cierra la sesión nueva.
        if (tokenUsado === conexion.token) {
          const r = await renovarUnaVez();
          if (r === "renovada") return pedir<T>(ruta, opciones, tiempoMs, { reintento: true });
          if (r === "rechazada") conexion.alExpirar();
        }
      }
      throw errorDeRespuesta(respuesta.status, datos);
    }
    return datos as T;
  } finally {
    clearTimeout(reloj);
  }
}

export const conJson = (method: "POST" | "PUT", datos: unknown): RequestInit => ({
  method,
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify(datos),
});
