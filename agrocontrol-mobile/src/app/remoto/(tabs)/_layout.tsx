import { Tabs } from "expo-router/tabs";
import { BarraInferior } from "../../../components/BarraInferior";
import { puedeVer } from "../../../domain/gestion";
import { useAuth } from "../../../state/AuthContext";
import { FUENTE, PALETTE } from "../../../theme/palette";

// Las cinco pantallas principales. Cada pestaña mantiene su estado al cambiar de una a otra;
// las fichas y formularios (predios/[id], incidencias/nueva...) se abren encima, en la pila de remoto/_layout.
export default function PestanasLayout() {
  const { sesion } = useAuth();
  return (
    <Tabs
      tabBar={(props) => <BarraInferior {...props} />}
      screenOptions={{
        headerStyle: { backgroundColor: PALETTE.oscuro },
        headerTintColor: PALETTE.superficie,
        headerTitleStyle: { fontFamily: FUENTE.titulo },
        sceneStyle: { backgroundColor: PALETTE.fondo },
      }}
    >
      <Tabs.Screen name="index" options={{ title: "AgroControl" }} />
      <Tabs.Screen name="predios" options={{ title: "Predios" }} />
      <Tabs.Screen name="mapa" options={{ title: "Mapa" }} />
      <Tabs.Screen name="labores" options={{ title: "Labores" }} />
      {/* Sin permiso, la pestaña no existe: tampoco se llega por enlace. El backend igual responde 403. */}
      <Tabs.Screen name="incidencias" options={{ title: "Incidencias", href: puedeVer(sesion?.rol, "incidencias") ? undefined : null }} />
    </Tabs>
  );
}
