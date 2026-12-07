import type { ResultadoRenovacion } from "../infra/http/apiClient";
import { ApiError } from "../infra/http/errores";

// Un 401/400 del servidor = el token de renovación ya no sirve (vencido, revocado o copiado). Cualquier otra
// falla (sin señal, tiempo agotado, 5xx) NO cierra la sesión: el operario sigue trabajando con lo guardado en
// el teléfono y la renovación se reintenta en el próximo 401 o al volver a la app.
export function clasificarRenovacion(error: unknown): ResultadoRenovacion {
  return error instanceof ApiError && (error.status === 401 || error.status === 400) ? "rechazada" : "sinRed";
}
