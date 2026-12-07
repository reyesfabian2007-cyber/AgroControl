import * as SecureStore from "expo-secure-store";

// Cifrado con el Keystore de Android. Se guardan los tokens, nunca la contraseña.
const CLAVE = "agrocontrol_sesion";
const CLAVE_USUARIO = "agrocontrol_ultimo_usuario";

// tokenRenovacion: token largo y opaco del servidor (V29) para pedir un JWT nuevo sin la contraseña.
// También va cifrado en el Keystore. Sesiones guardadas por versiones anteriores no lo tienen.
export type Sesion = Readonly<{ token: string; usuarioId: number; nombreCompleto: string; rol: string; url: string; tokenRenovacion?: string }>;

export const sesionStorage = {
  async leer(): Promise<Sesion | null> {
    const texto = await SecureStore.getItemAsync(CLAVE);
    return texto ? (JSON.parse(texto) as Sesion) : null;
  },
  guardar: (sesion: Sesion) => SecureStore.setItemAsync(CLAVE, JSON.stringify(sesion)),
  borrar: () => SecureStore.deleteItemAsync(CLAVE),
  leerUltimoUsuario: () => SecureStore.getItemAsync(CLAVE_USUARIO),
  guardarUltimoUsuario: (clave: string) => SecureStore.setItemAsync(CLAVE_USUARIO, clave),
};
