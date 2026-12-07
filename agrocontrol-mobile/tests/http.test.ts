import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { aPredio } from "../src/infra/http/adaptadores";
import { configurarConexion, limpiarUrl, pedir } from "../src/infra/http/apiClient";
import { mensajeDe } from "../src/infra/http/errores";

const responder = (status: number, cuerpo: string | null) =>
  vi.stubGlobal("fetch", vi.fn(async () => new Response(cuerpo, { status })));
const alExpirar = vi.fn();

beforeEach(() => {
  alExpirar.mockClear();
  configurarConexion({ url: "http://prueba", token: "abc", alExpirar, renovar: async () => "rechazada" });
});
afterEach(() => vi.unstubAllGlobals());

describe("Cliente HTTP", () => {
  it("envía el token y devuelve el JSON", async () => {
    responder(200, '{"ok":true}');
    await expect(pedir("/api/x")).resolves.toEqual({ ok: true });
    expect(vi.mocked(fetch).mock.calls[0][1]?.headers).toMatchObject({ Authorization: "Bearer abc" });
  });
  it("204 no intenta leer JSON", async () => {
    responder(204, null);
    await expect(pedir("/api/x")).resolves.toBeNull();
  });
  it("409 conserva el detalle del backend y no cierra la sesión", async () => {
    responder(409, '{"detail":"El predio tiene parcelas"}');
    await expect(pedir("/api/x")).rejects.toMatchObject({ status: 409, message: "El predio tiene parcelas" });
    expect(alExpirar).not.toHaveBeenCalled();
  });
  it("401 con token avisa que la sesión venció", async () => {
    responder(401, "");
    await expect(pedir("/api/x")).rejects.toMatchObject({ status: 401 });
    expect(alExpirar).toHaveBeenCalledOnce();
  });
  it("sin red es status 0, distinto de un error HTTP", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => Promise.reject(new TypeError("Network request failed"))));
    const error = await pedir("/api/x").catch((e: unknown) => e);
    expect(error).toMatchObject({ status: 0 });
    expect(mensajeDe(error)).not.toContain("HTTP");
  });
  it("200 que no es JSON se informa", async () => {
    responder(200, "<html>");
    await expect(pedir("/api/x")).rejects.toThrow("JSON");
  });
  it("limpia la dirección escrita", () => expect(limpiarUrl(" http://a:8080/api/ ")).toBe("http://a:8080"));
});

it("el adaptador reemplaza los null del backend", () => {
  expect(aPredio({ id: 1, nombre: "A", ubicacion: null, areaHa: null, activo: true, version: 2 })).toMatchObject({ ubicacion: "", areaHa: 0, version: 2 });
});
