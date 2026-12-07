import { Link, Redirect } from "expo-router";
import { useState } from "react";
import { Text } from "react-native";
import { Aviso, Boton, Campo, Hero, Pantalla, estilos } from "../components/ui";
import { useEnvio } from "../hooks/useEnvio";
import { URL_POR_DEFECTO } from "../infra/http/config";
import { useAuth } from "../state/AuthContext";
import { FUENTE, PALETTE } from "../theme/palette";

export default function Login() {
  const { sesion, aviso, entrar } = useAuth();
  const [url, setUrl] = useState(URL_POR_DEFECTO);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const { enviando, error, enviar } = useEnvio();

  // Con sesión, el login se reemplaza: Atrás no vuelve a esta pantalla
  if (sesion) return <Redirect href="/remoto" />;

  const completo = url.trim() !== "" && email.trim() !== "" && password !== "";
  const pulsar = () => {
    if (completo) void enviar(() => entrar(url, email, password));
  };

  return (
    <Pantalla>
      <Hero sobre="AGROCONTROL" titulo="Bienvenido" texto="Entre con su usuario de AgroControl." />
      {aviso && <Aviso tipo="error" texto={aviso} />}
      <Campo testID="login-servidor" etiqueta="Servidor" value={url} onChangeText={setUrl} autoCapitalize="none" autoCorrect={false} keyboardType="url" />
      <Text style={estilos.texto}>En un teléfono real, es la IP de la PC: http://192.168.0.10:8080</Text>
      <Campo testID="login-correo" etiqueta="Correo" value={email} onChangeText={setEmail} autoCapitalize="none" autoCorrect={false} keyboardType="email-address" />
      <Campo testID="login-password" etiqueta="Contraseña" value={password} onChangeText={setPassword} secureTextEntry autoCapitalize="none" onSubmitEditing={pulsar} />
      {error && <Aviso tipo="error" texto={error} />}
      <Boton texto="Entrar" apagado={!completo} ocupado={enviando} alPulsar={pulsar} />
      <Link href="/diagnostico" style={{ color: PALETTE.acento, fontFamily: FUENTE.texto, fontSize: 16, paddingVertical: 12, textAlign: "center", textDecorationLine: "underline" }}>
        ¿No conecta? Diagnóstico de conexión
      </Link>
    </Pantalla>
  );
}
