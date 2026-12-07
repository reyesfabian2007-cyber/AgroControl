import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from "react";
import { AppState } from "react-native";
import { configurarConexion, conJson, limpiarUrl, pedir, renovarUnaVez, type ResultadoRenovacion } from "../infra/http/apiClient";
import { ApiError } from "../infra/http/errores";
import { registrarError } from "../infra/log/registro";
import { borrarDatosLocales } from "../offline/cache";
import { estaVencido, msHastaVencer } from "../security/jwt";
import { clasificarRenovacion } from "../security/renovacion";
import { sesionStorage, type Sesion } from "../security/sesionStorage";

type LoginDto = Omit<Sesion, "url" | "tokenRenovacion"> & { debeCambiarPassword: boolean; tokenRenovacion: string | null };

type Valor = {
  sesion: Sesion | null;
  cargando: boolean; // true mientras se lee SecureStore al abrir la app
  aviso: string | null;
  esAdmin: boolean; // solo decide qué botones se ven; quien protege es el backend
  entrar: (url: string, email: string, password: string) => Promise<void>;
  salir: () => Promise<void>;
};

const AuthContext = createContext<Valor | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [sesion, setSesion] = useState<Sesion | null>(null);
  const [cargando, setCargando] = useState(true);
  const [aviso, setAviso] = useState<string | null>(null);
  // La renovación se dispara desde apiClient (fuera de React): lee siempre la sesión vigente por esta referencia
  const actual = useRef<Sesion | null>(null);

  const fijar = useCallback((nueva: Sesion | null) => {
    actual.current = nueva;
    setSesion(nueva);
  }, []);

  // El servidor no aceptó el token de renovación (o no hay): se borra la sesión y las rutas privadas mandan al login.
  const expirar = useCallback(() => {
    configurarConexion({ token: null });
    fijar(null);
    setAviso("Su sesión venció. Inicie sesión de nuevo.");
    // La sesión ya quedó cerrada en memoria; si además falla el borrado en el Keystore, se registra (no se oculta)
    // y al abrir de nuevo la app el token vencido se detecta y se descarta igual.
    void sesionStorage.borrar().catch((e: unknown) => registrarError("borrar sesión vencida", e));
  }, [fijar]);

  // Cambia el token de renovación por un JWT nuevo (y otro token de renovación: el anterior ya no sirve).
  const renovar = useCallback(async (): Promise<ResultadoRenovacion> => {
    const vigente = actual.current;
    if (!vigente?.tokenRenovacion) return "rechazada";
    try {
      const dto = await pedir<LoginDto>("/api/auth/renovar", conJson("POST", { tokenRenovacion: vigente.tokenRenovacion }), undefined, { anonimo: true });
      if (actual.current !== vigente) return "renovada"; // se cerró o cambió la sesión mientras tanto
      const nueva: Sesion = {
        ...vigente,
        token: dto.token,
        nombreCompleto: dto.nombreCompleto,
        rol: dto.rol,
        tokenRenovacion: dto.tokenRenovacion ?? undefined,
      };
      // Primero al Keystore: si la app se cierra ahora, al abrir usa el token nuevo y no el ya gastado
      await sesionStorage.guardar(nueva);
      configurarConexion({ token: nueva.token });
      fijar(nueva);
      return "renovada";
    } catch (e) {
      registrarError("renovar sesión", e);
      return clasificarRenovacion(e);
    }
  }, [fijar]);

  // Renueva (una sola vez aunque lo pidan varios a la vez) y cierra la sesión solo si el servidor la rechazó.
  const renovarOExpirar = useCallback(async () => {
    if ((await renovarUnaVez()) === "rechazada") expirar();
  }, [expirar]);

  useEffect(() => {
    sesionStorage
      .leer()
      .then((guardada) => {
        if (!guardada) return;
        configurarConexion({ url: guardada.url, alExpirar: expirar, renovar });
        if (estaVencido(guardada.token) && !guardada.tokenRenovacion) return expirar(); // sin renovación no hay cómo seguir
        // Con token de renovación se entra aunque el JWT haya vencido: sin señal, la app sigue sirviendo en el campo
        configurarConexion({ token: guardada.token });
        fijar(guardada);
        if (estaVencido(guardada.token)) void renovarOExpirar();
      })
      .catch((e: unknown) => {
        // Almacén ilegible o dato dañado: se registra el motivo, se avisa y se pide iniciar sesión otra vez.
        registrarError("leer sesión guardada", e);
        setAviso("No se pudo recuperar la sesión guardada. Inicie sesión de nuevo.");
        void sesionStorage.borrar().catch((otro: unknown) => registrarError("borrar sesión dañada", otro));
      })
      .finally(() => setCargando(false));
  }, [expirar, renovar, renovarOExpirar, fijar]);

  // Al llegar el exp del JWT (con la app abierta) y al volver del segundo plano: se renueva antes de que
  // falle un pedido. Sin token de renovación (sesión de una versión anterior), se cierra como antes.
  useEffect(() => {
    if (!sesion) return;
    const alVencer = () => (sesion.tokenRenovacion ? void renovarOExpirar() : expirar());
    const espera = msHastaVencer(sesion.token);
    const reloj = espera === null ? null : setTimeout(alVencer, Math.min(espera, 2_147_483_647));
    const suscripcion = AppState.addEventListener("change", (estado) => {
      if (estado === "active" && estaVencido(sesion.token)) alVencer();
    });
    return () => {
      if (reloj) clearTimeout(reloj);
      suscripcion.remove();
    };
  }, [sesion, expirar, renovarOExpirar]);

  const entrar = async (urlEscrita: string, email: string, password: string) => {
    const url = limpiarUrl(urlEscrita);
    configurarConexion({ url, token: null, alExpirar: expirar, renovar });
    const dto = await pedir<LoginDto>("/api/auth/login", conJson("POST", { email: email.trim(), password, renovable: true }));
    if (dto.debeCambiarPassword) throw new ApiError(0, "Cambie su contraseña en la web antes de usar la app.");
    // Otro usuario u otro servidor: no debe ver ni sincronizar los datos guardados del anterior
    const clave = `${url}#${dto.usuarioId}`;
    if ((await sesionStorage.leerUltimoUsuario()) !== clave) await borrarDatosLocales();
    await sesionStorage.guardarUltimoUsuario(clave);
    const nueva: Sesion = {
      token: dto.token,
      usuarioId: dto.usuarioId,
      nombreCompleto: dto.nombreCompleto,
      rol: dto.rol,
      url,
      tokenRenovacion: dto.tokenRenovacion ?? undefined,
    };
    await sesionStorage.guardar(nueva);
    configurarConexion({ token: nueva.token });
    setAviso(null);
    fijar(nueva);
  };

  const salir = async () => {
    const tokenRenovacion = actual.current?.tokenRenovacion;
    // Avisa al servidor para que ese token de renovación deje de servir. Sin señal no se espera: el teléfono lo
    // borra igual y el token vence solo a los 30 días.
    if (tokenRenovacion) {
      void pedir<null>("/api/auth/salir", conJson("POST", { tokenRenovacion }), 5_000, { anonimo: true }).catch((e: unknown) =>
        registrarError("cerrar sesión en el servidor", e),
      );
    }
    await sesionStorage.borrar();
    configurarConexion({ token: null });
    setAviso(null);
    fijar(null);
    await borrarDatosLocales();
  };

  return (
    <AuthContext.Provider value={{ sesion, cargando, aviso, esAdmin: sesion?.rol === "ADMINISTRADOR", entrar, salir }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth(): Valor {
  const valor = useContext(AuthContext);
  if (!valor) throw new Error("useAuth necesita AuthProvider");
  return valor;
}
