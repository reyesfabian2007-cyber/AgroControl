-- Esquema COMPLETO que usa la aplicación (resultado de aplicar las migraciones Flyway V1 a V29).
-- Generado con: pg_dump --schema-only --no-owner --no-privileges -n agrocontrol
-- Solo referencia: el backend no lo ejecuta. Si cambia una migración, regenerarlo.

--
-- PostgreSQL database dump
--

\restrict 0KLsqLyFuSOJDpn6ID7XM5ILs2AceJVTZP9W0BWiTrln4uyL7oozrfMqQJbm54T

-- Dumped from database version 17.11 (Debian 17.11-1.pgdg13+2)
-- Dumped by pg_dump version 17.11 (Debian 17.11-1.pgdg13+2)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: agrocontrol; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA agrocontrol;


--
-- Name: almacen_principal(); Type: FUNCTION; Schema: agrocontrol; Owner: -
--

CREATE FUNCTION agrocontrol.almacen_principal() RETURNS bigint
    LANGUAGE sql STABLE
    AS $$ SELECT id_almacen FROM agrocontrol.almacen WHERE principal AND id_empresa = agrocontrol.empresa_actual() $$;


--
-- Name: anulacion_mismo_almacen(); Type: FUNCTION; Schema: agrocontrol; Owner: -
--

CREATE FUNCTION agrocontrol.anulacion_mismo_almacen() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.id_movimiento_anulado IS NOT NULL THEN
        SELECT id_almacen INTO NEW.id_almacen FROM agrocontrol.movimiento_insumo
        WHERE id_movimiento = NEW.id_movimiento_anulado;
    END IF;
    RETURN NEW;
END $$;


--
-- Name: empresa_actual(); Type: FUNCTION; Schema: agrocontrol; Owner: -
--

CREATE FUNCTION agrocontrol.empresa_actual() RETURNS integer
    LANGUAGE sql STABLE
    AS $$ SELECT coalesce(nullif(current_setting('app.empresa', true), '')::integer, 1) $$;


--
-- Name: plagas_por_zona(integer); Type: FUNCTION; Schema: agrocontrol; Owner: -
--

CREATE FUNCTION agrocontrol.plagas_por_zona(dias integer) RETURNS TABLE(latitud numeric, longitud numeric, tipo character varying, reportes bigint, empresas bigint)
    LANGUAGE sql STABLE SECURITY DEFINER
    SET search_path TO 'agrocontrol', 'pg_temp'
    AS $$
    SELECT round(p.latitud, 1) AS latitud, round(p.longitud, 1) AS longitud, i.tipo,
           count(*) AS reportes, count(DISTINCT i.id_empresa) AS empresas
    FROM agrocontrol.incidencia i JOIN agrocontrol.parcela p ON p.id_parcela = i.id_parcela
    WHERE p.latitud IS NOT NULL AND i.tipo IN ('PLAGA', 'ENFERMEDAD', 'MALEZA')
      AND i.fecha >= now() - make_interval(days => least(greatest(dias, 1), 90))
    GROUP BY 1, 2, 3
    HAVING count(DISTINCT i.id_empresa) >= 2
$$;


--
-- Name: verificar_misma_empresa(); Type: FUNCTION; Schema: agrocontrol; Owner: -
--

CREATE FUNCTION agrocontrol.verificar_misma_empresa() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'agrocontrol', 'pg_temp'
    AS $_$
DECLARE
    columna text := TG_ARGV[0];
    tabla   text := TG_ARGV[1];
    destino text := TG_ARGV[2];
    valor   text := to_jsonb(NEW) ->> columna;
    suya    integer;
BEGIN
    IF valor IS NULL THEN
        RETURN NEW;
    END IF;
    EXECUTE format('SELECT id_empresa FROM agrocontrol.%I WHERE %I::text = $1', tabla, destino) INTO suya USING valor;
    IF suya IS NOT NULL AND suya <> NEW.id_empresa THEN
        RAISE EXCEPTION 'El registro referido (%.%) no existe', tabla, destino USING ERRCODE = 'foreign_key_violation';
    END IF;
    RETURN NEW;
END $_$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: almacen; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.almacen (
    id_almacen bigint NOT NULL,
    nombre character varying(80) NOT NULL,
    tipo character varying(10) DEFAULT 'GALPON'::character varying NOT NULL,
    principal boolean DEFAULT false NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT almacen_tipo_check CHECK (((tipo)::text = ANY ((ARRAY['GALPON'::character varying, 'TANQUE'::character varying, 'CIUDAD'::character varying, 'OTRO'::character varying])::text[])))
);


--
-- Name: almacen_id_almacen_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.almacen_id_almacen_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: almacen_id_almacen_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.almacen_id_almacen_seq OWNED BY agrocontrol.almacen.id_almacen;


--
-- Name: asignacion_labor; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.asignacion_labor (
    id_asignacion integer NOT NULL,
    id_labor integer NOT NULL,
    id_usuario integer NOT NULL,
    asignado_en timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: asignacion_labor_id_asignacion_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.asignacion_labor_id_asignacion_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: asignacion_labor_id_asignacion_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.asignacion_labor_id_asignacion_seq OWNED BY agrocontrol.asignacion_labor.id_asignacion;


--
-- Name: auditoria; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.auditoria (
    id_auditoria integer NOT NULL,
    id_usuario integer,
    entidad character varying(60) NOT NULL,
    id_entidad integer NOT NULL,
    accion character varying(30) NOT NULL,
    detalle text,
    fecha timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: auditoria_id_auditoria_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.auditoria_id_auditoria_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: auditoria_id_auditoria_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.auditoria_id_auditoria_seq OWNED BY agrocontrol.auditoria.id_auditoria;


--
-- Name: aviso_enviado; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.aviso_enviado (
    clave character varying(120) NOT NULL,
    enviado_en timestamp without time zone DEFAULT now() NOT NULL
);


--
-- Name: bitacora_campo; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.bitacora_campo (
    id_bitacora integer NOT NULL,
    id_labor integer NOT NULL,
    id_usuario integer NOT NULL,
    observacion text NOT NULL,
    fecha timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: bitacora_campo_id_bitacora_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.bitacora_campo_id_bitacora_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: bitacora_campo_id_bitacora_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.bitacora_campo_id_bitacora_seq OWNED BY agrocontrol.bitacora_campo.id_bitacora;


--
-- Name: campana; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.campana (
    id_campana integer NOT NULL,
    id_parcela integer NOT NULL,
    id_cultivo integer NOT NULL,
    fecha_inicio date NOT NULL,
    fecha_fin date,
    estado character varying(20) DEFAULT 'PLANIFICADA'::character varying NOT NULL,
    motivo_cierre character varying(200),
    area_sembrada_ha numeric(10,2),
    variedad character varying(80),
    fecha_cosecha_estimada date,
    precio_venta_bs_t numeric(12,2),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT campana_area_sembrada_check CHECK ((area_sembrada_ha > (0)::numeric)),
    CONSTRAINT campana_check CHECK (((fecha_fin IS NULL) OR (fecha_fin >= fecha_inicio))),
    CONSTRAINT campana_cosecha_estimada_check CHECK ((fecha_cosecha_estimada >= fecha_inicio)),
    CONSTRAINT campana_estado_check CHECK (((estado)::text = ANY ((ARRAY['PLANIFICADA'::character varying, 'EN_CURSO'::character varying, 'FINALIZADA'::character varying, 'CANCELADA'::character varying, 'PERDIDA'::character varying])::text[]))),
    CONSTRAINT campana_precio_venta_check CHECK ((precio_venta_bs_t > (0)::numeric))
);


--
-- Name: campana_id_campana_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.campana_id_campana_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: campana_id_campana_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.campana_id_campana_seq OWNED BY agrocontrol.campana.id_campana;


--
-- Name: comentario; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.comentario (
    id_comentario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    id_usuario integer,
    tipo character varying(12) NOT NULL,
    texto character varying(1000) NOT NULL,
    pantalla character varying(120),
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    leido boolean DEFAULT false NOT NULL,
    CONSTRAINT comentario_tipo_check CHECK (((tipo)::text = ANY ((ARRAY['IDEA'::character varying, 'PROBLEMA'::character varying, 'ME_GUSTA'::character varying])::text[])))
);


--
-- Name: comentario_id_comentario_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.comentario_id_comentario_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: comentario_id_comentario_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.comentario_id_comentario_seq OWNED BY agrocontrol.comentario.id_comentario;


--
-- Name: config_sistema; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.config_sistema (
    clave character varying(60) NOT NULL,
    valor text NOT NULL
);


--
-- Name: consumo_labor; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.consumo_labor (
    id_consumo integer NOT NULL,
    id_labor integer NOT NULL,
    id_insumo integer NOT NULL,
    cantidad numeric(12,2) NOT NULL,
    fecha timestamp without time zone DEFAULT now() NOT NULL,
    anulado boolean DEFAULT false NOT NULL,
    motivo_anulacion character varying(200),
    anulado_por integer,
    anulado_en timestamp without time zone,
    clave_idempotencia character varying(64),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT consumo_labor_anulado_check CHECK (((NOT anulado) OR ((motivo_anulacion IS NOT NULL) AND (anulado_por IS NOT NULL) AND (anulado_en IS NOT NULL)))),
    CONSTRAINT consumo_labor_cantidad_check CHECK ((cantidad > (0)::numeric))
);


--
-- Name: consumo_labor_id_consumo_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.consumo_labor_id_consumo_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: consumo_labor_id_consumo_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.consumo_labor_id_consumo_seq OWNED BY agrocontrol.consumo_labor.id_consumo;


--
-- Name: contratista; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.contratista (
    id_contratista bigint NOT NULL,
    nombre character varying(120) NOT NULL,
    telefono character varying(30),
    servicio character varying(120),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: contratista_id_contratista_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.contratista_id_contratista_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: contratista_id_contratista_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.contratista_id_contratista_seq OWNED BY agrocontrol.contratista.id_contratista;


--
-- Name: cosecha; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.cosecha (
    id_cosecha integer NOT NULL,
    id_campana integer NOT NULL,
    cantidad numeric(12,2) NOT NULL,
    unidad_medida character varying(20) NOT NULL,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    id_usuario integer NOT NULL,
    anulado boolean DEFAULT false NOT NULL,
    motivo_anulacion character varying(200),
    anulado_por integer,
    anulado_en timestamp without time zone,
    humedad_pct numeric(5,2),
    impurezas_pct numeric(5,2),
    numero_boleta character varying(30),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT cosecha_anulado_check CHECK (((NOT anulado) OR ((motivo_anulacion IS NOT NULL) AND (anulado_por IS NOT NULL) AND (anulado_en IS NOT NULL)))),
    CONSTRAINT cosecha_cantidad_check CHECK ((cantidad > (0)::numeric)),
    CONSTRAINT cosecha_humedad_check CHECK (((humedad_pct >= (0)::numeric) AND (humedad_pct <= (100)::numeric))),
    CONSTRAINT cosecha_impurezas_check CHECK (((impurezas_pct >= (0)::numeric) AND (impurezas_pct <= (100)::numeric))),
    CONSTRAINT cosecha_unidad_check CHECK (((unidad_medida)::text = ANY ((ARRAY['t'::character varying, 'kg'::character varying, 'qq'::character varying])::text[])))
);


--
-- Name: cosecha_id_cosecha_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.cosecha_id_cosecha_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cosecha_id_cosecha_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.cosecha_id_cosecha_seq OWNED BY agrocontrol.cosecha.id_cosecha;


--
-- Name: cuenta_por_pagar; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.cuenta_por_pagar (
    id_cuenta bigint NOT NULL,
    proveedor character varying(120) NOT NULL,
    concepto character varying(150) NOT NULL,
    monto_bs numeric(14,2) NOT NULL,
    pagado_bs numeric(14,2) DEFAULT 0 NOT NULL,
    vence date NOT NULL,
    id_movimiento integer,
    creada_en timestamp without time zone DEFAULT now() NOT NULL,
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT cuenta_pagado_check CHECK ((pagado_bs <= monto_bs)),
    CONSTRAINT cuenta_por_pagar_monto_bs_check CHECK ((monto_bs > (0)::numeric)),
    CONSTRAINT cuenta_por_pagar_pagado_bs_check CHECK ((pagado_bs >= (0)::numeric))
);


--
-- Name: cuenta_por_pagar_id_cuenta_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.cuenta_por_pagar_id_cuenta_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cuenta_por_pagar_id_cuenta_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.cuenta_por_pagar_id_cuenta_seq OWNED BY agrocontrol.cuenta_por_pagar.id_cuenta;


--
-- Name: cultivo; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.cultivo (
    id_cultivo integer NOT NULL,
    nombre character varying(80) NOT NULL,
    ciclo_dias integer,
    humedad_estandar_pct numeric(5,2),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT cultivo_ciclo_dias_check CHECK ((ciclo_dias > 0)),
    CONSTRAINT cultivo_humedad_estandar_check CHECK (((humedad_estandar_pct >= (0)::numeric) AND (humedad_estandar_pct < (100)::numeric)))
);


--
-- Name: cultivo_id_cultivo_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.cultivo_id_cultivo_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: cultivo_id_cultivo_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.cultivo_id_cultivo_seq OWNED BY agrocontrol.cultivo.id_cultivo;


--
-- Name: empresa; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.empresa (
    id_empresa integer NOT NULL,
    nombre character varying(120) NOT NULL,
    creada_en timestamp without time zone DEFAULT now() NOT NULL,
    prueba_hasta date,
    activa boolean DEFAULT true NOT NULL,
    plan character varying(20) DEFAULT 'PRUEBA'::character varying NOT NULL,
    hectareas_contratadas numeric(10,2),
    notas_operador character varying(500),
    CONSTRAINT empresa_plan_check CHECK (((plan)::text = ANY ((ARRAY['PRUEBA'::character varying, 'BASICO'::character varying, 'PRO'::character varying, 'COOPERATIVA'::character varying, 'DEMO'::character varying])::text[])))
);


--
-- Name: empresa_id_empresa_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.empresa_id_empresa_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: empresa_id_empresa_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.empresa_id_empresa_seq OWNED BY agrocontrol.empresa.id_empresa;


--
-- Name: envio_idempotente; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.envio_idempotente (
    clave character varying(80) NOT NULL,
    metodo character varying(8) NOT NULL,
    ruta character varying(300) NOT NULL,
    estado_http integer,
    respuesta text,
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: gasto_campana; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.gasto_campana (
    id_gasto bigint NOT NULL,
    id_campana integer NOT NULL,
    categoria character varying(20) NOT NULL,
    concepto character varying(120) NOT NULL,
    monto_bs numeric(14,2) NOT NULL,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    id_usuario integer NOT NULL,
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT gasto_campana_categoria_check CHECK (((categoria)::text = ANY ((ARRAY['MAQUINARIA'::character varying, 'CONTRATISTA'::character varying, 'MANO_DE_OBRA'::character varying, 'FLETE'::character varying, 'ARRIENDO'::character varying, 'SEGURO'::character varying, 'ASESORIA'::character varying, 'OTRO'::character varying])::text[]))),
    CONSTRAINT gasto_campana_monto_bs_check CHECK ((monto_bs > (0)::numeric))
);


--
-- Name: gasto_campana_id_gasto_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.gasto_campana_id_gasto_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: gasto_campana_id_gasto_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.gasto_campana_id_gasto_seq OWNED BY agrocontrol.gasto_campana.id_gasto;


--
-- Name: incidencia; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.incidencia (
    id_incidencia integer NOT NULL,
    id_parcela integer,
    id_campana integer,
    id_labor integer,
    descripcion text NOT NULL,
    id_usuario integer NOT NULL,
    fecha timestamp without time zone DEFAULT now() NOT NULL,
    estado character varying(20) DEFAULT 'ABIERTA'::character varying NOT NULL,
    resolucion text,
    resuelta_en timestamp without time zone,
    motivo_anulacion character varying(200),
    anulado_por integer,
    anulado_en timestamp without time zone,
    tipo character varying(20) DEFAULT 'OTRO'::character varying NOT NULL,
    gravedad character varying(10) DEFAULT 'MEDIA'::character varying NOT NULL,
    id_responsable bigint,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT incidencia_anulada_check CHECK ((((estado)::text <> 'ANULADA'::text) OR ((motivo_anulacion IS NOT NULL) AND (anulado_por IS NOT NULL) AND (anulado_en IS NOT NULL)))),
    CONSTRAINT incidencia_estado_check CHECK (((estado)::text = ANY ((ARRAY['ABIERTA'::character varying, 'EN_ATENCION'::character varying, 'RESUELTA'::character varying, 'ANULADA'::character varying])::text[]))),
    CONSTRAINT incidencia_gravedad_check CHECK (((gravedad)::text = ANY ((ARRAY['BAJA'::character varying, 'MEDIA'::character varying, 'ALTA'::character varying])::text[]))),
    CONSTRAINT incidencia_resuelta_check CHECK ((((estado)::text <> 'RESUELTA'::text) OR ((resolucion IS NOT NULL) AND (resuelta_en IS NOT NULL)))),
    CONSTRAINT incidencia_tipo_check CHECK (((tipo)::text = ANY ((ARRAY['PLAGA'::character varying, 'ENFERMEDAD'::character varying, 'MALEZA'::character varying, 'CLIMA'::character varying, 'MAQUINARIA'::character varying, 'RIEGO'::character varying, 'OTRO'::character varying])::text[])))
);


--
-- Name: incidencia_foto; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.incidencia_foto (
    id_foto bigint NOT NULL,
    id_incidencia bigint NOT NULL,
    tipo_contenido character varying(20) NOT NULL,
    tamano integer NOT NULL,
    datos bytea NOT NULL,
    id_usuario bigint NOT NULL,
    fecha timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    latitud numeric(9,6),
    longitud numeric(9,6),
    CONSTRAINT incidencia_foto_latitud_check CHECK (((latitud >= ('-90'::integer)::numeric) AND (latitud <= (90)::numeric))),
    CONSTRAINT incidencia_foto_longitud_check CHECK (((longitud >= ('-180'::integer)::numeric) AND (longitud <= (180)::numeric)))
);


--
-- Name: incidencia_foto_id_foto_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.incidencia_foto ALTER COLUMN id_foto ADD GENERATED BY DEFAULT AS IDENTITY (
    SEQUENCE NAME agrocontrol.incidencia_foto_id_foto_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: incidencia_id_incidencia_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.incidencia_id_incidencia_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: incidencia_id_incidencia_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.incidencia_id_incidencia_seq OWNED BY agrocontrol.incidencia.id_incidencia;


--
-- Name: insumo; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.insumo (
    id_insumo integer NOT NULL,
    nombre character varying(100) NOT NULL,
    unidad_medida character varying(20) NOT NULL,
    stock_actual numeric(12,2) DEFAULT 0 NOT NULL,
    categoria character varying(20) DEFAULT 'OTRO'::character varying NOT NULL,
    stock_minimo numeric(12,2) DEFAULT 0 NOT NULL,
    codigo character varying(40),
    marca character varying(60),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    principio_activo character varying(120),
    carencia_dias integer,
    CONSTRAINT insumo_carencia_dias_check CHECK (((carencia_dias >= 0) AND (carencia_dias <= 365))),
    CONSTRAINT insumo_categoria_check CHECK (((categoria)::text = ANY ((ARRAY['SEMILLA'::character varying, 'FERTILIZANTE'::character varying, 'AGROQUIMICO'::character varying, 'COMBUSTIBLE'::character varying, 'LUBRICANTE'::character varying, 'REPUESTO'::character varying, 'OTRO'::character varying])::text[]))),
    CONSTRAINT insumo_stock_actual_check CHECK ((stock_actual >= (0)::numeric)),
    CONSTRAINT insumo_stock_minimo_check CHECK ((stock_minimo >= (0)::numeric))
);


--
-- Name: insumo_equivalencia; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.insumo_equivalencia (
    id_insumo bigint NOT NULL,
    id_equivalente bigint NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT insumo_equivalencia_orden_check CHECK ((id_insumo < id_equivalente))
);


--
-- Name: insumo_id_insumo_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.insumo_id_insumo_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: insumo_id_insumo_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.insumo_id_insumo_seq OWNED BY agrocontrol.insumo.id_insumo;


--
-- Name: jornal; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.jornal (
    id_jornal bigint NOT NULL,
    id_trabajador bigint NOT NULL,
    id_campana integer,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    dias numeric(5,2) NOT NULL,
    tarea character varying(120),
    monto_bs numeric(12,2) NOT NULL,
    pagado boolean DEFAULT false NOT NULL,
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT jornal_dias_check CHECK ((dias > (0)::numeric)),
    CONSTRAINT jornal_monto_bs_check CHECK ((monto_bs >= (0)::numeric))
);


--
-- Name: jornal_id_jornal_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.jornal_id_jornal_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: jornal_id_jornal_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.jornal_id_jornal_seq OWNED BY agrocontrol.jornal.id_jornal;


--
-- Name: labor; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.labor (
    id_labor integer NOT NULL,
    id_campana integer NOT NULL,
    id_parcela integer NOT NULL,
    tipo character varying(60) NOT NULL,
    fecha_plan date NOT NULL,
    fecha_ejecucion date,
    estado character varying(20) DEFAULT 'PLANIFICADA'::character varying NOT NULL,
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    motivo_cancelacion character varying(200),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT labor_estado_check CHECK (((estado)::text = ANY ((ARRAY['PLANIFICADA'::character varying, 'ASIGNADA'::character varying, 'EN_CURSO'::character varying, 'EJECUTADA'::character varying, 'CANCELADA'::character varying])::text[])))
);


--
-- Name: labor_id_labor_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.labor_id_labor_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: labor_id_labor_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.labor_id_labor_seq OWNED BY agrocontrol.labor.id_labor;


--
-- Name: lote_insumo; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.lote_insumo (
    id_lote bigint NOT NULL,
    id_insumo integer NOT NULL,
    id_almacen bigint,
    codigo character varying(40),
    vencimiento date NOT NULL,
    cantidad numeric(12,2) NOT NULL,
    id_movimiento integer,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT lote_insumo_cantidad_check CHECK ((cantidad > (0)::numeric))
);


--
-- Name: lote_insumo_id_lote_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.lote_insumo_id_lote_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: lote_insumo_id_lote_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.lote_insumo_id_lote_seq OWNED BY agrocontrol.lote_insumo.id_lote;


--
-- Name: lote_origen; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.lote_origen (
    id_lote_origen bigint NOT NULL,
    token character varying(32) NOT NULL,
    codigo character varying(30) NOT NULL,
    id_campana integer NOT NULL,
    toneladas numeric(12,3),
    destino character varying(120),
    mostrar_empresa boolean DEFAULT true NOT NULL,
    mostrar_ubicacion boolean DEFAULT true NOT NULL,
    huella character(64) NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    visitas integer DEFAULT 0 NOT NULL,
    ultima_visita timestamp without time zone,
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT lote_origen_token_check CHECK (((token)::text ~ '^[A-Za-z0-9_-]{16,32}$'::text)),
    CONSTRAINT lote_origen_toneladas_check CHECK ((toneladas > (0)::numeric))
);


--
-- Name: lote_origen_id_lote_origen_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.lote_origen_id_lote_origen_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: lote_origen_id_lote_origen_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.lote_origen_id_lote_origen_seq OWNED BY agrocontrol.lote_origen.id_lote_origen;


--
-- Name: movimiento_insumo; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.movimiento_insumo (
    id_movimiento integer NOT NULL,
    id_insumo integer NOT NULL,
    tipo character varying(10) NOT NULL,
    cantidad numeric(12,2) NOT NULL,
    motivo character varying(150),
    id_usuario integer NOT NULL,
    fecha timestamp without time zone DEFAULT now() NOT NULL,
    anulado boolean DEFAULT false NOT NULL,
    motivo_anulacion character varying(200),
    anulado_por integer,
    anulado_en timestamp without time zone,
    origen character varying(10) DEFAULT 'MANUAL'::character varying NOT NULL,
    id_consumo integer,
    id_movimiento_anulado integer,
    proveedor character varying(120),
    numero_factura character varying(40),
    precio_unitario_bs numeric(14,4),
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    id_almacen bigint DEFAULT agrocontrol.almacen_principal(),
    CONSTRAINT movimiento_insumo_anulado_check CHECK (((NOT anulado) OR ((motivo_anulacion IS NOT NULL) AND (anulado_por IS NOT NULL) AND (anulado_en IS NOT NULL)))),
    CONSTRAINT movimiento_insumo_cantidad_check CHECK ((cantidad > (0)::numeric)),
    CONSTRAINT movimiento_insumo_origen_check CHECK (((origen)::text = ANY ((ARRAY['MANUAL'::character varying, 'CONSUMO'::character varying, 'ANULACION'::character varying, 'AJUSTE'::character varying, 'TRASPASO'::character varying])::text[]))),
    CONSTRAINT movimiento_insumo_tipo_check CHECK (((tipo)::text = ANY (ARRAY[('ENTRADA'::character varying)::text, ('SALIDA'::character varying)::text]))),
    CONSTRAINT movimiento_precio_check CHECK ((precio_unitario_bs >= (0)::numeric))
);


--
-- Name: lote_vigente; Type: VIEW; Schema: agrocontrol; Owner: -
--

CREATE VIEW agrocontrol.lote_vigente WITH (security_invoker='true') AS
 WITH stock AS (
         SELECT movimiento_insumo.id_insumo,
            movimiento_insumo.id_almacen,
            sum(
                CASE movimiento_insumo.tipo
                    WHEN 'ENTRADA'::text THEN movimiento_insumo.cantidad
                    ELSE (- movimiento_insumo.cantidad)
                END) AS cantidad
           FROM agrocontrol.movimiento_insumo
          GROUP BY movimiento_insumo.id_insumo, movimiento_insumo.id_almacen
        ), lotes AS (
         SELECT l.id_lote,
            l.id_insumo,
            l.id_almacen,
            l.codigo,
            l.vencimiento,
            l.cantidad,
            l.id_movimiento,
            l.id_empresa,
            COALESCE(sum(l.cantidad) OVER (PARTITION BY l.id_insumo, l.id_almacen ORDER BY l.vencimiento DESC, l.id_lote DESC ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), (0)::numeric) AS posteriores
           FROM agrocontrol.lote_insumo l
        )
 SELECT lotes.id_lote,
    lotes.id_insumo,
    lotes.id_almacen,
    lotes.codigo,
    lotes.vencimiento,
    lotes.id_empresa,
    lotes.cantidad AS cantidad_inicial,
    LEAST(lotes.cantidad, GREATEST((0)::numeric, (COALESCE(s.cantidad, (0)::numeric) - lotes.posteriores))) AS queda
   FROM (lotes
     LEFT JOIN stock s ON (((s.id_insumo = lotes.id_insumo) AND (NOT (s.id_almacen IS DISTINCT FROM lotes.id_almacen)))));


--
-- Name: mantenimiento; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.mantenimiento (
    id_mantenimiento bigint NOT NULL,
    id_maquina bigint NOT NULL,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    horometro numeric(10,1) NOT NULL,
    tipo character varying(12) NOT NULL,
    descripcion character varying(200) NOT NULL,
    costo_bs numeric(12,2),
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT mantenimiento_costo_bs_check CHECK ((costo_bs >= (0)::numeric)),
    CONSTRAINT mantenimiento_horometro_check CHECK ((horometro >= (0)::numeric)),
    CONSTRAINT mantenimiento_tipo_check CHECK (((tipo)::text = ANY ((ARRAY['PREVENTIVO'::character varying, 'CORRECTIVO'::character varying])::text[])))
);


--
-- Name: mantenimiento_id_mantenimiento_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.mantenimiento_id_mantenimiento_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: mantenimiento_id_mantenimiento_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.mantenimiento_id_mantenimiento_seq OWNED BY agrocontrol.mantenimiento.id_mantenimiento;


--
-- Name: maquina; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.maquina (
    id_maquina bigint NOT NULL,
    nombre character varying(80) NOT NULL,
    tipo character varying(20) NOT NULL,
    marca character varying(60),
    modelo character varying(60),
    anio integer,
    horometro numeric(10,1) DEFAULT 0 NOT NULL,
    costo_hora_bs numeric(12,2),
    intervalo_mant_horas numeric(8,1) DEFAULT 250 NOT NULL,
    ultimo_mant_horas numeric(10,1) DEFAULT 0 NOT NULL,
    activa boolean DEFAULT true NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT maquina_anio_check CHECK (((anio >= 1950) AND (anio <= 2100))),
    CONSTRAINT maquina_costo_hora_bs_check CHECK ((costo_hora_bs >= (0)::numeric)),
    CONSTRAINT maquina_horometro_check CHECK ((horometro >= (0)::numeric)),
    CONSTRAINT maquina_intervalo_mant_horas_check CHECK ((intervalo_mant_horas > (0)::numeric)),
    CONSTRAINT maquina_tipo_check CHECK (((tipo)::text = ANY ((ARRAY['TRACTOR'::character varying, 'COSECHADORA'::character varying, 'PULVERIZADORA'::character varying, 'SEMBRADORA'::character varying, 'CAMION'::character varying, 'CAMIONETA'::character varying, 'OTRO'::character varying])::text[])))
);


--
-- Name: maquina_id_maquina_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.maquina_id_maquina_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: maquina_id_maquina_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.maquina_id_maquina_seq OWNED BY agrocontrol.maquina.id_maquina;


--
-- Name: movimiento_insumo_id_movimiento_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.movimiento_insumo_id_movimiento_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: movimiento_insumo_id_movimiento_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.movimiento_insumo_id_movimiento_seq OWNED BY agrocontrol.movimiento_insumo.id_movimiento;


--
-- Name: orden_trabajo; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.orden_trabajo (
    id_labor integer NOT NULL,
    id_receta bigint,
    hectareas numeric(10,2),
    instrucciones character varying(1000),
    firma text,
    firmado_por character varying(100),
    receta_aplicada boolean DEFAULT false NOT NULL,
    cerrada_en timestamp without time zone,
    id_usuario_cierre integer,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT orden_trabajo_firma_check CHECK ((length(firma) <= 300000)),
    CONSTRAINT orden_trabajo_hectareas_check CHECK ((hectareas > (0)::numeric))
);


--
-- Name: parcela; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.parcela (
    id_parcela integer NOT NULL,
    id_predio integer NOT NULL,
    codigo character varying(30) NOT NULL,
    area_ha numeric(10,2),
    estado character varying(20) DEFAULT 'DISPONIBLE'::character varying NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    latitud numeric(9,6),
    longitud numeric(9,6),
    contorno text,
    version bigint DEFAULT 0 NOT NULL,
    CONSTRAINT parcela_area_ha_check CHECK ((area_ha > (0)::numeric)),
    CONSTRAINT parcela_contorno_check CHECK ((length(contorno) <= 200000)),
    CONSTRAINT parcela_estado_check CHECK (((estado)::text = ANY ((ARRAY['DISPONIBLE'::character varying, 'EN_PRODUCCION'::character varying, 'EN_DESCANSO'::character varying])::text[]))),
    CONSTRAINT parcela_latitud_check CHECK (((latitud >= ('-90'::integer)::numeric) AND (latitud <= (90)::numeric))),
    CONSTRAINT parcela_longitud_check CHECK (((longitud >= ('-180'::integer)::numeric) AND (longitud <= (180)::numeric)))
);


--
-- Name: parcela_id_parcela_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.parcela_id_parcela_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: parcela_id_parcela_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.parcela_id_parcela_seq OWNED BY agrocontrol.parcela.id_parcela;


--
-- Name: predio; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.predio (
    id_predio integer NOT NULL,
    nombre character varying(100) NOT NULL,
    ubicacion character varying(200),
    area_ha numeric(10,2),
    activo boolean DEFAULT true NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    version bigint DEFAULT 0 NOT NULL,
    CONSTRAINT predio_area_ha_check CHECK ((area_ha > (0)::numeric))
);


--
-- Name: predio_id_predio_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.predio_id_predio_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: predio_id_predio_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.predio_id_predio_seq OWNED BY agrocontrol.predio.id_predio;


--
-- Name: presupuesto_campana; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.presupuesto_campana (
    id_campana integer NOT NULL,
    rubro character varying(20) NOT NULL,
    monto_bs numeric(14,2) NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT presupuesto_campana_monto_bs_check CHECK ((monto_bs >= (0)::numeric)),
    CONSTRAINT presupuesto_campana_rubro_check CHECK (((rubro)::text = ANY ((ARRAY['INSUMOS'::character varying, 'MAQUINARIA'::character varying, 'MANO_DE_OBRA'::character varying, 'CONTRATISTA'::character varying, 'ARRIENDO'::character varying, 'FLETE'::character varying, 'OTROS'::character varying])::text[])))
);


--
-- Name: receta; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.receta (
    id_receta bigint NOT NULL,
    nombre character varying(100) NOT NULL,
    tipo_labor character varying(60),
    id_cultivo integer,
    notas character varying(300),
    activa boolean DEFAULT true NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: receta_id_receta_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.receta_id_receta_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: receta_id_receta_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.receta_id_receta_seq OWNED BY agrocontrol.receta.id_receta;


--
-- Name: receta_item; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.receta_item (
    id_receta bigint NOT NULL,
    id_insumo integer NOT NULL,
    dosis_por_ha numeric(12,4) NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT receta_item_dosis_por_ha_check CHECK ((dosis_por_ha > (0)::numeric))
);


--
-- Name: rol; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.rol (
    id_rol integer NOT NULL,
    nombre character varying(50) NOT NULL,
    descripcion character varying(200)
);


--
-- Name: rol_id_rol_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.rol_id_rol_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: rol_id_rol_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.rol_id_rol_seq OWNED BY agrocontrol.rol.id_rol;


--
-- Name: servicio_contratista; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.servicio_contratista (
    id_servicio bigint NOT NULL,
    id_contratista bigint NOT NULL,
    id_campana integer,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    descripcion character varying(150) NOT NULL,
    hectareas numeric(10,2),
    monto_bs numeric(14,2) NOT NULL,
    pagado_bs numeric(14,2) DEFAULT 0 NOT NULL,
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT servicio_contratista_hectareas_check CHECK ((hectareas > (0)::numeric)),
    CONSTRAINT servicio_contratista_monto_bs_check CHECK ((monto_bs > (0)::numeric)),
    CONSTRAINT servicio_contratista_pagado_bs_check CHECK ((pagado_bs >= (0)::numeric)),
    CONSTRAINT servicio_pagado_check CHECK ((pagado_bs <= monto_bs))
);


--
-- Name: servicio_contratista_id_servicio_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.servicio_contratista_id_servicio_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: servicio_contratista_id_servicio_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.servicio_contratista_id_servicio_seq OWNED BY agrocontrol.servicio_contratista.id_servicio;


--
-- Name: suscripcion_push; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.suscripcion_push (
    endpoint character varying(600) NOT NULL,
    p256dh character varying(200) NOT NULL,
    auth character varying(100) NOT NULL,
    id_usuario integer NOT NULL,
    creada_en timestamp without time zone DEFAULT now() NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL
);


--
-- Name: tipo_cambio; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.tipo_cambio (
    fecha date NOT NULL,
    bs_por_usd numeric(10,4) NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT tipo_cambio_bs_por_usd_check CHECK ((bs_por_usd > (0)::numeric))
);


--
-- Name: token_renovacion; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.token_renovacion (
    id_token bigint NOT NULL,
    hash character(64) NOT NULL,
    familia uuid NOT NULL,
    id_usuario integer NOT NULL,
    version_token integer NOT NULL,
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    vence_en timestamp without time zone NOT NULL,
    usado_en timestamp without time zone,
    revocado_en timestamp without time zone,
    id_empresa integer NOT NULL
);


--
-- Name: token_renovacion_id_token_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.token_renovacion_id_token_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: token_renovacion_id_token_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.token_renovacion_id_token_seq OWNED BY agrocontrol.token_renovacion.id_token;


--
-- Name: trabajador; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.trabajador (
    id_trabajador bigint NOT NULL,
    nombre character varying(100) NOT NULL,
    ci character varying(20),
    telefono character varying(30),
    tarifa_dia_bs numeric(10,2) NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT trabajador_tarifa_dia_bs_check CHECK ((tarifa_dia_bs >= (0)::numeric))
);


--
-- Name: trabajador_id_trabajador_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.trabajador_id_trabajador_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: trabajador_id_trabajador_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.trabajador_id_trabajador_seq OWNED BY agrocontrol.trabajador.id_trabajador;


--
-- Name: uso_maquina; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.uso_maquina (
    id_uso bigint NOT NULL,
    id_maquina bigint NOT NULL,
    id_campana integer,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    horas numeric(8,1) NOT NULL,
    hectareas numeric(10,2),
    diesel_l numeric(10,2),
    id_movimiento integer,
    tarea character varying(120),
    operador character varying(100),
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT uso_maquina_diesel_l_check CHECK ((diesel_l > (0)::numeric)),
    CONSTRAINT uso_maquina_hectareas_check CHECK ((hectareas > (0)::numeric)),
    CONSTRAINT uso_maquina_horas_check CHECK ((horas > (0)::numeric))
);


--
-- Name: uso_maquina_id_uso_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.uso_maquina_id_uso_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: uso_maquina_id_uso_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.uso_maquina_id_uso_seq OWNED BY agrocontrol.uso_maquina.id_uso;


--
-- Name: uso_pantalla; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.uso_pantalla (
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    id_usuario integer NOT NULL,
    seccion character varying(40) NOT NULL,
    dia date DEFAULT CURRENT_DATE NOT NULL,
    visitas integer DEFAULT 1 NOT NULL
);


--
-- Name: usuario; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.usuario (
    id_usuario integer NOT NULL,
    nombre character varying(100) NOT NULL,
    email character varying(150) NOT NULL,
    password_hash character varying(255) NOT NULL,
    id_rol integer NOT NULL,
    activo boolean DEFAULT true NOT NULL,
    creado_en timestamp without time zone DEFAULT now() NOT NULL,
    token_version integer DEFAULT 0 NOT NULL,
    debe_cambiar_password boolean DEFAULT false NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    totp_secreto character varying(64),
    totp_activo boolean DEFAULT false NOT NULL,
    totp_ultimo_paso bigint
);


--
-- Name: usuario_id_usuario_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.usuario_id_usuario_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: usuario_id_usuario_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.usuario_id_usuario_seq OWNED BY agrocontrol.usuario.id_usuario;


--
-- Name: venta_grano; Type: TABLE; Schema: agrocontrol; Owner: -
--

CREATE TABLE agrocontrol.venta_grano (
    id_venta bigint NOT NULL,
    id_campana integer NOT NULL,
    comprador character varying(120) NOT NULL,
    fecha date DEFAULT CURRENT_DATE NOT NULL,
    toneladas numeric(12,3) NOT NULL,
    precio_bs_t numeric(12,2) NOT NULL,
    descuentos_bs numeric(14,2) DEFAULT 0 NOT NULL,
    documento character varying(40),
    cobrado boolean DEFAULT false NOT NULL,
    id_usuario integer NOT NULL,
    id_empresa integer DEFAULT agrocontrol.empresa_actual() NOT NULL,
    CONSTRAINT venta_grano_descuentos_bs_check CHECK ((descuentos_bs >= (0)::numeric)),
    CONSTRAINT venta_grano_precio_bs_t_check CHECK ((precio_bs_t > (0)::numeric)),
    CONSTRAINT venta_grano_toneladas_check CHECK ((toneladas > (0)::numeric))
);


--
-- Name: venta_grano_id_venta_seq; Type: SEQUENCE; Schema: agrocontrol; Owner: -
--

CREATE SEQUENCE agrocontrol.venta_grano_id_venta_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: venta_grano_id_venta_seq; Type: SEQUENCE OWNED BY; Schema: agrocontrol; Owner: -
--

ALTER SEQUENCE agrocontrol.venta_grano_id_venta_seq OWNED BY agrocontrol.venta_grano.id_venta;


--
-- Name: almacen id_almacen; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.almacen ALTER COLUMN id_almacen SET DEFAULT nextval('agrocontrol.almacen_id_almacen_seq'::regclass);


--
-- Name: asignacion_labor id_asignacion; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.asignacion_labor ALTER COLUMN id_asignacion SET DEFAULT nextval('agrocontrol.asignacion_labor_id_asignacion_seq'::regclass);


--
-- Name: auditoria id_auditoria; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.auditoria ALTER COLUMN id_auditoria SET DEFAULT nextval('agrocontrol.auditoria_id_auditoria_seq'::regclass);


--
-- Name: bitacora_campo id_bitacora; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.bitacora_campo ALTER COLUMN id_bitacora SET DEFAULT nextval('agrocontrol.bitacora_campo_id_bitacora_seq'::regclass);


--
-- Name: campana id_campana; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.campana ALTER COLUMN id_campana SET DEFAULT nextval('agrocontrol.campana_id_campana_seq'::regclass);


--
-- Name: comentario id_comentario; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.comentario ALTER COLUMN id_comentario SET DEFAULT nextval('agrocontrol.comentario_id_comentario_seq'::regclass);


--
-- Name: consumo_labor id_consumo; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.consumo_labor ALTER COLUMN id_consumo SET DEFAULT nextval('agrocontrol.consumo_labor_id_consumo_seq'::regclass);


--
-- Name: contratista id_contratista; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.contratista ALTER COLUMN id_contratista SET DEFAULT nextval('agrocontrol.contratista_id_contratista_seq'::regclass);


--
-- Name: cosecha id_cosecha; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cosecha ALTER COLUMN id_cosecha SET DEFAULT nextval('agrocontrol.cosecha_id_cosecha_seq'::regclass);


--
-- Name: cuenta_por_pagar id_cuenta; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cuenta_por_pagar ALTER COLUMN id_cuenta SET DEFAULT nextval('agrocontrol.cuenta_por_pagar_id_cuenta_seq'::regclass);


--
-- Name: cultivo id_cultivo; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cultivo ALTER COLUMN id_cultivo SET DEFAULT nextval('agrocontrol.cultivo_id_cultivo_seq'::regclass);


--
-- Name: empresa id_empresa; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.empresa ALTER COLUMN id_empresa SET DEFAULT nextval('agrocontrol.empresa_id_empresa_seq'::regclass);


--
-- Name: gasto_campana id_gasto; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.gasto_campana ALTER COLUMN id_gasto SET DEFAULT nextval('agrocontrol.gasto_campana_id_gasto_seq'::regclass);


--
-- Name: incidencia id_incidencia; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia ALTER COLUMN id_incidencia SET DEFAULT nextval('agrocontrol.incidencia_id_incidencia_seq'::regclass);


--
-- Name: insumo id_insumo; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo ALTER COLUMN id_insumo SET DEFAULT nextval('agrocontrol.insumo_id_insumo_seq'::regclass);


--
-- Name: jornal id_jornal; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.jornal ALTER COLUMN id_jornal SET DEFAULT nextval('agrocontrol.jornal_id_jornal_seq'::regclass);


--
-- Name: labor id_labor; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.labor ALTER COLUMN id_labor SET DEFAULT nextval('agrocontrol.labor_id_labor_seq'::regclass);


--
-- Name: lote_insumo id_lote; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_insumo ALTER COLUMN id_lote SET DEFAULT nextval('agrocontrol.lote_insumo_id_lote_seq'::regclass);


--
-- Name: lote_origen id_lote_origen; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen ALTER COLUMN id_lote_origen SET DEFAULT nextval('agrocontrol.lote_origen_id_lote_origen_seq'::regclass);


--
-- Name: mantenimiento id_mantenimiento; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.mantenimiento ALTER COLUMN id_mantenimiento SET DEFAULT nextval('agrocontrol.mantenimiento_id_mantenimiento_seq'::regclass);


--
-- Name: maquina id_maquina; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.maquina ALTER COLUMN id_maquina SET DEFAULT nextval('agrocontrol.maquina_id_maquina_seq'::regclass);


--
-- Name: movimiento_insumo id_movimiento; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo ALTER COLUMN id_movimiento SET DEFAULT nextval('agrocontrol.movimiento_insumo_id_movimiento_seq'::regclass);


--
-- Name: parcela id_parcela; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.parcela ALTER COLUMN id_parcela SET DEFAULT nextval('agrocontrol.parcela_id_parcela_seq'::regclass);


--
-- Name: predio id_predio; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.predio ALTER COLUMN id_predio SET DEFAULT nextval('agrocontrol.predio_id_predio_seq'::regclass);


--
-- Name: receta id_receta; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta ALTER COLUMN id_receta SET DEFAULT nextval('agrocontrol.receta_id_receta_seq'::regclass);


--
-- Name: rol id_rol; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.rol ALTER COLUMN id_rol SET DEFAULT nextval('agrocontrol.rol_id_rol_seq'::regclass);


--
-- Name: servicio_contratista id_servicio; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.servicio_contratista ALTER COLUMN id_servicio SET DEFAULT nextval('agrocontrol.servicio_contratista_id_servicio_seq'::regclass);


--
-- Name: token_renovacion id_token; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.token_renovacion ALTER COLUMN id_token SET DEFAULT nextval('agrocontrol.token_renovacion_id_token_seq'::regclass);


--
-- Name: trabajador id_trabajador; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.trabajador ALTER COLUMN id_trabajador SET DEFAULT nextval('agrocontrol.trabajador_id_trabajador_seq'::regclass);


--
-- Name: uso_maquina id_uso; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina ALTER COLUMN id_uso SET DEFAULT nextval('agrocontrol.uso_maquina_id_uso_seq'::regclass);


--
-- Name: usuario id_usuario; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.usuario ALTER COLUMN id_usuario SET DEFAULT nextval('agrocontrol.usuario_id_usuario_seq'::regclass);


--
-- Name: venta_grano id_venta; Type: DEFAULT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.venta_grano ALTER COLUMN id_venta SET DEFAULT nextval('agrocontrol.venta_grano_id_venta_seq'::regclass);


--
-- Name: almacen almacen_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.almacen
    ADD CONSTRAINT almacen_pkey PRIMARY KEY (id_almacen);


--
-- Name: asignacion_labor asignacion_labor_id_labor_id_usuario_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.asignacion_labor
    ADD CONSTRAINT asignacion_labor_id_labor_id_usuario_key UNIQUE (id_labor, id_usuario);


--
-- Name: asignacion_labor asignacion_labor_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.asignacion_labor
    ADD CONSTRAINT asignacion_labor_pkey PRIMARY KEY (id_asignacion);


--
-- Name: auditoria auditoria_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.auditoria
    ADD CONSTRAINT auditoria_pkey PRIMARY KEY (id_auditoria);


--
-- Name: aviso_enviado aviso_enviado_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.aviso_enviado
    ADD CONSTRAINT aviso_enviado_pkey PRIMARY KEY (clave);


--
-- Name: bitacora_campo bitacora_campo_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.bitacora_campo
    ADD CONSTRAINT bitacora_campo_pkey PRIMARY KEY (id_bitacora);


--
-- Name: campana campana_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.campana
    ADD CONSTRAINT campana_pkey PRIMARY KEY (id_campana);


--
-- Name: comentario comentario_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.comentario
    ADD CONSTRAINT comentario_pkey PRIMARY KEY (id_comentario);


--
-- Name: config_sistema config_sistema_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.config_sistema
    ADD CONSTRAINT config_sistema_pkey PRIMARY KEY (clave);


--
-- Name: consumo_labor consumo_labor_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.consumo_labor
    ADD CONSTRAINT consumo_labor_pkey PRIMARY KEY (id_consumo);


--
-- Name: contratista contratista_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.contratista
    ADD CONSTRAINT contratista_pkey PRIMARY KEY (id_contratista);


--
-- Name: cosecha cosecha_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cosecha
    ADD CONSTRAINT cosecha_pkey PRIMARY KEY (id_cosecha);


--
-- Name: cuenta_por_pagar cuenta_por_pagar_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cuenta_por_pagar
    ADD CONSTRAINT cuenta_por_pagar_pkey PRIMARY KEY (id_cuenta);


--
-- Name: cultivo cultivo_empresa_nombre_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cultivo
    ADD CONSTRAINT cultivo_empresa_nombre_key UNIQUE (id_empresa, nombre);


--
-- Name: cultivo cultivo_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cultivo
    ADD CONSTRAINT cultivo_pkey PRIMARY KEY (id_cultivo);


--
-- Name: empresa empresa_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.empresa
    ADD CONSTRAINT empresa_pkey PRIMARY KEY (id_empresa);


--
-- Name: envio_idempotente envio_idempotente_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.envio_idempotente
    ADD CONSTRAINT envio_idempotente_pkey PRIMARY KEY (clave);


--
-- Name: gasto_campana gasto_campana_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.gasto_campana
    ADD CONSTRAINT gasto_campana_pkey PRIMARY KEY (id_gasto);


--
-- Name: incidencia_foto incidencia_foto_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia_foto
    ADD CONSTRAINT incidencia_foto_pkey PRIMARY KEY (id_foto);


--
-- Name: incidencia incidencia_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_pkey PRIMARY KEY (id_incidencia);


--
-- Name: insumo_equivalencia insumo_equivalencia_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo_equivalencia
    ADD CONSTRAINT insumo_equivalencia_pkey PRIMARY KEY (id_insumo, id_equivalente);


--
-- Name: insumo insumo_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo
    ADD CONSTRAINT insumo_pkey PRIMARY KEY (id_insumo);


--
-- Name: jornal jornal_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.jornal
    ADD CONSTRAINT jornal_pkey PRIMARY KEY (id_jornal);


--
-- Name: labor labor_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.labor
    ADD CONSTRAINT labor_pkey PRIMARY KEY (id_labor);


--
-- Name: lote_insumo lote_insumo_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_insumo
    ADD CONSTRAINT lote_insumo_pkey PRIMARY KEY (id_lote);


--
-- Name: lote_origen lote_origen_id_empresa_codigo_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen
    ADD CONSTRAINT lote_origen_id_empresa_codigo_key UNIQUE (id_empresa, codigo);


--
-- Name: lote_origen lote_origen_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen
    ADD CONSTRAINT lote_origen_pkey PRIMARY KEY (id_lote_origen);


--
-- Name: lote_origen lote_origen_token_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen
    ADD CONSTRAINT lote_origen_token_key UNIQUE (token);


--
-- Name: mantenimiento mantenimiento_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.mantenimiento
    ADD CONSTRAINT mantenimiento_pkey PRIMARY KEY (id_mantenimiento);


--
-- Name: maquina maquina_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.maquina
    ADD CONSTRAINT maquina_pkey PRIMARY KEY (id_maquina);


--
-- Name: movimiento_insumo movimiento_insumo_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_pkey PRIMARY KEY (id_movimiento);


--
-- Name: orden_trabajo orden_trabajo_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.orden_trabajo
    ADD CONSTRAINT orden_trabajo_pkey PRIMARY KEY (id_labor);


--
-- Name: parcela parcela_id_predio_codigo_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.parcela
    ADD CONSTRAINT parcela_id_predio_codigo_key UNIQUE (id_predio, codigo);


--
-- Name: parcela parcela_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.parcela
    ADD CONSTRAINT parcela_pkey PRIMARY KEY (id_parcela);


--
-- Name: predio predio_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.predio
    ADD CONSTRAINT predio_pkey PRIMARY KEY (id_predio);


--
-- Name: presupuesto_campana presupuesto_campana_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.presupuesto_campana
    ADD CONSTRAINT presupuesto_campana_pkey PRIMARY KEY (id_campana, rubro);


--
-- Name: receta_item receta_item_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta_item
    ADD CONSTRAINT receta_item_pkey PRIMARY KEY (id_receta, id_insumo);


--
-- Name: receta receta_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta
    ADD CONSTRAINT receta_pkey PRIMARY KEY (id_receta);


--
-- Name: rol rol_nombre_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.rol
    ADD CONSTRAINT rol_nombre_key UNIQUE (nombre);


--
-- Name: rol rol_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.rol
    ADD CONSTRAINT rol_pkey PRIMARY KEY (id_rol);


--
-- Name: servicio_contratista servicio_contratista_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.servicio_contratista
    ADD CONSTRAINT servicio_contratista_pkey PRIMARY KEY (id_servicio);


--
-- Name: suscripcion_push suscripcion_push_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.suscripcion_push
    ADD CONSTRAINT suscripcion_push_pkey PRIMARY KEY (endpoint);


--
-- Name: tipo_cambio tipo_cambio_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.tipo_cambio
    ADD CONSTRAINT tipo_cambio_pkey PRIMARY KEY (id_empresa, fecha);


--
-- Name: token_renovacion token_renovacion_hash_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.token_renovacion
    ADD CONSTRAINT token_renovacion_hash_key UNIQUE (hash);


--
-- Name: token_renovacion token_renovacion_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.token_renovacion
    ADD CONSTRAINT token_renovacion_pkey PRIMARY KEY (id_token);


--
-- Name: trabajador trabajador_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.trabajador
    ADD CONSTRAINT trabajador_pkey PRIMARY KEY (id_trabajador);


--
-- Name: uso_maquina uso_maquina_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina
    ADD CONSTRAINT uso_maquina_pkey PRIMARY KEY (id_uso);


--
-- Name: uso_pantalla uso_pantalla_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_pantalla
    ADD CONSTRAINT uso_pantalla_pkey PRIMARY KEY (id_empresa, id_usuario, seccion, dia);


--
-- Name: usuario usuario_email_key; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.usuario
    ADD CONSTRAINT usuario_email_key UNIQUE (email);


--
-- Name: usuario usuario_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.usuario
    ADD CONSTRAINT usuario_pkey PRIMARY KEY (id_usuario);


--
-- Name: venta_grano venta_grano_pkey; Type: CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.venta_grano
    ADD CONSTRAINT venta_grano_pkey PRIMARY KEY (id_venta);


--
-- Name: idx_almacen_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_almacen_empresa ON agrocontrol.almacen USING btree (id_empresa);


--
-- Name: idx_asignacion_labor_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_asignacion_labor_empresa ON agrocontrol.asignacion_labor USING btree (id_empresa);


--
-- Name: idx_auditoria_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_auditoria_empresa ON agrocontrol.auditoria USING btree (id_empresa);


--
-- Name: idx_auditoria_entidad; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_auditoria_entidad ON agrocontrol.auditoria USING btree (entidad, id_entidad);


--
-- Name: idx_auditoria_fecha; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_auditoria_fecha ON agrocontrol.auditoria USING btree (fecha DESC);


--
-- Name: idx_bitacora_campo_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_bitacora_campo_empresa ON agrocontrol.bitacora_campo USING btree (id_empresa);


--
-- Name: idx_bitacora_labor; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_bitacora_labor ON agrocontrol.bitacora_campo USING btree (id_labor);


--
-- Name: idx_campana_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_campana_empresa ON agrocontrol.campana USING btree (id_empresa);


--
-- Name: idx_consumo_labor_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_consumo_labor_empresa ON agrocontrol.consumo_labor USING btree (id_empresa);


--
-- Name: idx_contratista_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_contratista_empresa ON agrocontrol.contratista USING btree (id_empresa);


--
-- Name: idx_cosecha_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_cosecha_empresa ON agrocontrol.cosecha USING btree (id_empresa);


--
-- Name: idx_cuenta_por_pagar_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_cuenta_por_pagar_empresa ON agrocontrol.cuenta_por_pagar USING btree (id_empresa);


--
-- Name: idx_cuenta_vence; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_cuenta_vence ON agrocontrol.cuenta_por_pagar USING btree (vence) WHERE (pagado_bs < monto_bs);


--
-- Name: idx_cultivo_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_cultivo_empresa ON agrocontrol.cultivo USING btree (id_empresa);


--
-- Name: idx_envio_creado; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_envio_creado ON agrocontrol.envio_idempotente USING btree (creado_en);


--
-- Name: idx_gasto_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_gasto_campana ON agrocontrol.gasto_campana USING btree (id_campana);


--
-- Name: idx_gasto_campana_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_gasto_campana_empresa ON agrocontrol.gasto_campana USING btree (id_empresa);


--
-- Name: idx_incidencia_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_incidencia_empresa ON agrocontrol.incidencia USING btree (id_empresa);


--
-- Name: idx_incidencia_estado; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_incidencia_estado ON agrocontrol.incidencia USING btree (estado);


--
-- Name: idx_incidencia_foto_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_incidencia_foto_empresa ON agrocontrol.incidencia_foto USING btree (id_empresa);


--
-- Name: idx_incidencia_foto_incidencia; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_incidencia_foto_incidencia ON agrocontrol.incidencia_foto USING btree (id_incidencia);


--
-- Name: idx_incidencia_parcela; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_incidencia_parcela ON agrocontrol.incidencia USING btree (id_parcela);


--
-- Name: idx_insumo_categoria; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_insumo_categoria ON agrocontrol.insumo USING btree (categoria);


--
-- Name: idx_insumo_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_insumo_empresa ON agrocontrol.insumo USING btree (id_empresa);


--
-- Name: idx_insumo_equivalencia_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_insumo_equivalencia_empresa ON agrocontrol.insumo_equivalencia USING btree (id_empresa);


--
-- Name: idx_insumo_equivalencia_equivalente; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_insumo_equivalencia_equivalente ON agrocontrol.insumo_equivalencia USING btree (id_equivalente);


--
-- Name: idx_jornal_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_jornal_campana ON agrocontrol.jornal USING btree (id_campana);


--
-- Name: idx_jornal_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_jornal_empresa ON agrocontrol.jornal USING btree (id_empresa);


--
-- Name: idx_labor_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_labor_campana ON agrocontrol.labor USING btree (id_campana);


--
-- Name: idx_labor_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_labor_empresa ON agrocontrol.labor USING btree (id_empresa);


--
-- Name: idx_labor_estado; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_labor_estado ON agrocontrol.labor USING btree (estado);


--
-- Name: idx_labor_parcela; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_labor_parcela ON agrocontrol.labor USING btree (id_parcela);


--
-- Name: idx_lote_insumo_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_lote_insumo_empresa ON agrocontrol.lote_insumo USING btree (id_empresa);


--
-- Name: idx_lote_origen_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_lote_origen_campana ON agrocontrol.lote_origen USING btree (id_campana);


--
-- Name: idx_lote_origen_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_lote_origen_empresa ON agrocontrol.lote_origen USING btree (id_empresa);


--
-- Name: idx_lote_vencimiento; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_lote_vencimiento ON agrocontrol.lote_insumo USING btree (vencimiento);


--
-- Name: idx_mantenimiento_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_mantenimiento_empresa ON agrocontrol.mantenimiento USING btree (id_empresa);


--
-- Name: idx_maquina_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_maquina_empresa ON agrocontrol.maquina USING btree (id_empresa);


--
-- Name: idx_movimiento_insumo; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_movimiento_insumo ON agrocontrol.movimiento_insumo USING btree (id_insumo);


--
-- Name: idx_movimiento_insumo_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_movimiento_insumo_empresa ON agrocontrol.movimiento_insumo USING btree (id_empresa);


--
-- Name: idx_movimiento_tipo_fecha; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_movimiento_tipo_fecha ON agrocontrol.movimiento_insumo USING btree (tipo, fecha);


--
-- Name: idx_orden_trabajo_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_orden_trabajo_empresa ON agrocontrol.orden_trabajo USING btree (id_empresa);


--
-- Name: idx_parcela_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_parcela_empresa ON agrocontrol.parcela USING btree (id_empresa);


--
-- Name: idx_predio_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_predio_empresa ON agrocontrol.predio USING btree (id_empresa);


--
-- Name: idx_presupuesto_campana_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_presupuesto_campana_empresa ON agrocontrol.presupuesto_campana USING btree (id_empresa);


--
-- Name: idx_receta_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_receta_empresa ON agrocontrol.receta USING btree (id_empresa);


--
-- Name: idx_receta_item_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_receta_item_empresa ON agrocontrol.receta_item USING btree (id_empresa);


--
-- Name: idx_servicio_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_servicio_campana ON agrocontrol.servicio_contratista USING btree (id_campana);


--
-- Name: idx_servicio_contratista_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_servicio_contratista_empresa ON agrocontrol.servicio_contratista USING btree (id_empresa);


--
-- Name: idx_tipo_cambio_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_tipo_cambio_empresa ON agrocontrol.tipo_cambio USING btree (id_empresa);


--
-- Name: idx_token_renovacion_familia; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_token_renovacion_familia ON agrocontrol.token_renovacion USING btree (familia);


--
-- Name: idx_token_renovacion_usuario; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_token_renovacion_usuario ON agrocontrol.token_renovacion USING btree (id_usuario);


--
-- Name: idx_trabajador_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_trabajador_empresa ON agrocontrol.trabajador USING btree (id_empresa);


--
-- Name: idx_uso_dia; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_uso_dia ON agrocontrol.uso_pantalla USING btree (dia);


--
-- Name: idx_uso_maquina_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_uso_maquina_campana ON agrocontrol.uso_maquina USING btree (id_campana);


--
-- Name: idx_uso_maquina_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_uso_maquina_empresa ON agrocontrol.uso_maquina USING btree (id_empresa);


--
-- Name: idx_usuario_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_usuario_empresa ON agrocontrol.usuario USING btree (id_empresa);


--
-- Name: idx_venta_campana; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_venta_campana ON agrocontrol.venta_grano USING btree (id_campana);


--
-- Name: idx_venta_grano_empresa; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE INDEX idx_venta_grano_empresa ON agrocontrol.venta_grano USING btree (id_empresa);


--
-- Name: uq_almacen_principal; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE UNIQUE INDEX uq_almacen_principal ON agrocontrol.almacen USING btree (id_empresa) WHERE principal;


--
-- Name: uq_insumo_codigo_marca; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE UNIQUE INDEX uq_insumo_codigo_marca ON agrocontrol.insumo USING btree (id_empresa, upper((codigo)::text), upper((COALESCE(marca, ''::character varying))::text)) WHERE (codigo IS NOT NULL);


--
-- Name: uq_movimiento_anulado; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE UNIQUE INDEX uq_movimiento_anulado ON agrocontrol.movimiento_insumo USING btree (id_movimiento_anulado) WHERE (id_movimiento_anulado IS NOT NULL);


--
-- Name: uq_movimiento_consumo; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE UNIQUE INDEX uq_movimiento_consumo ON agrocontrol.movimiento_insumo USING btree (id_consumo) WHERE ((origen)::text = 'CONSUMO'::text);


--
-- Name: ux_consumo_labor_clave_idempotencia; Type: INDEX; Schema: agrocontrol; Owner: -
--

CREATE UNIQUE INDEX ux_consumo_labor_clave_idempotencia ON agrocontrol.consumo_labor USING btree (clave_idempotencia) WHERE (clave_idempotencia IS NOT NULL);


--
-- Name: movimiento_insumo anulacion_mismo_almacen; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER anulacion_mismo_almacen BEFORE INSERT ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.anulacion_mismo_almacen();


--
-- Name: asignacion_labor misma_empresa_asignacion_labor_id_labor_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_asignacion_labor_id_labor_fkey BEFORE INSERT OR UPDATE OF id_labor ON agrocontrol.asignacion_labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_labor', 'labor', 'id_labor');


--
-- Name: asignacion_labor misma_empresa_asignacion_labor_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_asignacion_labor_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.asignacion_labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: auditoria misma_empresa_auditoria_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_auditoria_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.auditoria FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: bitacora_campo misma_empresa_bitacora_campo_id_labor_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_bitacora_campo_id_labor_fkey BEFORE INSERT OR UPDATE OF id_labor ON agrocontrol.bitacora_campo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_labor', 'labor', 'id_labor');


--
-- Name: bitacora_campo misma_empresa_bitacora_campo_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_bitacora_campo_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.bitacora_campo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: campana misma_empresa_campana_id_cultivo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_campana_id_cultivo_fkey BEFORE INSERT OR UPDATE OF id_cultivo ON agrocontrol.campana FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_cultivo', 'cultivo', 'id_cultivo');


--
-- Name: campana misma_empresa_campana_id_parcela_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_campana_id_parcela_fkey BEFORE INSERT OR UPDATE OF id_parcela ON agrocontrol.campana FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_parcela', 'parcela', 'id_parcela');


--
-- Name: consumo_labor misma_empresa_consumo_labor_anulado_por_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_consumo_labor_anulado_por_fkey BEFORE INSERT OR UPDATE OF anulado_por ON agrocontrol.consumo_labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('anulado_por', 'usuario', 'id_usuario');


--
-- Name: consumo_labor misma_empresa_consumo_labor_id_insumo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_consumo_labor_id_insumo_fkey BEFORE INSERT OR UPDATE OF id_insumo ON agrocontrol.consumo_labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_insumo', 'insumo', 'id_insumo');


--
-- Name: consumo_labor misma_empresa_consumo_labor_id_labor_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_consumo_labor_id_labor_fkey BEFORE INSERT OR UPDATE OF id_labor ON agrocontrol.consumo_labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_labor', 'labor', 'id_labor');


--
-- Name: cosecha misma_empresa_cosecha_anulado_por_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_cosecha_anulado_por_fkey BEFORE INSERT OR UPDATE OF anulado_por ON agrocontrol.cosecha FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('anulado_por', 'usuario', 'id_usuario');


--
-- Name: cosecha misma_empresa_cosecha_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_cosecha_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.cosecha FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: cosecha misma_empresa_cosecha_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_cosecha_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.cosecha FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: cuenta_por_pagar misma_empresa_cuenta_por_pagar_id_movimiento_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_cuenta_por_pagar_id_movimiento_fkey BEFORE INSERT OR UPDATE OF id_movimiento ON agrocontrol.cuenta_por_pagar FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_movimiento', 'movimiento_insumo', 'id_movimiento');


--
-- Name: cuenta_por_pagar misma_empresa_cuenta_por_pagar_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_cuenta_por_pagar_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.cuenta_por_pagar FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: gasto_campana misma_empresa_gasto_campana_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_gasto_campana_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.gasto_campana FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: gasto_campana misma_empresa_gasto_campana_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_gasto_campana_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.gasto_campana FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: incidencia misma_empresa_incidencia_anulado_por_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_anulado_por_fkey BEFORE INSERT OR UPDATE OF anulado_por ON agrocontrol.incidencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('anulado_por', 'usuario', 'id_usuario');


--
-- Name: incidencia_foto misma_empresa_incidencia_foto_id_incidencia_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_foto_id_incidencia_fkey BEFORE INSERT OR UPDATE OF id_incidencia ON agrocontrol.incidencia_foto FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_incidencia', 'incidencia', 'id_incidencia');


--
-- Name: incidencia_foto misma_empresa_incidencia_foto_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_foto_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.incidencia_foto FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: incidencia misma_empresa_incidencia_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.incidencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: incidencia misma_empresa_incidencia_id_labor_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_id_labor_fkey BEFORE INSERT OR UPDATE OF id_labor ON agrocontrol.incidencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_labor', 'labor', 'id_labor');


--
-- Name: incidencia misma_empresa_incidencia_id_parcela_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_id_parcela_fkey BEFORE INSERT OR UPDATE OF id_parcela ON agrocontrol.incidencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_parcela', 'parcela', 'id_parcela');


--
-- Name: incidencia misma_empresa_incidencia_id_responsable_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_id_responsable_fkey BEFORE INSERT OR UPDATE OF id_responsable ON agrocontrol.incidencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_responsable', 'usuario', 'id_usuario');


--
-- Name: incidencia misma_empresa_incidencia_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_incidencia_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.incidencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: insumo_equivalencia misma_empresa_insumo_equivalencia_id_equivalente_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_insumo_equivalencia_id_equivalente_fkey BEFORE INSERT OR UPDATE OF id_equivalente ON agrocontrol.insumo_equivalencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_equivalente', 'insumo', 'id_insumo');


--
-- Name: insumo_equivalencia misma_empresa_insumo_equivalencia_id_insumo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_insumo_equivalencia_id_insumo_fkey BEFORE INSERT OR UPDATE OF id_insumo ON agrocontrol.insumo_equivalencia FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_insumo', 'insumo', 'id_insumo');


--
-- Name: jornal misma_empresa_jornal_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_jornal_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.jornal FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: jornal misma_empresa_jornal_id_trabajador_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_jornal_id_trabajador_fkey BEFORE INSERT OR UPDATE OF id_trabajador ON agrocontrol.jornal FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_trabajador', 'trabajador', 'id_trabajador');


--
-- Name: jornal misma_empresa_jornal_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_jornal_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.jornal FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: labor misma_empresa_labor_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_labor_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: labor misma_empresa_labor_id_parcela_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_labor_id_parcela_fkey BEFORE INSERT OR UPDATE OF id_parcela ON agrocontrol.labor FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_parcela', 'parcela', 'id_parcela');


--
-- Name: lote_insumo misma_empresa_lote_insumo_id_almacen_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_lote_insumo_id_almacen_fkey BEFORE INSERT OR UPDATE OF id_almacen ON agrocontrol.lote_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_almacen', 'almacen', 'id_almacen');


--
-- Name: lote_insumo misma_empresa_lote_insumo_id_insumo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_lote_insumo_id_insumo_fkey BEFORE INSERT OR UPDATE OF id_insumo ON agrocontrol.lote_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_insumo', 'insumo', 'id_insumo');


--
-- Name: lote_insumo misma_empresa_lote_insumo_id_movimiento_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_lote_insumo_id_movimiento_fkey BEFORE INSERT OR UPDATE OF id_movimiento ON agrocontrol.lote_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_movimiento', 'movimiento_insumo', 'id_movimiento');


--
-- Name: mantenimiento misma_empresa_mantenimiento_id_maquina_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_mantenimiento_id_maquina_fkey BEFORE INSERT OR UPDATE OF id_maquina ON agrocontrol.mantenimiento FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_maquina', 'maquina', 'id_maquina');


--
-- Name: mantenimiento misma_empresa_mantenimiento_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_mantenimiento_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.mantenimiento FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: movimiento_insumo misma_empresa_movimiento_insumo_anulado_por_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_movimiento_insumo_anulado_por_fkey BEFORE INSERT OR UPDATE OF anulado_por ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('anulado_por', 'usuario', 'id_usuario');


--
-- Name: movimiento_insumo misma_empresa_movimiento_insumo_id_almacen_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_movimiento_insumo_id_almacen_fkey BEFORE INSERT OR UPDATE OF id_almacen ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_almacen', 'almacen', 'id_almacen');


--
-- Name: movimiento_insumo misma_empresa_movimiento_insumo_id_consumo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_movimiento_insumo_id_consumo_fkey BEFORE INSERT OR UPDATE OF id_consumo ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_consumo', 'consumo_labor', 'id_consumo');


--
-- Name: movimiento_insumo misma_empresa_movimiento_insumo_id_insumo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_movimiento_insumo_id_insumo_fkey BEFORE INSERT OR UPDATE OF id_insumo ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_insumo', 'insumo', 'id_insumo');


--
-- Name: movimiento_insumo misma_empresa_movimiento_insumo_id_movimiento_anulado_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_movimiento_insumo_id_movimiento_anulado_fkey BEFORE INSERT OR UPDATE OF id_movimiento_anulado ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_movimiento_anulado', 'movimiento_insumo', 'id_movimiento');


--
-- Name: movimiento_insumo misma_empresa_movimiento_insumo_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_movimiento_insumo_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.movimiento_insumo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: orden_trabajo misma_empresa_orden_trabajo_id_labor_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_orden_trabajo_id_labor_fkey BEFORE INSERT OR UPDATE OF id_labor ON agrocontrol.orden_trabajo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_labor', 'labor', 'id_labor');


--
-- Name: orden_trabajo misma_empresa_orden_trabajo_id_receta_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_orden_trabajo_id_receta_fkey BEFORE INSERT OR UPDATE OF id_receta ON agrocontrol.orden_trabajo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_receta', 'receta', 'id_receta');


--
-- Name: orden_trabajo misma_empresa_orden_trabajo_id_usuario_cierre_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_orden_trabajo_id_usuario_cierre_fkey BEFORE INSERT OR UPDATE OF id_usuario_cierre ON agrocontrol.orden_trabajo FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario_cierre', 'usuario', 'id_usuario');


--
-- Name: parcela misma_empresa_parcela_id_predio_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_parcela_id_predio_fkey BEFORE INSERT OR UPDATE OF id_predio ON agrocontrol.parcela FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_predio', 'predio', 'id_predio');


--
-- Name: presupuesto_campana misma_empresa_presupuesto_campana_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_presupuesto_campana_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.presupuesto_campana FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: receta misma_empresa_receta_id_cultivo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_receta_id_cultivo_fkey BEFORE INSERT OR UPDATE OF id_cultivo ON agrocontrol.receta FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_cultivo', 'cultivo', 'id_cultivo');


--
-- Name: receta_item misma_empresa_receta_item_id_insumo_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_receta_item_id_insumo_fkey BEFORE INSERT OR UPDATE OF id_insumo ON agrocontrol.receta_item FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_insumo', 'insumo', 'id_insumo');


--
-- Name: receta_item misma_empresa_receta_item_id_receta_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_receta_item_id_receta_fkey BEFORE INSERT OR UPDATE OF id_receta ON agrocontrol.receta_item FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_receta', 'receta', 'id_receta');


--
-- Name: servicio_contratista misma_empresa_servicio_contratista_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_servicio_contratista_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.servicio_contratista FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: servicio_contratista misma_empresa_servicio_contratista_id_contratista_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_servicio_contratista_id_contratista_fkey BEFORE INSERT OR UPDATE OF id_contratista ON agrocontrol.servicio_contratista FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_contratista', 'contratista', 'id_contratista');


--
-- Name: servicio_contratista misma_empresa_servicio_contratista_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_servicio_contratista_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.servicio_contratista FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: suscripcion_push misma_empresa_suscripcion_push_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_suscripcion_push_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.suscripcion_push FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: uso_maquina misma_empresa_uso_maquina_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_uso_maquina_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.uso_maquina FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: uso_maquina misma_empresa_uso_maquina_id_maquina_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_uso_maquina_id_maquina_fkey BEFORE INSERT OR UPDATE OF id_maquina ON agrocontrol.uso_maquina FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_maquina', 'maquina', 'id_maquina');


--
-- Name: uso_maquina misma_empresa_uso_maquina_id_movimiento_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_uso_maquina_id_movimiento_fkey BEFORE INSERT OR UPDATE OF id_movimiento ON agrocontrol.uso_maquina FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_movimiento', 'movimiento_insumo', 'id_movimiento');


--
-- Name: uso_maquina misma_empresa_uso_maquina_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_uso_maquina_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.uso_maquina FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: venta_grano misma_empresa_venta_grano_id_campana_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_venta_grano_id_campana_fkey BEFORE INSERT OR UPDATE OF id_campana ON agrocontrol.venta_grano FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_campana', 'campana', 'id_campana');


--
-- Name: venta_grano misma_empresa_venta_grano_id_usuario_fkey; Type: TRIGGER; Schema: agrocontrol; Owner: -
--

CREATE TRIGGER misma_empresa_venta_grano_id_usuario_fkey BEFORE INSERT OR UPDATE OF id_usuario ON agrocontrol.venta_grano FOR EACH ROW EXECUTE FUNCTION agrocontrol.verificar_misma_empresa('id_usuario', 'usuario', 'id_usuario');


--
-- Name: almacen almacen_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.almacen
    ADD CONSTRAINT almacen_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: asignacion_labor asignacion_labor_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.asignacion_labor
    ADD CONSTRAINT asignacion_labor_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: asignacion_labor asignacion_labor_id_labor_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.asignacion_labor
    ADD CONSTRAINT asignacion_labor_id_labor_fkey FOREIGN KEY (id_labor) REFERENCES agrocontrol.labor(id_labor);


--
-- Name: asignacion_labor asignacion_labor_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.asignacion_labor
    ADD CONSTRAINT asignacion_labor_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: auditoria auditoria_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.auditoria
    ADD CONSTRAINT auditoria_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: auditoria auditoria_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.auditoria
    ADD CONSTRAINT auditoria_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: bitacora_campo bitacora_campo_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.bitacora_campo
    ADD CONSTRAINT bitacora_campo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: bitacora_campo bitacora_campo_id_labor_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.bitacora_campo
    ADD CONSTRAINT bitacora_campo_id_labor_fkey FOREIGN KEY (id_labor) REFERENCES agrocontrol.labor(id_labor);


--
-- Name: bitacora_campo bitacora_campo_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.bitacora_campo
    ADD CONSTRAINT bitacora_campo_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: campana campana_id_cultivo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.campana
    ADD CONSTRAINT campana_id_cultivo_fkey FOREIGN KEY (id_cultivo) REFERENCES agrocontrol.cultivo(id_cultivo);


--
-- Name: campana campana_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.campana
    ADD CONSTRAINT campana_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: campana campana_id_parcela_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.campana
    ADD CONSTRAINT campana_id_parcela_fkey FOREIGN KEY (id_parcela) REFERENCES agrocontrol.parcela(id_parcela);


--
-- Name: comentario comentario_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.comentario
    ADD CONSTRAINT comentario_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: comentario comentario_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.comentario
    ADD CONSTRAINT comentario_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario) ON DELETE SET NULL;


--
-- Name: consumo_labor consumo_labor_anulado_por_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.consumo_labor
    ADD CONSTRAINT consumo_labor_anulado_por_fkey FOREIGN KEY (anulado_por) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: consumo_labor consumo_labor_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.consumo_labor
    ADD CONSTRAINT consumo_labor_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: consumo_labor consumo_labor_id_insumo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.consumo_labor
    ADD CONSTRAINT consumo_labor_id_insumo_fkey FOREIGN KEY (id_insumo) REFERENCES agrocontrol.insumo(id_insumo);


--
-- Name: consumo_labor consumo_labor_id_labor_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.consumo_labor
    ADD CONSTRAINT consumo_labor_id_labor_fkey FOREIGN KEY (id_labor) REFERENCES agrocontrol.labor(id_labor);


--
-- Name: contratista contratista_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.contratista
    ADD CONSTRAINT contratista_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: cosecha cosecha_anulado_por_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cosecha
    ADD CONSTRAINT cosecha_anulado_por_fkey FOREIGN KEY (anulado_por) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: cosecha cosecha_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cosecha
    ADD CONSTRAINT cosecha_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: cosecha cosecha_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cosecha
    ADD CONSTRAINT cosecha_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: cosecha cosecha_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cosecha
    ADD CONSTRAINT cosecha_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: cuenta_por_pagar cuenta_por_pagar_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cuenta_por_pagar
    ADD CONSTRAINT cuenta_por_pagar_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: cuenta_por_pagar cuenta_por_pagar_id_movimiento_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cuenta_por_pagar
    ADD CONSTRAINT cuenta_por_pagar_id_movimiento_fkey FOREIGN KEY (id_movimiento) REFERENCES agrocontrol.movimiento_insumo(id_movimiento);


--
-- Name: cuenta_por_pagar cuenta_por_pagar_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cuenta_por_pagar
    ADD CONSTRAINT cuenta_por_pagar_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: cultivo cultivo_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.cultivo
    ADD CONSTRAINT cultivo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: envio_idempotente envio_idempotente_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.envio_idempotente
    ADD CONSTRAINT envio_idempotente_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: gasto_campana gasto_campana_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.gasto_campana
    ADD CONSTRAINT gasto_campana_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana) ON DELETE CASCADE;


--
-- Name: gasto_campana gasto_campana_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.gasto_campana
    ADD CONSTRAINT gasto_campana_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: gasto_campana gasto_campana_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.gasto_campana
    ADD CONSTRAINT gasto_campana_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: incidencia incidencia_anulado_por_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_anulado_por_fkey FOREIGN KEY (anulado_por) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: incidencia_foto incidencia_foto_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia_foto
    ADD CONSTRAINT incidencia_foto_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: incidencia_foto incidencia_foto_id_incidencia_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia_foto
    ADD CONSTRAINT incidencia_foto_id_incidencia_fkey FOREIGN KEY (id_incidencia) REFERENCES agrocontrol.incidencia(id_incidencia);


--
-- Name: incidencia_foto incidencia_foto_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia_foto
    ADD CONSTRAINT incidencia_foto_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: incidencia incidencia_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: incidencia incidencia_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: incidencia incidencia_id_labor_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_id_labor_fkey FOREIGN KEY (id_labor) REFERENCES agrocontrol.labor(id_labor);


--
-- Name: incidencia incidencia_id_parcela_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_id_parcela_fkey FOREIGN KEY (id_parcela) REFERENCES agrocontrol.parcela(id_parcela);


--
-- Name: incidencia incidencia_id_responsable_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_id_responsable_fkey FOREIGN KEY (id_responsable) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: incidencia incidencia_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.incidencia
    ADD CONSTRAINT incidencia_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: insumo_equivalencia insumo_equivalencia_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo_equivalencia
    ADD CONSTRAINT insumo_equivalencia_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: insumo_equivalencia insumo_equivalencia_id_equivalente_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo_equivalencia
    ADD CONSTRAINT insumo_equivalencia_id_equivalente_fkey FOREIGN KEY (id_equivalente) REFERENCES agrocontrol.insumo(id_insumo);


--
-- Name: insumo_equivalencia insumo_equivalencia_id_insumo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo_equivalencia
    ADD CONSTRAINT insumo_equivalencia_id_insumo_fkey FOREIGN KEY (id_insumo) REFERENCES agrocontrol.insumo(id_insumo);


--
-- Name: insumo insumo_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.insumo
    ADD CONSTRAINT insumo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: jornal jornal_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.jornal
    ADD CONSTRAINT jornal_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: jornal jornal_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.jornal
    ADD CONSTRAINT jornal_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: jornal jornal_id_trabajador_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.jornal
    ADD CONSTRAINT jornal_id_trabajador_fkey FOREIGN KEY (id_trabajador) REFERENCES agrocontrol.trabajador(id_trabajador) ON DELETE CASCADE;


--
-- Name: jornal jornal_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.jornal
    ADD CONSTRAINT jornal_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: labor labor_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.labor
    ADD CONSTRAINT labor_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: labor labor_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.labor
    ADD CONSTRAINT labor_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: labor labor_id_parcela_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.labor
    ADD CONSTRAINT labor_id_parcela_fkey FOREIGN KEY (id_parcela) REFERENCES agrocontrol.parcela(id_parcela);


--
-- Name: lote_insumo lote_insumo_id_almacen_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_insumo
    ADD CONSTRAINT lote_insumo_id_almacen_fkey FOREIGN KEY (id_almacen) REFERENCES agrocontrol.almacen(id_almacen);


--
-- Name: lote_insumo lote_insumo_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_insumo
    ADD CONSTRAINT lote_insumo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: lote_insumo lote_insumo_id_insumo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_insumo
    ADD CONSTRAINT lote_insumo_id_insumo_fkey FOREIGN KEY (id_insumo) REFERENCES agrocontrol.insumo(id_insumo);


--
-- Name: lote_insumo lote_insumo_id_movimiento_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_insumo
    ADD CONSTRAINT lote_insumo_id_movimiento_fkey FOREIGN KEY (id_movimiento) REFERENCES agrocontrol.movimiento_insumo(id_movimiento);


--
-- Name: lote_origen lote_origen_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen
    ADD CONSTRAINT lote_origen_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: lote_origen lote_origen_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen
    ADD CONSTRAINT lote_origen_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: lote_origen lote_origen_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.lote_origen
    ADD CONSTRAINT lote_origen_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: mantenimiento mantenimiento_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.mantenimiento
    ADD CONSTRAINT mantenimiento_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: mantenimiento mantenimiento_id_maquina_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.mantenimiento
    ADD CONSTRAINT mantenimiento_id_maquina_fkey FOREIGN KEY (id_maquina) REFERENCES agrocontrol.maquina(id_maquina) ON DELETE CASCADE;


--
-- Name: mantenimiento mantenimiento_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.mantenimiento
    ADD CONSTRAINT mantenimiento_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: maquina maquina_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.maquina
    ADD CONSTRAINT maquina_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: movimiento_insumo movimiento_insumo_anulado_por_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_anulado_por_fkey FOREIGN KEY (anulado_por) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: movimiento_insumo movimiento_insumo_id_almacen_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_id_almacen_fkey FOREIGN KEY (id_almacen) REFERENCES agrocontrol.almacen(id_almacen);


--
-- Name: movimiento_insumo movimiento_insumo_id_consumo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_id_consumo_fkey FOREIGN KEY (id_consumo) REFERENCES agrocontrol.consumo_labor(id_consumo);


--
-- Name: movimiento_insumo movimiento_insumo_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: movimiento_insumo movimiento_insumo_id_insumo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_id_insumo_fkey FOREIGN KEY (id_insumo) REFERENCES agrocontrol.insumo(id_insumo);


--
-- Name: movimiento_insumo movimiento_insumo_id_movimiento_anulado_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_id_movimiento_anulado_fkey FOREIGN KEY (id_movimiento_anulado) REFERENCES agrocontrol.movimiento_insumo(id_movimiento);


--
-- Name: movimiento_insumo movimiento_insumo_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.movimiento_insumo
    ADD CONSTRAINT movimiento_insumo_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: orden_trabajo orden_trabajo_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.orden_trabajo
    ADD CONSTRAINT orden_trabajo_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: orden_trabajo orden_trabajo_id_labor_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.orden_trabajo
    ADD CONSTRAINT orden_trabajo_id_labor_fkey FOREIGN KEY (id_labor) REFERENCES agrocontrol.labor(id_labor) ON DELETE CASCADE;


--
-- Name: orden_trabajo orden_trabajo_id_receta_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.orden_trabajo
    ADD CONSTRAINT orden_trabajo_id_receta_fkey FOREIGN KEY (id_receta) REFERENCES agrocontrol.receta(id_receta);


--
-- Name: orden_trabajo orden_trabajo_id_usuario_cierre_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.orden_trabajo
    ADD CONSTRAINT orden_trabajo_id_usuario_cierre_fkey FOREIGN KEY (id_usuario_cierre) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: parcela parcela_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.parcela
    ADD CONSTRAINT parcela_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: parcela parcela_id_predio_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.parcela
    ADD CONSTRAINT parcela_id_predio_fkey FOREIGN KEY (id_predio) REFERENCES agrocontrol.predio(id_predio);


--
-- Name: predio predio_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.predio
    ADD CONSTRAINT predio_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: presupuesto_campana presupuesto_campana_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.presupuesto_campana
    ADD CONSTRAINT presupuesto_campana_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana) ON DELETE CASCADE;


--
-- Name: presupuesto_campana presupuesto_campana_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.presupuesto_campana
    ADD CONSTRAINT presupuesto_campana_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: receta receta_id_cultivo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta
    ADD CONSTRAINT receta_id_cultivo_fkey FOREIGN KEY (id_cultivo) REFERENCES agrocontrol.cultivo(id_cultivo);


--
-- Name: receta receta_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta
    ADD CONSTRAINT receta_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: receta_item receta_item_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta_item
    ADD CONSTRAINT receta_item_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: receta_item receta_item_id_insumo_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta_item
    ADD CONSTRAINT receta_item_id_insumo_fkey FOREIGN KEY (id_insumo) REFERENCES agrocontrol.insumo(id_insumo);


--
-- Name: receta_item receta_item_id_receta_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.receta_item
    ADD CONSTRAINT receta_item_id_receta_fkey FOREIGN KEY (id_receta) REFERENCES agrocontrol.receta(id_receta) ON DELETE CASCADE;


--
-- Name: servicio_contratista servicio_contratista_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.servicio_contratista
    ADD CONSTRAINT servicio_contratista_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: servicio_contratista servicio_contratista_id_contratista_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.servicio_contratista
    ADD CONSTRAINT servicio_contratista_id_contratista_fkey FOREIGN KEY (id_contratista) REFERENCES agrocontrol.contratista(id_contratista) ON DELETE CASCADE;


--
-- Name: servicio_contratista servicio_contratista_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.servicio_contratista
    ADD CONSTRAINT servicio_contratista_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: servicio_contratista servicio_contratista_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.servicio_contratista
    ADD CONSTRAINT servicio_contratista_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: suscripcion_push suscripcion_push_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.suscripcion_push
    ADD CONSTRAINT suscripcion_push_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: suscripcion_push suscripcion_push_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.suscripcion_push
    ADD CONSTRAINT suscripcion_push_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario) ON DELETE CASCADE;


--
-- Name: tipo_cambio tipo_cambio_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.tipo_cambio
    ADD CONSTRAINT tipo_cambio_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: token_renovacion token_renovacion_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.token_renovacion
    ADD CONSTRAINT token_renovacion_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: token_renovacion token_renovacion_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.token_renovacion
    ADD CONSTRAINT token_renovacion_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario) ON DELETE CASCADE;


--
-- Name: trabajador trabajador_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.trabajador
    ADD CONSTRAINT trabajador_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: uso_maquina uso_maquina_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina
    ADD CONSTRAINT uso_maquina_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: uso_maquina uso_maquina_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina
    ADD CONSTRAINT uso_maquina_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: uso_maquina uso_maquina_id_maquina_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina
    ADD CONSTRAINT uso_maquina_id_maquina_fkey FOREIGN KEY (id_maquina) REFERENCES agrocontrol.maquina(id_maquina) ON DELETE CASCADE;


--
-- Name: uso_maquina uso_maquina_id_movimiento_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina
    ADD CONSTRAINT uso_maquina_id_movimiento_fkey FOREIGN KEY (id_movimiento) REFERENCES agrocontrol.movimiento_insumo(id_movimiento);


--
-- Name: uso_maquina uso_maquina_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_maquina
    ADD CONSTRAINT uso_maquina_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: uso_pantalla uso_pantalla_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_pantalla
    ADD CONSTRAINT uso_pantalla_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: uso_pantalla uso_pantalla_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.uso_pantalla
    ADD CONSTRAINT uso_pantalla_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario) ON DELETE CASCADE;


--
-- Name: usuario usuario_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.usuario
    ADD CONSTRAINT usuario_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: usuario usuario_id_rol_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.usuario
    ADD CONSTRAINT usuario_id_rol_fkey FOREIGN KEY (id_rol) REFERENCES agrocontrol.rol(id_rol);


--
-- Name: venta_grano venta_grano_id_campana_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.venta_grano
    ADD CONSTRAINT venta_grano_id_campana_fkey FOREIGN KEY (id_campana) REFERENCES agrocontrol.campana(id_campana);


--
-- Name: venta_grano venta_grano_id_empresa_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.venta_grano
    ADD CONSTRAINT venta_grano_id_empresa_fkey FOREIGN KEY (id_empresa) REFERENCES agrocontrol.empresa(id_empresa);


--
-- Name: venta_grano venta_grano_id_usuario_fkey; Type: FK CONSTRAINT; Schema: agrocontrol; Owner: -
--

ALTER TABLE ONLY agrocontrol.venta_grano
    ADD CONSTRAINT venta_grano_id_usuario_fkey FOREIGN KEY (id_usuario) REFERENCES agrocontrol.usuario(id_usuario);


--
-- Name: almacen; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.almacen ENABLE ROW LEVEL SECURITY;

--
-- Name: asignacion_labor; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.asignacion_labor ENABLE ROW LEVEL SECURITY;

--
-- Name: auditoria; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.auditoria ENABLE ROW LEVEL SECURITY;

--
-- Name: bitacora_campo; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.bitacora_campo ENABLE ROW LEVEL SECURITY;

--
-- Name: campana; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.campana ENABLE ROW LEVEL SECURITY;

--
-- Name: comentario; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.comentario ENABLE ROW LEVEL SECURITY;

--
-- Name: consumo_labor; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.consumo_labor ENABLE ROW LEVEL SECURITY;

--
-- Name: contratista; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.contratista ENABLE ROW LEVEL SECURITY;

--
-- Name: cosecha; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.cosecha ENABLE ROW LEVEL SECURITY;

--
-- Name: cuenta_por_pagar; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.cuenta_por_pagar ENABLE ROW LEVEL SECURITY;

--
-- Name: cultivo; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.cultivo ENABLE ROW LEVEL SECURITY;

--
-- Name: empresa; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.empresa ENABLE ROW LEVEL SECURITY;

--
-- Name: envio_idempotente; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.envio_idempotente ENABLE ROW LEVEL SECURITY;

--
-- Name: gasto_campana; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.gasto_campana ENABLE ROW LEVEL SECURITY;

--
-- Name: incidencia; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.incidencia ENABLE ROW LEVEL SECURITY;

--
-- Name: incidencia_foto; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.incidencia_foto ENABLE ROW LEVEL SECURITY;

--
-- Name: insumo; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.insumo ENABLE ROW LEVEL SECURITY;

--
-- Name: insumo_equivalencia; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.insumo_equivalencia ENABLE ROW LEVEL SECURITY;

--
-- Name: jornal; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.jornal ENABLE ROW LEVEL SECURITY;

--
-- Name: labor; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.labor ENABLE ROW LEVEL SECURITY;

--
-- Name: lote_insumo; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.lote_insumo ENABLE ROW LEVEL SECURITY;

--
-- Name: lote_origen; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.lote_origen ENABLE ROW LEVEL SECURITY;

--
-- Name: mantenimiento; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.mantenimiento ENABLE ROW LEVEL SECURITY;

--
-- Name: maquina; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.maquina ENABLE ROW LEVEL SECURITY;

--
-- Name: movimiento_insumo; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.movimiento_insumo ENABLE ROW LEVEL SECURITY;

--
-- Name: orden_trabajo; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.orden_trabajo ENABLE ROW LEVEL SECURITY;

--
-- Name: parcela; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.parcela ENABLE ROW LEVEL SECURITY;

--
-- Name: almacen por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.almacen TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: asignacion_labor por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.asignacion_labor TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: auditoria por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.auditoria TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: bitacora_campo por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.bitacora_campo TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: campana por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.campana TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: comentario por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.comentario TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: consumo_labor por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.consumo_labor TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: contratista por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.contratista TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: cosecha por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.cosecha TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: cuenta_por_pagar por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.cuenta_por_pagar TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: cultivo por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.cultivo TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: envio_idempotente por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.envio_idempotente TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: gasto_campana por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.gasto_campana TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: incidencia por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.incidencia TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: incidencia_foto por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.incidencia_foto TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: insumo por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.insumo TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: insumo_equivalencia por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.insumo_equivalencia TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: jornal por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.jornal TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: labor por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.labor TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: lote_insumo por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.lote_insumo TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: lote_origen por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.lote_origen TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: mantenimiento por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.mantenimiento TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: maquina por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.maquina TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: movimiento_insumo por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.movimiento_insumo TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: orden_trabajo por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.orden_trabajo TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: parcela por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.parcela TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: predio por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.predio TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: presupuesto_campana por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.presupuesto_campana TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: receta por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.receta TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: receta_item por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.receta_item TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: servicio_contratista por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.servicio_contratista TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: suscripcion_push por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.suscripcion_push TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: tipo_cambio por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.tipo_cambio TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: token_renovacion por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.token_renovacion TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: trabajador por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.trabajador TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: uso_maquina por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.uso_maquina TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: uso_pantalla por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.uso_pantalla TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: usuario por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.usuario TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: venta_grano por_empresa; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY por_empresa ON agrocontrol.venta_grano TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual())) WITH CHECK ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: predio; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.predio ENABLE ROW LEVEL SECURITY;

--
-- Name: presupuesto_campana; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.presupuesto_campana ENABLE ROW LEVEL SECURITY;

--
-- Name: empresa propia; Type: POLICY; Schema: agrocontrol; Owner: -
--

CREATE POLICY propia ON agrocontrol.empresa TO agrocontrol_app USING ((id_empresa = agrocontrol.empresa_actual()));


--
-- Name: receta; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.receta ENABLE ROW LEVEL SECURITY;

--
-- Name: receta_item; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.receta_item ENABLE ROW LEVEL SECURITY;

--
-- Name: servicio_contratista; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.servicio_contratista ENABLE ROW LEVEL SECURITY;

--
-- Name: suscripcion_push; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.suscripcion_push ENABLE ROW LEVEL SECURITY;

--
-- Name: tipo_cambio; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.tipo_cambio ENABLE ROW LEVEL SECURITY;

--
-- Name: token_renovacion; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.token_renovacion ENABLE ROW LEVEL SECURITY;

--
-- Name: trabajador; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.trabajador ENABLE ROW LEVEL SECURITY;

--
-- Name: uso_maquina; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.uso_maquina ENABLE ROW LEVEL SECURITY;

--
-- Name: uso_pantalla; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.uso_pantalla ENABLE ROW LEVEL SECURITY;

--
-- Name: usuario; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.usuario ENABLE ROW LEVEL SECURITY;

--
-- Name: venta_grano; Type: ROW SECURITY; Schema: agrocontrol; Owner: -
--

ALTER TABLE agrocontrol.venta_grano ENABLE ROW LEVEL SECURITY;

--
-- PostgreSQL database dump complete
--

\unrestrict 0KLsqLyFuSOJDpn6ID7XM5ILs2AceJVTZP9W0BWiTrln4uyL7oozrfMqQJbm54T

