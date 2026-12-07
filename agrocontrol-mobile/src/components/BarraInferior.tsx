import type { BottomTabBarProps } from "expo-router/tabs";
import { ClipboardList, House, LandPlot, Map, TriangleAlert, type LucideIcon } from "lucide-react-native";
import { Pressable, StyleSheet, Text, View } from "react-native";
import { useSafeAreaInsets } from "react-native-safe-area-context";
import { puedeVer } from "../domain/gestion";
import { useAuth } from "../state/AuthContext";
import { FUENTE, PALETTE } from "../theme/palette";
import { AvisoRed } from "./AvisoRed";

// Nombre de la ruta dentro de (tabs) → texto e ícono. El orden de las pestañas es el de (tabs)/_layout.tsx.
const PESTANAS: Record<string, { texto: string; icono: LucideIcon }> = {
  index: { texto: "Inicio", icono: House },
  predios: { texto: "Predios", icono: LandPlot },
  mapa: { texto: "Mapa", icono: Map },
  labores: { texto: "Labores", icono: ClipboardList },
  incidencias: { texto: "Alertas", icono: TriangleAlert },
};

// Barra propia (mismo diseño de píldora que antes) para el navegador de pestañas de expo-router.
// Cada pestaña conserva su pantalla al cambiar: la lista filtrada o el desplazamiento siguen donde estaban.
export function BarraInferior({ state, emitter, navigateToTab }: BottomTabBarProps) {
  const margen = useSafeAreaInsets();
  const { sesion } = useAuth();
  return (
    <View>
      <AvisoRed />
      <View style={[styles.barra, { paddingBottom: margen.bottom + 6 }]} accessibilityRole="tablist">
        {state.routes.map((route, i) => {
          const pestana = PESTANAS[route.name];
          if (!pestana || (route.name === "incidencias" && !puedeVer(sesion?.rol, "incidencias"))) return null;
          const activa = state.index === i;
          const { texto, icono: Icono } = pestana;
          const ir = () => {
            const evento = emitter.emit({ type: "tabPress", target: route.key, canPreventDefault: true });
            if (!activa && !evento.defaultPrevented) navigateToTab(route.key);
          };
          return (
            <Pressable key={route.key} accessibilityRole="tab" accessibilityLabel={`Ir a ${texto}`} accessibilityState={{ selected: activa }} onPress={ir} style={styles.pestana}>
              <View style={[styles.pildora, activa && { backgroundColor: PALETTE.acentoSuave }]}>
                <Icono size={22} color={activa ? PALETTE.acento : PALETTE.textoSuave} />
              </View>
              {/* Texto grande del sistema: crece hasta 1,3x y no se parte en dos líneas; el lector de pantalla lee accessibilityLabel */}
              <Text style={[styles.texto, activa && { color: PALETTE.acento }]} numberOfLines={1} maxFontSizeMultiplier={1.3}>{texto}</Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  barra: { flexDirection: "row", backgroundColor: PALETTE.superficie, borderTopWidth: 1, borderTopColor: PALETTE.borde, paddingTop: 6 },
  pestana: { flex: 1, minHeight: 50, alignItems: "center", justifyContent: "center", gap: 2 },
  pildora: { borderRadius: 999, paddingHorizontal: 16, paddingVertical: 4 },
  texto: { fontFamily: FUENTE.fuerte, fontSize: 12, color: PALETTE.textoSuave },
});
