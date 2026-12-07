import { describe, expect, it } from "vitest";
import { ApiError } from "../src/infra/http/errores";
import { estadoConAcciones, extensionDe, guardarParaDespues, siguienteAccion, textoCopia } from "../src/offline/reglasCampo";

describe("Cola del campo (labores, incidencias y fotos sin señal)", () => {
  it("solo guarda para después lo que no tuvo respuesta del servidor", () => {
    expect(guardarParaDespues(new ApiError(0, "sin red"))).toBe(true);
    for (const status of [400, 401, 403, 404, 409, 500]) expect(guardarParaDespues(new ApiError(status, "x"))).toBe(false);
    expect(guardarParaDespues(new Error("otro"))).toBe(false);
  });

  it("muestra la labor con lo pulsado sin señal ya aplicado", () => {
    expect(estadoConAcciones("PLANIFICADA", [])).toBe("PLANIFICADA");
    expect(estadoConAcciones("ASIGNADA", ["iniciar"])).toBe("EN_CURSO");
    expect(estadoConAcciones("PLANIFICADA", ["iniciar", "ejecutar"])).toBe("EJECUTADA");
    // "Marcar como hecha" sin haber iniciado no cambia nada: el servidor lo rechazaría igual
    expect(estadoConAcciones("PLANIFICADA", ["ejecutar"])).toBe("PLANIFICADA");
    expect(estadoConAcciones("CANCELADA", ["iniciar"])).toBe("CANCELADA");
  });

  it("ofrece el botón que corresponde a cada estado", () => {
    expect(siguienteAccion("PLANIFICADA")).toBe("iniciar");
    expect(siguienteAccion("ASIGNADA")).toBe("iniciar");
    expect(siguienteAccion("EN_CURSO")).toBe("ejecutar");
    expect(siguienteAccion("EJECUTADA")).toBeNull();
    expect(siguienteAccion("CANCELADA")).toBeNull();
  });

  it("conserva la extensión de la foto para que el servidor reciba el tipo correcto", () => {
    expect(extensionDe("file:///data/cache/ImagePicker/abc.jpeg")).toBe("jpeg");
    expect(extensionDe("file:///data/cache/x.PNG")).toBe("png");
    expect(extensionDe("content://media/external/images/123")).toBe("jpg");
  });

  it("avisa de cuándo es la copia que se muestra sin señal", () => {
    const ahora = new Date("2026-05-10T12:00:00Z");
    expect(textoCopia("2026-05-10T11:59:50Z", ahora)).toContain("hace un momento");
    expect(textoCopia("2026-05-10T11:30:00Z", ahora)).toContain("hace 30 min");
    expect(textoCopia("2026-05-10T09:00:00Z", ahora)).toContain("hace 3 h");
    expect(textoCopia("2026-05-01T09:00:00Z", ahora)).toContain("el 2026-05-01");
  });
});
