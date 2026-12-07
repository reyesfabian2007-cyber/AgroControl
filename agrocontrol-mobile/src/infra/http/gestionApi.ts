import type { Labor } from "../../models/agro";
import type { Contratista, FilaComparativo, Insumo, Mapa, Maquina, PorPagar, Pronostico, Trabajador } from "../../models/gestion";
import { pedir } from "./apiClient";
import { ApiError } from "./errores";

export const gestionApi = {
  mapa: () => pedir<Mapa>("/api/mapa"),
  insumos: () => pedir<Insumo[]>("/api/insumos"),
  maquinas: () => pedir<Maquina[]>("/api/maquinas"),
  trabajadores: () => pedir<Trabajador[]>("/api/personal/trabajadores"),
  contratistas: () => pedir<Contratista[]>("/api/personal/contratistas"),
  porPagar: () => pedir<PorPagar>("/api/finanzas/por-pagar"),
  comparativo: () => pedir<FilaComparativo[]>("/api/finanzas/comparativo"),
  labores: () => pedir<(Labor & { parcelaId: number })[]>("/api/labores"),
};

// Servicio externo: no pasa por `pedir` para que el token de AgroControl nunca salga a otro servidor.
export async function pronostico(latitud: number, longitud: number): Promise<Pronostico> {
  const horas = "temperature_2m,relative_humidity_2m,precipitation_probability,precipitation,wind_speed_10m,wind_gusts_10m";
  const control = new AbortController();
  const reloj = setTimeout(() => control.abort(), 12_000);
  try {
    const r = await fetch(
      `https://api.open-meteo.com/v1/forecast?latitude=${latitud.toFixed(2)}&longitude=${longitud.toFixed(2)}&hourly=${horas}&daily=precipitation_sum,temperature_2m_max,temperature_2m_min&timezone=America%2FLa_Paz&forecast_days=7`,
      { signal: control.signal },
    );
    if (!r.ok) throw new ApiError(r.status, "El servicio del clima no respondió bien.");
    return (await r.json()) as Pronostico;
  } catch (e) {
    throw e instanceof ApiError ? e : new ApiError(0, "No se pudo leer el clima. Revise la conexión a internet.");
  } finally {
    clearTimeout(reloj);
  }
}
