import { useLocalSearchParams, useRouter } from "expo-router";
import { useCallback } from "react";
import { PredioForm } from "../../../../components/PredioForm";
import { EstadoConsulta, NoDisponible, Pantalla } from "../../../../components/ui";
import { useConsulta } from "../../../../hooks/useConsulta";
import { prediosApi } from "../../../../infra/http/prediosApi";
import { leerId } from "../../../../utils/rutas";

export default function EditarPredioRemoto() {
  const router = useRouter();
  const id = leerId(useLocalSearchParams<{ id: string }>().id);
  const consultar = useCallback(async () => (id === null ? null : prediosApi.obtener(id)), [id]);
  const { datos: predio, cargando, error, recargar } = useConsulta(consultar);
  if (id === null) return <NoDisponible mensaje="Identificador no válido." alVolver={() => router.dismissTo("/remoto/predios")} />;
  return (
    <Pantalla>
      <EstadoConsulta cargando={cargando && !predio} error={error} alReintentar={recargar} />
      {predio && (
        // key con la versión: si al recargar cambió en el servidor, el formulario se vuelve a llenar
        <PredioForm
          key={`${predio.id}-${predio.version}`}
          inicial={predio}
          textoBoton="Guardar cambios"
          alGuardar={async (datos) => {
            await prediosApi.editar(predio.id, datos, predio.version ?? 0);
            router.back(); // el detalle vuelve a consultar al recuperar el foco
          }}
        />
      )}
    </Pantalla>
  );
}
