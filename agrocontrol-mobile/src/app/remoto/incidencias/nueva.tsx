import { useRouter } from "expo-router";
import { useState } from "react";
import { Image, Linking, Text } from "react-native";
import { Aviso, Boton, Campo, EstadoConsulta, Opcion, Pantalla, estilos } from "../../../components/ui";
import { useConsulta } from "../../../hooks/useConsulta";
import { useEnvio } from "../../../hooks/useEnvio";
import { elegirFoto } from "../../../infra/camara/elegirFoto";
import { TIPOS, type TipoIncidencia } from "../../../infra/http/incidenciasApi";
import { parcelasApi } from "../../../infra/http/parcelasApi";
import { prediosApi } from "../../../infra/http/prediosApi";
import { conCopia, registrarIncidencia } from "../../../offline/colaCampo";
import { textoCopia } from "../../../offline/reglasCampo";

// La lista de parcelas se guarda en el teléfono: así se puede registrar una incidencia en medio del campo, sin señal.
const consultar = () =>
  conCopia("parcelas-incidencia", async () => {
    const [parcelas, predios] = await Promise.all([parcelasApi.listar(), prediosApi.listar()]);
    return parcelas.map((p) => ({ id: p.id, texto: `${predios.find((x) => x.id === p.predioId)?.nombre ?? "?"} · ${p.codigo}` }));
  });

const FOTO = { width: "100%", height: 220, borderRadius: 10 } as const;

export default function NuevaIncidencia() {
  const router = useRouter();
  const { datos, cargando, error, recargar } = useConsulta(consultar);
  const [parcelaId, setParcelaId] = useState<number | null>(null);
  const [tipo, setTipo] = useState<TipoIncidencia>("PLAGA");
  const [descripcion, setDescripcion] = useState("");
  const [foto, setFoto] = useState<string | null>(null);
  const [mensajeFoto, setMensajeFoto] = useState<string | null>(null);
  const [bloqueada, setBloqueada] = useState(false);
  const envio = useEnvio();
  const parcelas = datos?.datos ?? null;

  const tomar = (origen: "camara" | "galeria") =>
    envio.enviar(async () => {
      setMensajeFoto(null);
      const r = await elegirFoto(origen);
      if (r.tipo === "aviso") {
        setMensajeFoto(r.mensaje);
        setBloqueada(r.bloqueada ?? false);
        return;
      }
      setFoto(r.asset.uri);
    });

  const guardar = () =>
    envio.enviar(async () => {
      if (parcelaId === null) throw new Error("Elija la parcela.");
      if (descripcion.trim().length < 5) throw new Error("Describa el problema (mínimo 5 caracteres).");
      const lugar = parcelas?.find((p) => p.id === parcelaId)?.texto ?? "";
      const r = await registrarIncidencia({ parcelaId, tipo, descripcion: descripcion.trim() }, lugar, foto);
      if (!r.enviado) {
        // Sin señal: queda en la cola y la lista la muestra como "pendiente de envío"
        router.dismissTo({ pathname: "/remoto/incidencias", params: { aviso: "Sin señal: la incidencia quedó guardada en el teléfono y se enviará al volver la conexión." } });
        return;
      }
      router.replace({ pathname: "/remoto/incidencias/[id]", params: { id: String(r.datos.id), ...(r.aviso ? { aviso: r.aviso } : {}) } });
    });

  return (
    <Pantalla>
      {datos?.copiaDel && <Aviso texto={textoCopia(datos.copiaDel)} />}
      <EstadoConsulta cargando={cargando && !parcelas} error={error} alReintentar={recargar} />
      <Campo etiqueta="¿Qué pasó?" value={descripcion} onChangeText={setDescripcion} multiline maxLength={1000} />
      <Text style={estilos.etiqueta}>Tipo</Text>
      {TIPOS.map((t) => <Opcion key={t} texto={t} elegida={tipo === t} alElegir={() => setTipo(t)} />)}
      <Text style={estilos.etiqueta}>Parcela</Text>
      {parcelas?.map((p) => <Opcion key={p.id} texto={p.texto} elegida={parcelaId === p.id} alElegir={() => setParcelaId(p.id)} />)}

      <Text style={estilos.etiqueta}>Foto (opcional)</Text>
      {foto ? (
        <>
          <Image source={{ uri: foto }} style={FOTO} accessibilityLabel="Vista previa de la foto" />
          <Boton tipo="borde" texto="Quitar foto" alPulsar={() => setFoto(null)} />
        </>
      ) : (
        <>
          <Boton tipo="borde" texto="Tomar foto" apagado={envio.enviando} alPulsar={() => void tomar("camara")} />
          <Boton tipo="borde" texto="Elegir de la galería" apagado={envio.enviando} alPulsar={() => void tomar("galeria")} />
        </>
      )}
      {bloqueada && <Boton tipo="borde" texto="Abrir ajustes de permisos" alPulsar={() => void Linking.openSettings()} />}
      {mensajeFoto && <Aviso texto={mensajeFoto} />}

      {envio.error && <Aviso tipo="error" texto={envio.error} />}
      <Boton texto="Registrar incidencia" ocupado={envio.enviando} alPulsar={() => void guardar()} />
    </Pantalla>
  );
}
