import { beforeEach, describe, expect, it, jest } from "@jest/globals";
import { fireEvent, render, screen } from "@testing-library/react-native";
import type { ComponentProps } from "react";
import { BarraInferior } from "../../src/components/BarraInferior";

jest.mock("react-native-safe-area-context", () => require("react-native-safe-area-context/jest/mock").default);
// La franja de red tiene su propia lógica (NetInfo, sincronización): aquí solo importa la barra
jest.mock("../../src/components/AvisoRed", () => ({ AvisoRed: () => null }));
let mockRol = "OPERARIO";
jest.mock("../../src/state/AuthContext", () => ({ useAuth: () => ({ sesion: { rol: mockRol } }) }));

type Props = ComponentProps<typeof BarraInferior>;
const NOMBRES = ["index", "predios", "mapa", "labores", "incidencias"];

function propiedades(activa: number) {
  const navigateToTab = jest.fn();
  const emit = jest.fn<(evento: unknown) => { defaultPrevented: boolean }>(() => ({ defaultPrevented: false }));
  const props = {
    state: { index: activa, routes: NOMBRES.map((name) => ({ key: `${name}-k`, name, params: undefined })) },
    descriptors: {},
    emitter: { emit },
    navigateToTab,
    insets: { top: 0, bottom: 0, left: 0, right: 0 },
  } as unknown as Props;
  return { props, navigateToTab, emit };
}

describe("Barra inferior (pestañas)", () => {
  beforeEach(() => {
    mockRol = "OPERARIO";
  });

  it("marca la pestaña activa", async () => {
    await render(<BarraInferior {...propiedades(3).props} />);
    expect(screen.getByRole("tab", { name: "Ir a Labores" }).props.accessibilityState).toMatchObject({ selected: true });
    expect(screen.getByRole("tab", { name: "Ir a Inicio" }).props.accessibilityState).toMatchObject({ selected: false });
  });

  it("cambia de pestaña sin apilar pantallas", async () => {
    const { props, navigateToTab, emit } = propiedades(0);
    await render(<BarraInferior {...props} />);
    await fireEvent.press(screen.getByRole("tab", { name: "Ir a Mapa" }));
    expect(emit).toHaveBeenCalledWith(expect.objectContaining({ type: "tabPress", target: "mapa-k" }));
    expect(navigateToTab).toHaveBeenCalledWith("mapa-k");
  });

  it("pulsar la pestaña en la que ya está no navega", async () => {
    const { props, navigateToTab } = propiedades(1);
    await render(<BarraInferior {...props} />);
    await fireEvent.press(screen.getByRole("tab", { name: "Ir a Predios" }));
    expect(navigateToTab).not.toHaveBeenCalled();
  });

  it("oculta Alertas al rol que no puede ver incidencias", async () => {
    mockRol = "ALMACENERO";
    await render(<BarraInferior {...propiedades(0).props} />);
    expect(screen.queryByRole("tab", { name: "Ir a Alertas" })).toBeNull();
    expect(screen.getAllByRole("tab")).toHaveLength(4);
  });
});
