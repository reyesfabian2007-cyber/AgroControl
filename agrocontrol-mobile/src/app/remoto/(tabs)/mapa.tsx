import { useMemo } from "react";
import { Linking, View } from "react-native";
import { WebView } from "react-native-webview";
import { Aviso, EstadoConsulta, Pantalla, estilos } from "../../../components/ui";
import { useConsulta } from "../../../hooks/useConsulta";
import { gestionApi } from "../../../infra/http/gestionApi";
import { paginaMapa } from "../../../infra/mapa/paginaMapa";

export default function MapaPantalla() {
  const { datos, cargando, error, recargar } = useConsulta(gestionApi.mapa);
  const html = useMemo(() => (datos ? paginaMapa(datos) : ""), [datos]);
  if (!datos) return <Pantalla><EstadoConsulta cargando={cargando} error={error} alReintentar={recargar} /></Pantalla>;
  const sinUbicar = datos.parcelas.filter((p) => p.latitud === null).length;
  return (
    <View style={estilos.flex}>
      {sinUbicar > 0 && <Aviso texto={`${sinUbicar} parcela(s) sin ubicar: se dibujan en la web.`} />}
      <WebView
        style={estilos.flex}
        originWhitelist={["about:blank"]}
        source={{ html }}
        // Los enlaces (créditos del mapa) se abren en el navegador, nunca dentro de la app
        onShouldStartLoadWithRequest={(r) => {
          if (r.url.startsWith("https://")) void Linking.openURL(r.url);
          return r.url.startsWith("about:");
        }}
      />
    </View>
  );
}
