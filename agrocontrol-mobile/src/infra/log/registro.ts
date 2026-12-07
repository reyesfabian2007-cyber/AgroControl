// Registro de errores de la app (Preguntas 16 y 20).
// - Ningún error se "traga" en silencio: los catch que deciden seguir adelante pasan por aquí.
// - Todo texto se REDACTA antes de guardarse o mostrarse: un JWT o un "Bearer ..." nunca llega a un log,
//   a la pantalla de diagnóstico ni a una captura compartida.
// - Se guarda solo en memoria (últimos 20) y nunca se envía a ningún servidor.
// - console.* está prohibido en src/ por ESLint (regla no-console); este es el único punto autorizado y solo en desarrollo.

export type EntradaRegistro = Readonly<{ momento: number; contexto: string; mensaje: string }>;

const MAXIMO = 20;
let entradas: EntradaRegistro[] = [];

// JWT = tres bloques base64url separados por puntos; el primero siempre empieza con "eyJ" ({"alg"...).
const JWT = /eyJ[\w-]+\.[\w-]+\.[\w-]*/g;
const BEARER = /(Bearer\s+)[^\s"',;]+/gi;
// \w*token\w* cubre también tokenRenovacion: no es un JWT (es opaco), así que la regla JWT no lo atraparía.
const CLAVE_VALOR = /("?(?:\w*token\w*|password|contrasena|contraseña|authorization)"?\s*[:=]\s*"?)[^\s"',;}]+/gi;

export function redactar(texto: string): string {
  return texto.replace(JWT, "[TOKEN OCULTO]").replace(BEARER, "$1[TOKEN OCULTO]").replace(CLAVE_VALOR, "$1[OCULTO]");
}

function textoDe(error: unknown): string {
  if (error instanceof Error) return `${error.name}: ${error.message}`;
  if (typeof error === "string") return error;
  try {
    return JSON.stringify(error) ?? String(error);
  } catch {
    return String(error); // objeto circular: JSON falla, pero String nunca
  }
}

export function registrarError(contexto: string, error: unknown, ahora: number = Date.now()): EntradaRegistro {
  const entrada: EntradaRegistro = { momento: ahora, contexto, mensaje: redactar(textoDe(error)) };
  entradas = [entrada, ...entradas].slice(0, MAXIMO);
  if (typeof __DEV__ !== "undefined" && __DEV__) {
    // eslint-disable-next-line no-console -- único log permitido, ya redactado y solo en desarrollo
    console.warn(`[AgroControl] ${contexto}: ${entrada.mensaje}`);
  }
  return entrada;
}

export const ultimosErrores = (): readonly EntradaRegistro[] => entradas;

export function limpiarRegistro(): void {
  entradas = [];
}
