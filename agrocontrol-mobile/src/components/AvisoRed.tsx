import { useRouter } from "expo-router";
import { RefreshCw, WifiOff, X } from "lucide-react-native";
import { createContext, useContext, type ReactNode } from "react";
import { Pressable, StyleSheet, Text, View } from "react-native";
import { useConexion, useSincronizacionAutomatica, type AvisoSync } from "../hooks/useConexion";
import { FUENTE, PALETTE } from "../theme/palette";

// Franja sobre la barra inferior. Solo aparece cuando hace falta: sin red, o con el resultado de una
// sincronización automática. Con red y sin novedades no ocupa espacio, así que la interfaz queda igual que antes.
// La sincronización automática vive UNA vez (en el layout privado). La franja se dibuja sobre la barra de pestañas
// o al pie de las demás pantallas, y las dos leen el mismo aviso: cambiar de pantalla no lo pierde ni sincroniza de nuevo.
const AvisoSyncContext = createContext<{ aviso: AvisoSync | null; cerrar: () => void }>({ aviso: null, cerrar: () => {} });

export function ProveedorAvisoRed({ children }: { children: ReactNode }) {
  const valor = useSincronizacionAutomatica();
  return <AvisoSyncContext.Provider value={valor}>{children}</AvisoSyncContext.Provider>;
}

export function AvisoRed() {
  const router = useRouter();
  const conectado = useConexion();
  const { aviso, cerrar } = useContext(AvisoSyncContext);

  if (conectado === false) {
    return (
      <Pressable
        accessibilityRole="button"
        accessibilityLabel="Sin conexión. Abrir lo guardado en el teléfono y los cambios pendientes."
        accessibilityLiveRegion="polite"
        onPress={() => router.push("/remoto/offline")}
        style={({ pressed }) => [styles.franja, styles.sinRed, pressed && { opacity: 0.85 }]}
      >
        <WifiOff size={18} color={PALETTE.superficie} />
        <Text style={[styles.texto, { color: PALETTE.superficie }]} maxFontSizeMultiplier={1.4}>
          Sin conexión. Labores, incidencias y predios se guardan en el teléfono y se envían al volver la señal.
        </Text>
      </Pressable>
    );
  }
  if (!aviso) return null;
  const error = aviso.tipo === "error";
  return (
    <View style={[styles.franja, { backgroundColor: error ? PALETTE.inactivoSuave : PALETTE.acentoSuave }]}>
      <RefreshCw size={18} color={error ? PALETTE.inactivo : PALETTE.acento} />
      <Text accessibilityLiveRegion="polite" style={[styles.texto, { color: error ? PALETTE.inactivo : PALETTE.texto }]} maxFontSizeMultiplier={1.4}>
        {aviso.texto}
      </Text>
      <Pressable accessibilityRole="button" accessibilityLabel="Cerrar aviso de sincronización" onPress={cerrar} hitSlop={12} style={styles.cerrar}>
        <X size={18} color={PALETTE.textoSuave} />
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  franja: { flexDirection: "row", alignItems: "center", gap: 10, paddingHorizontal: 14, paddingVertical: 10 },
  sinRed: { backgroundColor: PALETTE.oscuro },
  texto: { flex: 1, fontFamily: FUENTE.texto, fontSize: 14, lineHeight: 19 },
  cerrar: { minWidth: 32, minHeight: 32, alignItems: "center", justifyContent: "center" },
});
