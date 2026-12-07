import { ClipboardList } from "lucide-react-native";
import { useState } from "react";
import { View } from "react-native";
import { ListaConsulta } from "../../../components/ListaConsulta";
import { Aviso, Boton, Fichas, Renglon, estilos } from "../../../components/ui";
import { puedeTrabajarLabores } from "../../../domain/gestion";
import { useConsulta } from "../../../hooks/useConsulta";
import { useEnvio } from "../../../hooks/useEnvio";
import { gestionApi } from "../../../infra/http/gestionApi";
import { parcelasApi } from "../../../infra/http/parcelasApi";
import { prediosApi } from "../../../infra/http/prediosApi";
import { accionLabor, accionesPendientes, conCopia } from "../../../offline/colaCampo";
import { estadoConAcciones, siguienteAccion, textoCopia, type AccionLabor } from "../../../offline/reglasCampo";
import { useAuth } from "../../../state/AuthContext";
import { PALETTE } from "../../../theme/palette";

const consultarRed = async () => {
  const [labores, parcelas, predios] = await Promise.all([gestionApi.labores(), parcelasApi.listar(), prediosApi.listar()]);
  return labores
    .map((l) => {
      const parcela = parcelas.find((p) => p.id === l.parcelaId);
      return { ...l, lugar: parcela ? `${predios.find((p) => p.id === parcela.predioId)?.nombre ?? "?"} · ${parcela.codigo}` : "Sin parcela" };
    })
    .sort((a, b) => b.fechaPlan.localeCompare(a.fechaPlan));
};

// Sin señal se ve la última copia; lo pulsado sin señal se muestra ya aplicado y marcado "pendiente de envío".
const consultar = async () => {
  const [{ datos, copiaDel }, pendientes] = await Promise.all([conCopia("labores", consultarRed), accionesPendientes()]);
  const lista = datos.map((l) => {
    const acciones = pendientes.get(l.id) ?? [];
    return { ...l, estado: estadoConAcciones(l.estado, acciones), enCola: acciones.length > 0 };
  });
  return { lista, copiaDel };
};
const hoy = () => new Date(Date.now() - new Date().getTimezoneOffset() * 60_000).toISOString().slice(0, 10);
const FILTROS = [{ valor: "pendientes", texto: "Pendientes" }, { valor: "hechas", texto: "Hechas" }, { valor: "todas", texto: "Todas" }] as const;
const TEXTO_ACCION: Record<AccionLabor, string> = { iniciar: "Iniciar", ejecutar: "Marcar como hecha" };

export default function Labores() {
  const { sesion } = useAuth();
  const { datos, cargando, error, recargar } = useConsulta(consultar);
  const [filtro, setFiltro] = useState<(typeof FILTROS)[number]["valor"]>("pendientes");
  const { enviando, error: fallo, enviar } = useEnvio();
  const [aviso, setAviso] = useState<string | null>(null);
  const abierta = (estado: string) => estado !== "EJECUTADA" && estado !== "CANCELADA";
  const visibles = datos?.lista.filter((l) => filtro === "todas" || (filtro === "pendientes" ? abierta(l.estado) : l.estado === "EJECUTADA")) ?? null;

  const cambiar = (id: number, titulo: string, accion: AccionLabor) =>
    void enviar(async () => {
      setAviso(null);
      const r = await accionLabor(id, accion, titulo, accion === "ejecutar" ? hoy() : null);
      if (!r.enviado) setAviso("Sin señal: quedó guardado en el teléfono y se enviará solo al volver la conexión.");
      await recargar();
    });

  return (
    <ListaConsulta
      datos={visibles} cargando={cargando} error={error} recargar={recargar} vacio="No hay labores en este grupo."
      clave={(l) => String(l.id)}
      cabecera={
        <View style={estilos.bloque}>
          {datos?.copiaDel && <Aviso texto={textoCopia(datos.copiaDel)} />}
          <Fichas opciones={FILTROS} valor={filtro} alElegir={setFiltro} />
          {aviso && <Aviso texto={aviso} />}
          {fallo && <Aviso tipo="error" texto={fallo} />}
        </View>
      }
      pintar={(l) => {
        const titulo = l.tipo.replaceAll("_", " ");
        const siguiente = siguienteAccion(l.estado);
        return (
          <Renglon
            icono={ClipboardList}
            color={PALETTE.acento}
            titulo={titulo}
            detalle={`${l.lugar}\n${l.estado.replaceAll("_", " ")}${l.enCola ? " (pendiente de envío)" : ""} · ${l.fechaPlan}`}
            alerta={abierta(l.estado) && l.fechaPlan < hoy() ? "Atrasada" : undefined}
          >
            {puedeTrabajarLabores(sesion?.rol) && siguiente && (
              <Boton
                tipo={siguiente === "iniciar" ? "borde" : "lleno"}
                texto={TEXTO_ACCION[siguiente]}
                ocupado={enviando}
                alPulsar={() => cambiar(l.id, `${titulo} · ${l.lugar}`, siguiente)}
              />
            )}
          </Renglon>
        );
      }}
    />
  );
}
