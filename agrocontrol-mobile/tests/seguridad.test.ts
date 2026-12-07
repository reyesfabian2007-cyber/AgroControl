import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { configurarConexion, pedir } from "../src/infra/http/apiClient";
import { limpiarRegistro, redactar, registrarError, ultimosErrores } from "../src/infra/log/registro";
import { fijarEstadoRed } from "../src/infra/red/estadoRed";
import { estaVencido, msHastaVencer, vencimientoMs } from "../src/security/jwt";

// JWT de PRUEBA armado aquí mismo (firma falsa): nunca se versionan tokens reales.
const base64url = (o: object) => btoa(JSON.stringify(o)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const tokenQueVence = (expSegundos: number) => `${base64url({ alg: "HS256" })}.${base64url({ sub: "1", exp: expSegundos })}.firma-de-prueba`;

describe("Pregunta 20 · los tokens no llegan a los registros", () => {
  beforeEach(limpiarRegistro);

  it("oculta un JWT, un Bearer y campos sensibles", () => {
    const jwt = tokenQueVence(2_000_000_000);
    const texto = redactar(`fallo ${jwt} Authorization: Bearer abc.def.ghi {"password":"secreta","token":"xyz"}`);
    expect(texto).not.toContain(jwt);
    expect(texto).not.toContain("abc.def.ghi");
    expect(texto).not.toContain("secreta");
    expect(texto).not.toContain("xyz");
    expect(texto).toContain("[TOKEN OCULTO]");
  });

  it("oculta el token de renovación aunque no tenga forma de JWT", () => {
    const opaco = "q9Zr2xV_8kLmN3pQ-7sTuW1yA4bC6dE0fGhIjKlMnOp";
    const texto = redactar(`{"token":"x","tokenRenovacion":"${opaco}","rol":"OPERARIO"}`);
    expect(texto).not.toContain(opaco);
    expect(texto).toContain("OPERARIO"); // lo demás se conserva
  });

  it("registrarError guarda el mensaje ya redactado y como máximo 20 entradas", () => {
    const jwt = tokenQueVence(2_000_000_000);
    for (let i = 0; i < 25; i++) registrarError("prueba", new Error(`respuesta con ${jwt}`));
    expect(ultimosErrores()).toHaveLength(20);
    expect(ultimosErrores().every((e) => !e.mensaje.includes(jwt))).toBe(true);
  });

  it("registra objetos que JSON no puede convertir sin romperse", () => {
    const circular: Record<string, unknown> = {};
    circular.yo = circular;
    expect(registrarError("circular", circular).mensaje).toBe("[object Object]");
  });
});

describe("Pregunta 21 · vencimiento del JWT (solo experiencia de usuario; valida el servidor)", () => {
  const ahora = 1_700_000_000_000;

  it("lee exp en milisegundos", () => {
    expect(vencimientoMs(tokenQueVence(1_700_000_600))).toBe(1_700_000_600_000);
  });

  it("detecta un token vencido, con 30 s de margen por diferencia de relojes", () => {
    expect(estaVencido(tokenQueVence(ahora / 1000 - 1), ahora)).toBe(true);
    expect(estaVencido(tokenQueVence(ahora / 1000 + 20), ahora)).toBe(true); // dentro del margen
    expect(estaVencido(tokenQueVence(ahora / 1000 + 600), ahora)).toBe(false);
  });

  it("calcula cuánto falta para cerrar la sesión", () => {
    expect(msHastaVencer(tokenQueVence(ahora / 1000 + 600), ahora)).toBe(570_000);
    expect(msHastaVencer(tokenQueVence(ahora / 1000 - 600), ahora)).toBe(0);
  });

  it("un token sin exp o ilegible no se da por vencido: decide el servidor con 401", () => {
    expect(vencimientoMs("no-es-un-jwt")).toBeNull();
    expect(vencimientoMs("a.%%%.c")).toBeNull();
    expect(estaVencido(`${base64url({ alg: "HS256" })}.${base64url({ sub: "1" })}.x`, ahora)).toBe(false);
  });
});

describe("Pregunta 16/22 · sin red del teléfono ≠ servidor inalcanzable", () => {
  beforeEach(() => configurarConexion({ url: "http://prueba", token: "abc", alExpirar: () => {} }));
  afterEach(() => {
    vi.unstubAllGlobals();
    fijarEstadoRed(null);
  });

  it("si Android informa que no hay red, el mensaje lo dice y no culpa al servidor", async () => {
    fijarEstadoRed(false);
    vi.stubGlobal("fetch", vi.fn(async () => Promise.reject(new TypeError("Network request failed"))));
    const error = await pedir("/api/x").catch((e: unknown) => e);
    expect(error).toMatchObject({ status: 0 });
    expect((error as Error).message).toContain("no tiene conexión");
  });

  it("con red pero backend caído, el mensaje apunta a la dirección y al backend", async () => {
    fijarEstadoRed(true);
    vi.stubGlobal("fetch", vi.fn(async () => Promise.reject(new TypeError("Network request failed"))));
    const error = await pedir("/api/x").catch((e: unknown) => e);
    expect((error as Error).message).toContain("No se pudo conectar con http://prueba");
  });
});
