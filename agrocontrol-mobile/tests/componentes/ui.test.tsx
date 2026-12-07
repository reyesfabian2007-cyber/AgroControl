import { describe, expect, it, jest } from "@jest/globals";
import { fireEvent, render, screen } from "@testing-library/react-native";
import { Aviso, Boton, Campo, EstadoConsulta } from "../../src/components/ui";

jest.mock("react-native-safe-area-context", () => require("react-native-safe-area-context/jest/mock").default);
// Fuera de un navegador no hay encabezado: la pantalla usa alto 0
jest.mock("expo-router/react-navigation", () => ({ HeaderHeightContext: require("react").createContext(undefined) }));

describe("Componentes base (ui.tsx)", () => {
  it("el botón ocupado no se puede pulsar dos veces y lo anuncia al lector de pantalla", async () => {
    const alPulsar = jest.fn();
    await render(<Boton texto="Guardar" ocupado alPulsar={alPulsar} />);
    const boton = screen.getByRole("button");
    await fireEvent.press(boton);
    expect(alPulsar).not.toHaveBeenCalled();
    expect(boton.props.accessibilityState).toMatchObject({ disabled: true, busy: true });
  });

  it("el botón normal responde al toque", async () => {
    const alPulsar = jest.fn();
    await render(<Boton texto="Guardar" alPulsar={alPulsar} />);
    await fireEvent.press(screen.getByRole("button", { name: "Guardar" }));
    expect(alPulsar).toHaveBeenCalledTimes(1);
  });

  it("el campo con error lo incluye en su etiqueta accesible y lo muestra", async () => {
    await render(<Campo etiqueta="Área (ha)" error="Debe ser mayor que 0" value="" onChangeText={() => {}} />);
    expect(screen.getByLabelText("Área (ha). Error: Debe ser mayor que 0")).toBeTruthy();
    expect(screen.getByText("Debe ser mayor que 0")).toBeTruthy();
  });

  it("la contraseña se puede mostrar y volver a ocultar", async () => {
    await render(<Campo etiqueta="Contraseña" secureTextEntry value="agro" onChangeText={() => {}} />);
    expect(screen.getByLabelText("Contraseña").props.secureTextEntry).toBe(true);
    await fireEvent.press(screen.getByRole("button", { name: "Mostrar" }));
    expect(screen.getByLabelText("Contraseña").props.secureTextEntry).toBe(false);
  });

  it("un error de consulta ofrece reintentar", async () => {
    const reintentar = jest.fn();
    await render(<EstadoConsulta cargando={false} error="Sin conexión" alReintentar={reintentar} />);
    expect(screen.getByText("Sin conexión")).toBeTruthy();
    await fireEvent.press(screen.getByRole("button", { name: "Reintentar" }));
    expect(reintentar).toHaveBeenCalledTimes(1);
  });

  it("el aviso muestra su texto", async () => {
    await render(<Aviso texto="Guardado en el teléfono" />);
    expect(screen.getByText("Guardado en el teléfono")).toBeTruthy();
  });
});
