import { useRouter } from "expo-router";
import { useState } from "react";
import { Alert, FlatList, Text, View } from "react-native";
import { EmptyState } from "../../../components/EmptyState";
import { Aviso, Boton, EstadoConsulta, estilos } from "../../../components/ui";
import { useConsulta } from "../../../hooks/useConsulta";
import { textoDeResultado, useConexion } from "../../../hooks/useConexion";
import { useEnvio } from "../../../hooks/useEnvio";
import { descargarPredios, descartarPendiente, listarCache, marcarBaja, sincronizar, type Operacion } from "../../../offline/cache";
import { descartarDeColaCampo, listarColaCampo, type ElementoCola } from "../../../offline/colaCampo";
import { useAuth } from "../../../state/AuthContext";

// Qué indica cada estado: el usuario siempre sabe si un dato ya lo confirmó el servidor o vive solo en el teléfono.
const ETIQUETA: Record<Operacion, string> = {
  editar: "PENDIENTE: guardado solo en este teléfono",
  alta: "ALTA PENDIENTE: el servidor todavía no lo tiene",
  baja: "BAJA PENDIENTE: se eliminará del servidor al sincronizar",
};

const consultar = async () => {
  const [predios, campo] = await Promise.all([listarCache(), listarColaCampo()]);
  return { predios, campo };
};

export default function SinConexion() {
  const router = useRouter();
  const { esAdmin } = useAuth();
  const conectado = useConexion();
  const { datos: todo, cargando, error, recargar } = useConsulta(consultar);
  const datos = todo?.predios ?? null;
  const campo = todo?.campo ?? [];
  const { enviando, error: fallo, enviar } = useEnvio();
  const [mensaje, setMensaje] = useState<string | null>(null);
  const pendientes = (datos?.filter((p) => p.pendiente).length ?? 0) + campo.length;

  const ejecutar = (accion: () => Promise<string>) =>
    enviar(async () => {
      setMensaje(null);
      setMensaje(await accion());
      await recargar();
    });

  const eliminar = (id: number, nombre: string, version: number) =>
    Alert.alert("Eliminar sin conexión", `${nombre} se eliminará del servidor al sincronizar, solo si nadie lo modificó antes.`, [
      { text: "Cancelar", style: "cancel" },
      {
        text: "Marcar para eliminar",
        style: "destructive",
        onPress: () =>
          void ejecutar(async () => {
            await marcarBaja(id, nombre, version);
            return "Baja guardada como pendiente.";
          }),
      },
    ]);

  const descartar = (id: number, nombre: string) =>
    Alert.alert("Descartar cambio", `Se pierde lo que cambió sin conexión en ${nombre}.`, [
      { text: "Cancelar", style: "cancel" },
      {
        text: "Descartar",
        style: "destructive",
        onPress: () =>
          void ejecutar(async () => {
            await descartarPendiente(id);
            return "Cambio descartado.";
          }),
      },
    ]);

  const descartarCampo = (e: ElementoCola) =>
    Alert.alert("Descartar", `Se pierde lo guardado sin conexión: ${e.titulo}.`, [
      { text: "Cancelar", style: "cancel" },
      {
        text: "Descartar",
        style: "destructive",
        onPress: () =>
          void ejecutar(async () => {
            await descartarDeColaCampo(e.tipo, e.localId);
            return "Descartado.";
          }),
      },
    ]);

  return (
    <FlatList
      data={datos ?? []}
      keyExtractor={(p) => String(p.id)}
      contentContainerStyle={estilos.lista}
      ListHeaderComponent={
        <View style={estilos.cabeceraLista}>
          <Aviso
            tipo={conectado === false ? "error" : "info"}
            texto={
              conectado === false
                ? "Sin conexión: puede consultar la copia y dejar cambios pendientes. Descargar y sincronizar necesitan al servidor."
                : "Con conexión: los cambios pendientes se envían solos al recuperar la señal, o con Sincronizar."
            }
          />
          <Text style={estilos.texto}>Copia de los predios y trabajo de campo guardados en SQLite. Pendientes de confirmar: {pendientes}.</Text>
          <Boton texto="Descargar del servidor" apagado={conectado === false} ocupado={enviando} alPulsar={() => void ejecutar(async () => `${await descargarPredios()} predios descargados.`)} />
          <Boton
            tipo="borde"
            texto="Sincronizar cambios"
            apagado={pendientes === 0 || conectado === false}
            ocupado={enviando}
            alPulsar={() =>
              void ejecutar(async () => textoDeResultado(await sincronizar()).texto)
            }
          />
          {esAdmin && <Boton tipo="borde" texto="Nuevo predio sin conexión" alPulsar={() => router.push("/remoto/offline/nuevo")} />}
          {fallo && <Aviso tipo="error" texto={fallo} />}
          {mensaje && <Aviso texto={mensaje} />}
          <EstadoConsulta cargando={cargando && !datos} error={error} alReintentar={recargar} />
          {campo.length > 0 && <Text style={estilos.subtitulo}>Trabajo de campo en cola ({campo.length})</Text>}
          {campo.map((e) => (
            <View key={`${e.tipo}-${e.localId}`} style={estilos.tarjeta}>
              <Text style={estilos.renglonTitulo}>{e.titulo}</Text>
              <Aviso texto="PENDIENTE: se envía solo al volver la señal" />
              {e.intentos > 0 && <Aviso tipo="error" texto={`Intentos fallidos: ${e.intentos}. Último error: ${e.ultimoError ?? "desconocido"}`} />}
              <Boton tipo="peligro" texto="Descartar" alPulsar={() => descartarCampo(e)} />
            </View>
          ))}
          {datos && datos.length > 0 && <Text style={estilos.subtitulo}>Predios</Text>}
        </View>
      }
      ListEmptyComponent={datos ? <EmptyState mensaje="La copia está vacía. Con conexión, pulse Descargar." /> : undefined}
      renderItem={({ item }) => (
        <View style={estilos.tarjeta}>
          <Text style={estilos.renglonTitulo}>{item.nombre}</Text>
          <Text style={estilos.texto}>{item.ubicacion || "Sin ubicación"} · {item.areaHa} ha · {item.operacion === "alta" ? "sin id del servidor" : `versión ${item.version}`}</Text>
          {item.operacion && <Aviso texto={ETIQUETA[item.operacion]} />}
          {item.intentos > 0 && <Aviso tipo="error" texto={`Intentos fallidos: ${item.intentos}. Último error: ${item.ultimoError ?? "desconocido"}`} />}
          {esAdmin && (item.operacion === null || item.operacion === "editar") && (
            <Boton tipo="borde" texto="Editar sin conexión" alPulsar={() => router.push({ pathname: "/remoto/offline/[id]", params: { id: String(item.id) } })} />
          )}
          {esAdmin && item.operacion === null && <Boton tipo="peligro" texto="Eliminar sin conexión" alPulsar={() => eliminar(item.id, item.nombre, item.version)} />}
          {item.pendiente && <Boton tipo="peligro" texto="Descartar cambio" alPulsar={() => descartar(item.id, item.nombre)} />}
        </View>
      )}
    />
  );
}
