import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { configurarConexion, pedir, type ResultadoRenovacion } from "../src/infra/http/apiClient";
import { ApiError } from "../src/infra/http/errores";
import { clasificarRenovacion } from "../src/security/renovacion";

const alExpirar = vi.fn();

// fetch falso: responde 401 a cualquier token que no sea el "nuevo"
function servidor() {
  const llamadas: (string | undefined)[] = [];
  vi.stubGlobal(
    "fetch",
    vi.fn(async (_url: string, init?: RequestInit) => {
      const auth = (init?.headers as Record<string, string>).Authorization;
      llamadas.push(auth);
      return auth === "Bearer nuevo" ? new Response('{"ok":true}', { status: 200 }) : new Response("", { status: 401 });
    }),
  );
  return llamadas;
}

beforeEach(() => {
  alExpirar.mockClear();
  configurarConexion({ url: "http://prueba", token: "viejo", alExpirar, renovar: async () => "rechazada" });
});
afterEach(() => vi.unstubAllGlobals());

describe("Renovación de la sesión (token de renovación)", () => {
  it("con 401 pide un JWT nuevo y reintenta el pedido una vez", async () => {
    const llamadas = servidor();
    configurarConexion({
      renovar: async () => {
        configurarConexion({ token: "nuevo" });
        return "renovada";
      },
    });
    await expect(pedir("/api/x")).resolves.toEqual({ ok: true });
    expect(llamadas).toEqual(["Bearer viejo", "Bearer nuevo"]);
    expect(alExpirar).not.toHaveBeenCalled();
  });

  it("varios 401 a la vez hacen UNA sola renovación (dos con el mismo token parecerían un robo)", async () => {
    servidor();
    let veces = 0;
    configurarConexion({
      renovar: async () => {
        veces++;
        await new Promise((listo) => setTimeout(listo, 10));
        configurarConexion({ token: "nuevo" });
        return "renovada" as ResultadoRenovacion;
      },
    });
    await Promise.all([pedir("/api/a"), pedir("/api/b"), pedir("/api/c")]);
    expect(veces).toBe(1);
  });

  it("si el servidor rechaza la renovación, se cierra la sesión", async () => {
    servidor();
    await expect(pedir("/api/x")).rejects.toMatchObject({ status: 401 });
    expect(alExpirar).toHaveBeenCalledOnce();
  });

  it("sin señal para renovar, la sesión sigue abierta", async () => {
    servidor();
    configurarConexion({ renovar: async () => "sinRed" });
    await expect(pedir("/api/x")).rejects.toMatchObject({ status: 401 });
    expect(alExpirar).not.toHaveBeenCalled();
  });

  it("no reintenta en bucle: el pedido reintentado que vuelve a dar 401 se rinde", async () => {
    const llamadas = servidor();
    configurarConexion({ renovar: async () => "renovada" }); // dice que renovó pero el token sigue siendo malo
    await expect(pedir("/api/x")).rejects.toMatchObject({ status: 401 });
    expect(llamadas).toHaveLength(2);
  });

  it("renovar y cerrar sesión viajan sin el JWT vencido", async () => {
    const llamadas = servidor();
    await pedir("/api/auth/renovar", { method: "POST" }, undefined, { anonimo: true }).catch(() => {});
    expect(llamadas).toEqual([undefined]);
    expect(alExpirar).not.toHaveBeenCalled();
  });

  it("solo un 401/400 del servidor invalida el token de renovación", () => {
    expect(clasificarRenovacion(new ApiError(401, "x"))).toBe("rechazada");
    expect(clasificarRenovacion(new ApiError(400, "x"))).toBe("rechazada");
    expect(clasificarRenovacion(new ApiError(0, "sin red"))).toBe("sinRed");
    expect(clasificarRenovacion(new ApiError(503, "x"))).toBe("sinRed");
    expect(clasificarRenovacion(new Error("otro"))).toBe("sinRed");
  });
});
