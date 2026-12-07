-- V29: tokens de renovación (refresh token) para la app móvil.
-- El celular guarda un token largo y opaco; el servidor guarda solo su hash SHA-256, nunca el token.
-- Cada renovación usa el token una sola vez y entrega otro de la misma "familia". Si alguien presenta un
-- token ya usado (lo copiaron), se revoca toda la familia: el ladrón y el dueño tienen que volver a entrar.
CREATE TABLE agrocontrol.token_renovacion (
    id_token      bigserial PRIMARY KEY,
    hash          char(64) NOT NULL UNIQUE,
    familia       uuid NOT NULL,
    id_usuario    integer NOT NULL REFERENCES agrocontrol.usuario (id_usuario) ON DELETE CASCADE,
    -- tokenVersion del usuario al emitirlo: cambiar la contraseña o el rol invalida las sesiones abiertas
    version_token integer NOT NULL,
    creado_en     timestamp without time zone NOT NULL DEFAULT now(),
    vence_en      timestamp without time zone NOT NULL,
    usado_en      timestamp without time zone,
    revocado_en   timestamp without time zone,
    id_empresa    integer NOT NULL REFERENCES agrocontrol.empresa (id_empresa)
);
CREATE INDEX idx_token_renovacion_familia ON agrocontrol.token_renovacion (familia);
CREATE INDEX idx_token_renovacion_usuario ON agrocontrol.token_renovacion (id_usuario);

-- Igual que el resto de las tablas: con usuario logueado solo se ven las filas de su empresa.
-- Login y renovación llegan sin token, así que el servidor trabaja sin ese filtro (como en /api/auth/login).
ALTER TABLE agrocontrol.token_renovacion ENABLE ROW LEVEL SECURITY;
CREATE POLICY por_empresa ON agrocontrol.token_renovacion TO agrocontrol_app
    USING (id_empresa = agrocontrol.empresa_actual())
    WITH CHECK (id_empresa = agrocontrol.empresa_actual());
