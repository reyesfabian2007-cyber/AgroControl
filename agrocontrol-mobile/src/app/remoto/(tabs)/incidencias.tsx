import { useLocalSearchParams, useRouter } from "expo-router";
import { CloudUpload, TriangleAlert } from "lucide-react-native";
import { FlatList, View } from "react-native";
import { EmptyState } from "../../../components/EmptyState";
import { Aviso, Flotante, EstadoConsulta, Renglon, estilos } from "../../../components/ui";
import { useConsulta } from "../../../hooks/useConsulta";
import { incidenciasApi } from "../../../infra/http/incidenciasApi";
import { conCopia, incidenciasPendientes } from "../../../offline/colaCampo";
import { textoCopia } from "../../../offline/reglasCampo";
import { PALETTE } from "../../../theme/palette";

const consultar = async () => {
  const [servidor, pendientes] = await Promise.all([conCopia("incidencias", incidenciasApi.listar), incidenciasPendientes()]);
  return { ...servidor, pendientes };
};

export default function Incidencias() {
  const router = useRouter();
  const { aviso } = useLocalSearchParams<{ aviso?: string }>();
  const { datos, cargando, error, recargar } = useConsulta(consultar);
  return (
    <View style={estilos.flex}>
      <FlatList
        data={datos?.datos ?? []}
        keyExtractor={(i) => String(i.id)}
        contentContainerStyle={estilos.lista}
        refreshing={cargando && datos !== null}
        onRefresh={recargar}
        ListHeaderComponent={
          <View style={estilos.cabeceraLista}>
            {aviso && <Aviso texto={aviso} />}
            {datos?.copiaDel && <Aviso texto={textoCopia(datos.copiaDel)} />}
            <EstadoConsulta cargando={cargando && !datos} error={error} alReintentar={recargar} />
            {/* Registradas sin señal: todavía no tienen id del servidor, por eso no abren la ficha de fotos */}
            {datos?.pendientes.map((p) => (
              <Renglon
                key={`local-${p.localId}`}
                icono={CloudUpload}
                color={PALETTE.disponible}
                titulo={p.descripcion}
                detalle={`PENDIENTE DE ENVÍO · ${p.lugar}${p.fotos ? ` · ${p.fotos} foto(s)` : ""}`}
                alerta={p.ultimoError ? `Intentos fallidos: ${p.intentos}. ${p.ultimoError}` : undefined}
              />
            ))}
          </View>
        }
        ListEmptyComponent={datos && datos.pendientes.length === 0 ? <EmptyState mensaje="No hay incidencias." /> : undefined}
        renderItem={({ item }) => (
          <Renglon
            icono={TriangleAlert}
            color={item.estado === "RESUELTA" ? PALETTE.acento : PALETTE.disponible}
            titulo={item.descripcion}
            detalle={`${item.estado.replaceAll("_", " ")} · ${item.fecha.slice(0, 10)}`}
            alPulsar={() => router.push({ pathname: "/remoto/incidencias/[id]", params: { id: String(item.id) } })}
          />
        )}
      />
      <Flotante texto="Nueva incidencia" alPulsar={() => router.push("/remoto/incidencias/nueva")} />
    </View>
  );
}
