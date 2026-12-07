import { useRouter } from "expo-router";
import { FlatList, View } from "react-native";
import { EmptyState } from "../../../components/EmptyState";
import { PredioCard } from "../../../components/PredioCard";
import { Flotante, EstadoConsulta, estilos } from "../../../components/ui";
import { parcelasDe } from "../../../domain/reglas";
import { useConsulta } from "../../../hooks/useConsulta";
import { parcelasApi } from "../../../infra/http/parcelasApi";
import { prediosApi } from "../../../infra/http/prediosApi";
import { useAuth } from "../../../state/AuthContext";

const consultar = async () => {
  const [predios, parcelas] = await Promise.all([prediosApi.listar(), parcelasApi.listar()]);
  return { predios, parcelas };
};

export default function PrediosRemotos() {
  const router = useRouter();
  const { esAdmin } = useAuth();
  const { datos, cargando, error, recargar } = useConsulta(consultar);
  return (
    <View style={estilos.flex}>
    <FlatList
      data={datos?.predios ?? []}
      keyExtractor={(p) => String(p.id)}
      contentContainerStyle={estilos.lista}
      refreshing={cargando && datos !== null}
      onRefresh={recargar}
      ListHeaderComponent={
        <View style={estilos.cabeceraLista}>
          <EstadoConsulta cargando={cargando && !datos} error={error} alReintentar={recargar} />
        </View>
      }
      ListEmptyComponent={datos ? <EmptyState mensaje="El servidor no tiene predios." /> : undefined}
      renderItem={({ item }) => (
        <PredioCard
          predio={item}
          cantidadParcelas={parcelasDe(item.id, datos?.parcelas ?? []).length}
          alSeleccionar={(id) => router.push({ pathname: "/remoto/predios/[id]", params: { id: String(id) } })}
        />
      )}
    />
      {esAdmin && <Flotante texto="Nuevo predio" alPulsar={() => router.push("/remoto/predios/nuevo")} />}
    </View>
  );
}
