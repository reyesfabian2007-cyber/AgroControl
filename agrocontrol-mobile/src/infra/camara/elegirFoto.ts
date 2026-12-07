import * as ImagePicker from "expo-image-picker";

export const MAXIMO_BYTES = 5 * 1024 * 1024; // mismo límite que el backend

export type FotoElegida =
  | { tipo: "foto"; asset: ImagePicker.ImagePickerAsset }
  | { tipo: "aviso"; mensaje: string; bloqueada?: boolean };

// Cámara o galería, con el permiso pedido recién al usarla. Si se niega, se avisa y la galería sigue disponible.
// La galería usa el selector del sistema: entrega solo la foto elegida y no necesita permiso.
export async function elegirFoto(origen: "camara" | "galeria"): Promise<FotoElegida> {
  if (origen === "camara") {
    const permiso = await ImagePicker.requestCameraPermissionsAsync();
    if (!permiso.granted) {
      // canAskAgain = false: Android ya no vuelve a preguntar, hay que ir a Ajustes
      return { tipo: "aviso", mensaje: "Sin permiso de cámara. Puede elegir una foto de la galería.", bloqueada: !permiso.canAskAgain };
    }
  }
  const opciones: ImagePicker.ImagePickerOptions = { mediaTypes: ["images"], quality: 0.6 };
  const resultado = origen === "camara" ? await ImagePicker.launchCameraAsync(opciones) : await ImagePicker.launchImageLibraryAsync(opciones);
  if (resultado.canceled) return { tipo: "aviso", mensaje: "No se eligió ninguna foto." };
  const asset = resultado.assets[0];
  if ((asset.fileSize ?? 0) > MAXIMO_BYTES) throw new Error("La foto pesa más de 5 MB.");
  return { tipo: "foto", asset };
}
