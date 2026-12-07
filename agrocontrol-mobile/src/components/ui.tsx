import { ChevronRight, CircleAlert, Eye, EyeOff, Info, Plus, type LucideIcon } from "lucide-react-native";
import { HeaderHeightContext } from "expo-router/react-navigation";
import { useContext, useState, type ReactNode } from "react";
import { ActivityIndicator, KeyboardAvoidingView, Pressable, ScrollView, StyleSheet, Text, TextInput, View, type TextInputProps } from "react-native";
import { useSafeAreaInsets } from "react-native-safe-area-context";
import { FUENTE, PALETTE } from "../theme/palette";
import { Paisaje } from "./Paisaje";

// Pantalla con scroll que se achica cuando aparece el teclado: así no tapa el botón Guardar.
// El desplazamiento usa el alto REAL del encabezado (cambia con la barra de estado, el tamaño de letra o una
// pantalla sin encabezado), en vez de un número fijo. Sin navegador alrededor vale 0.
export function Pantalla({ children }: { children: ReactNode }) {
  const margen = useSafeAreaInsets();
  const altoEncabezado = useContext(HeaderHeightContext) ?? 0;
  return (
    <KeyboardAvoidingView style={estilos.flex} behavior="padding" keyboardVerticalOffset={altoEncabezado}>
      <ScrollView contentContainerStyle={[estilos.contenido, { paddingBottom: margen.bottom + 24 }]} keyboardShouldPersistTaps="handled">
        {children}
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

type BotonProps = { texto: string; alPulsar: () => void; tipo?: "lleno" | "borde" | "peligro"; apagado?: boolean; ocupado?: boolean; icono?: LucideIcon };

export function Boton({ texto, alPulsar, tipo = "lleno", apagado = false, ocupado = false, icono: Icono }: BotonProps) {
  const bloqueado = apagado || ocupado;
  const color = tipo === "lleno" ? PALETTE.superficie : tipo === "peligro" ? PALETTE.inactivo : PALETTE.acento;
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={texto}
      accessibilityState={{ disabled: bloqueado, busy: ocupado }}
      disabled={bloqueado}
      onPress={alPulsar}
      style={({ pressed }) => [
        estilos.boton,
        tipo === "lleno" ? estilos.botonLleno : { borderColor: color },
        bloqueado && estilos.apagado,
        pressed && estilos.pulsado,
      ]}
    >
      {ocupado ? <ActivityIndicator color={color} /> : (
        <>
          {Icono && <Icono size={20} color={color} />}
          <Text style={[estilos.botonTexto, { color }]}>{texto}</Text>
        </>
      )}
    </Pressable>
  );
}

// Encabezado con paisaje, como el inicio de la web. El dibujo es decorativo: el lector de pantalla lee solo el texto.
export function Hero({ sobre, titulo, texto }: { sobre: string; titulo: string; texto: string }) {
  return (
    <View style={estilos.hero}>
      <Paisaje />
      <Text style={estilos.heroSobre}>{sobre}</Text>
      {/* El resto del texto respeta el tamaño de letra del sistema sin límite; el título grande se topa en 1,5x para no tapar el paisaje */}
      <Text style={estilos.heroTitulo} accessibilityRole="header" maxFontSizeMultiplier={1.5}>{titulo}</Text>
      <Text style={estilos.heroTexto}>{texto}</Text>
    </View>
  );
}

// Círculo de color con ícono: identifica cada sección igual en el menú, las listas y las fichas.
export function Insignia({ icono: Icono, color, fondo, tamano = 44 }: { icono: LucideIcon; color: string; fondo?: string; tamano?: number }) {
  return (
    <View style={{ width: tamano, height: tamano, borderRadius: tamano * 0.32, backgroundColor: fondo ?? `${color}1F`, alignItems: "center", justifyContent: "center" }}>
      <Icono size={tamano * 0.5} color={color} />
    </View>
  );
}

export function TarjetaMenu({ titulo, detalle, color, icono, alPulsar }: { titulo: string; detalle: string; color: string; icono: LucideIcon; alPulsar: () => void }) {
  return (
    <Pressable accessibilityRole="button" accessibilityLabel={titulo} onPress={alPulsar} style={({ pressed }) => [estilos.tarjetaMenu, pressed && estilos.hundido]}>
      <Insignia icono={icono} color={color} />
      <Text style={estilos.tarjetaTitulo}>{titulo}</Text>
      <Text style={estilos.tarjetaDetalle}>{detalle}</Text>
    </Pressable>
  );
}

export function Tarjeta({ children }: { children: ReactNode }) {
  return <View style={estilos.tarjeta}>{children}</View>;
}

// Renglón de lista: insignia, título, detalle y, a la derecha, un valor o la flecha.
export function Renglon({ icono, color, titulo, detalle, valor, alerta, alPulsar, children }: {
  icono: LucideIcon; color: string; titulo: string; detalle?: string; valor?: string; alerta?: string; alPulsar?: () => void; children?: ReactNode;
}) {
  return (
    <Pressable accessibilityRole={alPulsar ? "button" : undefined} disabled={!alPulsar} onPress={alPulsar} style={({ pressed }) => [estilos.tarjeta, pressed && estilos.hundido]}>
      <View style={estilos.renglon}>
        <Insignia icono={icono} color={color} />
        <View style={estilos.flex}>
          <Text style={estilos.renglonTitulo}>{titulo}</Text>
          {detalle ? <Text style={estilos.tarjetaDetalle}>{detalle}</Text> : null}
          {alerta ? <Text style={estilos.alerta}>{alerta}</Text> : null}
        </View>
        {valor ? <Text style={estilos.renglonValor}>{valor}</Text> : null}
        {alPulsar ? <ChevronRight size={20} color={PALETTE.ejemplo} /> : null}
      </View>
      {children}
    </Pressable>
  );
}

// Botón flotante de alta. La lista deja espacio abajo para que no tape el último renglón.
export function Flotante({ texto, alPulsar }: { texto: string; alPulsar: () => void }) {
  return (
    <Pressable accessibilityRole="button" accessibilityLabel={texto} onPress={alPulsar} style={({ pressed }) => [estilos.flotante, pressed && estilos.hundido]}>
      <Plus size={22} color={PALETTE.oscuro} />
      <Text style={estilos.flotanteTexto}>{texto}</Text>
    </Pressable>
  );
}

// Filtros en una fila que se desliza, en vez de una lista larga de opciones.
export function Fichas<T extends string | number>({ opciones, valor, alElegir }: { opciones: readonly { valor: T; texto: string }[]; valor: T; alElegir: (v: T) => void }) {
  return (
    <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={estilos.fichas} accessibilityRole="radiogroup">
      {opciones.map((o) => {
        const elegida = o.valor === valor;
        return (
          <Pressable key={o.valor} accessibilityRole="radio" accessibilityState={{ checked: elegida }} onPress={() => alElegir(o.valor)} style={[estilos.ficha, elegida && estilos.fichaElegida]}>
            <Text style={[estilos.fichaTexto, elegida && { color: PALETTE.superficie }]}>{o.texto}</Text>
          </Pressable>
        );
      })}
    </ScrollView>
  );
}

export function Campo({ etiqueta, error, secureTextEntry, ...resto }: TextInputProps & { etiqueta: string; error?: string }) {
  const [activo, setActivo] = useState(false);
  const [visible, setVisible] = useState(false);
  const Ojo = visible ? EyeOff : Eye;
  return (
    <View style={estilos.grupo}>
      <Text style={estilos.etiqueta}>{etiqueta}</Text>
      <View style={[estilos.campo, activo && estilos.campoActivo, error ? estilos.campoError : null]}>
        <TextInput
          accessibilityLabel={error ? `${etiqueta}. Error: ${error}` : etiqueta}
          placeholderTextColor={PALETTE.ejemplo}
          style={estilos.campoTexto}
          secureTextEntry={secureTextEntry && !visible}
          onFocus={() => setActivo(true)}
          onBlur={() => setActivo(false)}
          {...resto}
        />
        {secureTextEntry && (
          <Pressable accessibilityRole="button" accessibilityLabel={visible ? "Ocultar" : "Mostrar"} hitSlop={12} onPress={() => setVisible(!visible)}>
            <Ojo size={22} color={PALETTE.textoSuave} />
          </Pressable>
        )}
      </View>
      {error ? <Text style={estilos.errorCampo} accessibilityLiveRegion="polite">{error}</Text> : null}
    </View>
  );
}

export function Opcion({ texto, elegida, alElegir }: { texto: string; elegida: boolean; alElegir: () => void }) {
  return (
    <Pressable accessibilityRole="radio" accessibilityState={{ checked: elegida }} onPress={alElegir} style={[estilos.opcion, elegida && estilos.opcionElegida]}>
      <View style={[estilos.radio, elegida && { borderColor: PALETTE.acento }]}>{elegida && <View style={estilos.radioPunto} />}</View>
      <Text style={estilos.opcionTexto}>{texto}</Text>
    </Pressable>
  );
}

export function Aviso({ texto, tipo = "info" }: { texto: string; tipo?: "info" | "error" }) {
  const Icono = tipo === "error" ? CircleAlert : Info;
  const color = tipo === "error" ? PALETTE.inactivo : PALETTE.acento;
  return (
    <View style={[estilos.aviso, { borderLeftColor: color }, tipo === "error" && { backgroundColor: PALETTE.inactivoSuave }]}>
      <Icono size={20} color={color} />
      <Text accessibilityLiveRegion="polite" style={[estilos.avisoTexto, tipo === "error" && { color }]}>{texto}</Text>
    </View>
  );
}

// Cargando o error de una consulta, con reintento.
export function EstadoConsulta({ cargando, error, alReintentar }: { cargando: boolean; error: string | null; alReintentar: () => void }) {
  if (error) {
    return (
      <View style={estilos.bloque}>
        <Aviso tipo="error" texto={error} />
        <Boton tipo="borde" texto="Reintentar" ocupado={cargando} alPulsar={alReintentar} />
      </View>
    );
  }
  return cargando ? <ActivityIndicator size="large" color={PALETTE.acento} accessibilityLabel="Cargando" /> : null;
}

// Ruta válida pero sin registro: mensaje claro y una salida.
export function NoDisponible({ mensaje, alVolver }: { mensaje: string; alVolver: () => void }) {
  return (
    <Pantalla>
      <Aviso tipo="error" texto={mensaje} />
      <Boton tipo="borde" texto="Volver a la lista" alPulsar={alVolver} />
    </Pantalla>
  );
}

export function Dato({ etiqueta, valor }: { etiqueta: string; valor: string }) {
  return (
    <View style={estilos.dato}>
      <Text style={estilos.datoEtiqueta}>{etiqueta}</Text>
      <Text style={estilos.datoValor}>{valor}</Text>
    </View>
  );
}

// En tablet o con el teléfono muy ancho, el contenido no se estira de borde a borde: queda centrado y legible.
export const ANCHO_MAXIMO = 640;
const CENTRADO = { width: "100%", maxWidth: ANCHO_MAXIMO, alignSelf: "center" } as const;

const SOMBRA = { shadowColor: "#173B2A", shadowOpacity: 0.1, shadowRadius: 10, shadowOffset: { width: 0, height: 4 }, elevation: 3 } as const;

export const estilos = StyleSheet.create({
  flex: { flex: 1 },
  contenido: { padding: 18, gap: 14, ...CENTRADO },
  lista: { padding: 18, paddingBottom: 104, gap: 12, ...CENTRADO },
  cabeceraLista: { gap: 10, marginBottom: 4 },
  bloque: { gap: 10 },
  formulario: { gap: 14 },
  fila: { flexDirection: "row", gap: 12 },
  titulo: { fontSize: 24, fontFamily: FUENTE.titulo, color: PALETTE.texto },
  subtitulo: { fontSize: 18, fontFamily: FUENTE.titulo, color: PALETTE.texto, marginTop: 6 },
  texto: { fontFamily: FUENTE.texto, fontSize: 15, color: PALETTE.textoSuave, lineHeight: 21 },
  dato: { flexDirection: "row", justifyContent: "space-between", gap: 16, paddingVertical: 9, borderBottomWidth: StyleSheet.hairlineWidth, borderBottomColor: PALETTE.borde },
  datoEtiqueta: { fontFamily: FUENTE.texto, fontSize: 15, color: PALETTE.textoSuave },
  boton: { minHeight: 54, flexDirection: "row", gap: 8, borderRadius: 999, borderWidth: 2, borderColor: PALETTE.acento, paddingHorizontal: 18, paddingVertical: 10, alignItems: "center", justifyContent: "center" },
  botonLleno: { backgroundColor: PALETTE.acento },
  botonTexto: { fontSize: 16, fontFamily: FUENTE.fuerte, textAlign: "center" },
  apagado: { opacity: 0.5 },
  pulsado: { opacity: 0.7 },
  grupo: { gap: 5 },
  etiqueta: { fontSize: 15, fontFamily: FUENTE.fuerte, color: PALETTE.texto },
  campo: { minHeight: 54, flexDirection: "row", alignItems: "center", borderWidth: 1.5, borderColor: PALETTE.borde, borderRadius: 16, paddingHorizontal: 14, backgroundColor: PALETTE.superficie },
  campoError: { borderColor: PALETTE.inactivo, borderWidth: 2 },
  errorCampo: { color: PALETTE.inactivo, fontFamily: FUENTE.texto, fontSize: 14 },
  opcion: { minHeight: 52, flexDirection: "row", alignItems: "center", gap: 12, borderWidth: 1.5, borderColor: PALETTE.borde, borderRadius: 16, paddingHorizontal: 14, backgroundColor: PALETTE.superficie },
  opcionElegida: { borderColor: PALETTE.acento, backgroundColor: PALETTE.acentoSuave },
  opcionTexto: { flex: 1, fontFamily: FUENTE.texto, fontSize: 16, color: PALETTE.texto },
  aviso: { flexDirection: "row", gap: 10, backgroundColor: PALETTE.acentoSuave, padding: 14, borderRadius: 14, borderLeftWidth: 4 },
  hero: { overflow: "hidden", borderRadius: 28, backgroundColor: PALETTE.oscuro, padding: 22, paddingBottom: 60, minHeight: 200, gap: 4, ...SOMBRA },
  heroSobre: { fontFamily: FUENTE.fuerte, fontSize: 12, letterSpacing: 1.5, color: "#F2C14E" },
  heroTitulo: { fontFamily: FUENTE.titulo, fontSize: 30, lineHeight: 36, color: "#FFFFFF", paddingRight: 70 },
  heroTexto: { fontFamily: FUENTE.texto, fontSize: 15, lineHeight: 21, color: "#F4F8EF", paddingRight: 90 },
  rejilla: { flexDirection: "row", flexWrap: "wrap", gap: 12 },
  tarjetaMenu: { flexGrow: 1, flexBasis: "45%", minHeight: 132, borderRadius: 22, backgroundColor: PALETTE.superficie, padding: 16, gap: 6, ...SOMBRA },
  tarjetaTitulo: { fontFamily: FUENTE.titulo, fontSize: 17, color: PALETTE.texto, marginTop: 4 },
  tarjetaDetalle: { fontFamily: FUENTE.texto, fontSize: 14, color: PALETTE.textoSuave },
  hundido: { opacity: 0.85, transform: [{ scale: 0.98 }] },
  datoValor: { flexShrink: 1, textAlign: "right", fontFamily: FUENTE.fuerte, fontSize: 16, color: PALETTE.texto },
  campoActivo: { borderColor: PALETTE.acento, borderWidth: 2 },
  campoTexto: { flex: 1, paddingVertical: 12, fontFamily: FUENTE.texto, fontSize: 16, color: PALETTE.texto },
  radio: { width: 22, height: 22, borderRadius: 11, borderWidth: 2, borderColor: PALETTE.ejemplo, alignItems: "center", justifyContent: "center" },
  radioPunto: { width: 11, height: 11, borderRadius: 6, backgroundColor: PALETTE.acento },
  avisoTexto: { flex: 1, fontFamily: FUENTE.texto, fontSize: 15, lineHeight: 21, color: PALETTE.texto },
  tarjeta: { borderRadius: 22, backgroundColor: PALETTE.superficie, padding: 16, gap: 10, ...SOMBRA },
  renglon: { flexDirection: "row", alignItems: "center", gap: 14 },
  renglonTitulo: { fontFamily: FUENTE.titulo, fontSize: 17, color: PALETTE.texto },
  renglonValor: { fontFamily: FUENTE.titulo, fontSize: 16, color: PALETTE.acento },
  alerta: { fontFamily: FUENTE.fuerte, fontSize: 14, color: PALETTE.inactivo },
  flotante: { position: "absolute", right: 18, bottom: 18, minHeight: 56, flexDirection: "row", alignItems: "center", gap: 8, borderRadius: 999, paddingHorizontal: 20, backgroundColor: PALETTE.trigo, ...SOMBRA, elevation: 6 },
  flotanteTexto: { fontFamily: FUENTE.fuerte, fontSize: 16, color: PALETTE.oscuro },
  fichas: { gap: 8, paddingVertical: 2 },
  ficha: { minHeight: 44, justifyContent: "center", borderRadius: 999, borderWidth: 1.5, borderColor: PALETTE.borde, backgroundColor: PALETTE.superficie, paddingHorizontal: 16 },
  fichaElegida: { backgroundColor: PALETTE.acento, borderColor: PALETTE.acento },
  fichaTexto: { fontFamily: FUENTE.fuerte, fontSize: 15, color: PALETTE.texto },
});
