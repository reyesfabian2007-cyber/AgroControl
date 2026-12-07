import { useLocalSearchParams, useRouter } from "expo-router";
import { useCallback } from "react";
import { Alert, Text } from "react-native";
import { EmptyState } from "../../../components/EmptyState";
import { ParcelaCard } from "../../../components/ParcelaCard";
import { Aviso, Boton, Dato, EstadoConsulta, NoDisponible, Pantalla, Tarjeta, estilos } from "../../../components/ui";
import { useConsulta } from "../../../hooks/useConsulta";
import { useEnvio } from "../../../hooks/useEnvio";
import { parcelasApi } from "../../../infra/http/parcelasApi";
import { prediosApi } from "../../../infra/http/prediosApi";
import { useAuth } from "../../../state/AuthContext";
import { leerId } from "../../../utils/rutas";

export default function PredioRemoto() {
  const router = useRouter();
  const { esAdmin } = useAuth();
  const texto = useLocalSearchParams<{ id: string }>().id;
  const id = leerId(texto);
  const consultar = useCallback(async () => {
    if (id === null) return null; // un id mal formado no llega a la red
    const [predio, parcelas] = await Promise.all([prediosApi.obtener(id), parcelasApi.listar(id)]);
    return { predio, parcelas };
  }, [id]);
  const { datos, cargando, error, recargar } = useConsulta(consultar);
  const borrado = useEnvio();

  if (id === null) return <NoDisponible mensaje={`"${texto}" no es un identificador válido.`} alVolver={() => router.dismissTo("/remoto/predios")} />;

  const eliminar = () =>
    Alert.alert("Eliminar predio", `¿Eliminar ${datos?.predio.nombre} del servidor?`, [
      { text: "Cancelar", style: "cancel" },
      {
        text: "Eliminar",
        style: "destructive",
        onPress: () =>
          void borrado.enviar(async () => {
            await prediosApi.eliminar(id); // 204 sin cuerpo; 409 si tiene parcelas
            router.back();
          }),
      },
    ]);

  return (
    <Pantalla>
      <EstadoConsulta cargando={cargando && !datos} error={error} alReintentar={recargar} />
      {datos && (
        <>
          <Text style={estilos.titulo}>{datos.predio.nombre}</Text>
          <Tarjeta>
          <Dato etiqueta="ID" valor={`${datos.predio.id} · versión ${datos.predio.version}`} />
          <Dato etiqueta="Ubicación" valor={datos.predio.ubicacion || "Sin ubicación"} />
          <Dato etiqueta="Área" valor={`${datos.predio.areaHa} ha`} />
          <Dato etiqueta="Estado" valor={datos.predio.activo ? "Activo" : "Inactivo"} />
          </Tarjeta>
          <Text style={estilos.subtitulo}>Parcelas ({datos.parcelas.length})</Text>
          {datos.parcelas.length === 0 && <EmptyState mensaje="Este predio todavía no tiene parcelas." />}
          {datos.parcelas.map((p) => (
            <ParcelaCard key={p.id} parcela={p} nombrePredio={datos.predio.nombre} alSeleccionar={(hija) => router.push({ pathname: "/remoto/parcelas/[id]", params: { id: String(hija) } })} />
          ))}
          {borrado.error && <Aviso tipo="error" texto={borrado.error} />}
          {esAdmin && (
            <>
              <Boton texto="Agregar parcela" alPulsar={() => router.push({ pathname: "/remoto/parcelas/nuevo", params: { predioId: String(id) } })} />
              <Boton tipo="borde" texto="Editar predio" alPulsar={() => router.push({ pathname: "/remoto/predios/editar/[id]", params: { id: String(id) } })} />
              <Boton tipo="peligro" texto="Eliminar predio" ocupado={borrado.enviando} alPulsar={eliminar} />
            </>
          )}
        </>
      )}
    </Pantalla>
  );
}
