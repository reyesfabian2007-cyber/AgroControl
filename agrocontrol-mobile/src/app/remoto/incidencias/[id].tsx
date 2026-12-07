import { useLocalSearchParams, useRouter } from "expo-router";
import type { ImagePickerAsset } from "expo-image-picker";
import { useCallback, useState } from "react";
import { Image, Linking, Text } from "react-native";
import { Aviso, Boton, EstadoConsulta, NoDisponible, Pantalla, estilos } from "../../../components/ui";
import { useConsulta } from "../../../hooks/useConsulta";
import { useEnvio } from "../../../hooks/useEnvio";
import { elegirFoto } from "../../../infra/camara/elegirFoto";
import { cabeceraAuth, urlDe } from "../../../infra/http/apiClient";
import { incidenciasApi } from "../../../infra/http/incidenciasApi";
import { conCopia, fotosEnCola, subirFoto } from "../../../offline/colaCampo";
import { textoCopia } from "../../../offline/reglasCampo";
import { leerId } from "../../../utils/rutas";

const FOTO = { width: "100%", height: 220, borderRadius: 10 } as const;

export default function FotosIncidencia() {
  const router = useRouter();
  const params = useLocalSearchParams<{ id: string; aviso?: string }>();
  const id = leerId(params.id);
  const consultar = useCallback(async () => {
    if (id === null) return { fotos: { datos: [], copiaDel: null }, enCola: 0 };
    const [fotos, enCola] = await Promise.all([conCopia(`fotos-${id}`, () => incidenciasApi.fotos(id)), fotosEnCola(id)]);
    return { fotos, enCola };
  }, [id]);
  const { datos, cargando, error, recargar } = useConsulta(consultar);
  const [imagen, setImagen] = useState<ImagePickerAsset | null>(null);
  const [mensaje, setMensaje] = useState<string | null>(params.aviso ?? null);
  const [bloqueada, setBloqueada] = useState(false); // Android ya no vuelve a preguntar
  const envio = useEnvio();
  const fotos = datos?.fotos.datos ?? null;

  if (id === null) return <NoDisponible mensaje="Identificador no válido." alVolver={() => router.dismissTo("/remoto/incidencias")} />;

  const elegir = (origen: "camara" | "galeria") =>
    envio.enviar(async () => {
      setMensaje(null);
      const r = await elegirFoto(origen);
      if (r.tipo === "aviso") {
        setMensaje(r.mensaje);
        setBloqueada(r.bloqueada ?? false);
        return;
      }
      setImagen(r.asset);
      setMensaje("Vista previa: todavía no se envió.");
    });

  const subir = () =>
    envio.enviar(async () => {
      if (!imagen) return;
      const r = await subirFoto(id, imagen.uri);
      setImagen(null);
      setMensaje(
        r.enviado
          ? `El servidor guardó la foto ${r.datos.id} (${Math.round(r.datos.tamano / 1024)} KB).`
          : "Sin señal: la foto quedó guardada en el teléfono y se subirá al volver la conexión.",
      );
      await recargar();
    });

  return (
    <Pantalla>
      <Boton texto="Tomar foto" apagado={envio.enviando} alPulsar={() => void elegir("camara")} />
      <Boton tipo="borde" texto="Elegir de la galería" apagado={envio.enviando} alPulsar={() => void elegir("galeria")} />
      {bloqueada && <Boton tipo="borde" texto="Abrir ajustes de permisos" alPulsar={() => void Linking.openSettings()} />}
      {imagen && <Image source={{ uri: imagen.uri }} style={FOTO} accessibilityLabel="Vista previa de la foto" />}
      {imagen && <Boton texto="Subir al servidor" ocupado={envio.enviando} alPulsar={() => void subir()} />}
      {mensaje && <Aviso texto={mensaje} />}
      {envio.error && <Aviso tipo="error" texto={envio.error} />}
      {datos?.fotos.copiaDel && <Aviso texto={textoCopia(datos.fotos.copiaDel)} />}
      {(datos?.enCola ?? 0) > 0 && <Aviso texto={`${datos?.enCola} foto(s) esperando señal para subir.`} />}
      <Text style={estilos.subtitulo}>Fotos guardadas ({fotos?.length ?? 0})</Text>
      <EstadoConsulta cargando={cargando && !fotos} error={error} alReintentar={recargar} />
      {fotos?.map((f) => (
        <Image key={f.id} source={{ uri: urlDe(`/api/incidencias/${id}/fotos/${f.id}`), headers: cabeceraAuth() }} style={FOTO} accessibilityLabel={`Foto ${f.id} de la incidencia`} />
      ))}
    </Pantalla>
  );
}
