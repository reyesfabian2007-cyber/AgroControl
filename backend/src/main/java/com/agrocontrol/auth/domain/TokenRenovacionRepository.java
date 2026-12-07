package com.agrocontrol.auth.domain;

import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

// Puerto de salida: dónde se guardan los tokens de renovación (hoy, PostgreSQL con JdbcTemplate).
public interface TokenRenovacionRepository {

    void guardar(String hash, UUID familia, Long usuarioId, int versionToken, LocalDateTime venceEn);

    Optional<TokenRenovacion> buscarPorHash(String hash);

    /** Marca el token como usado solo si nadie lo usó antes. false = otra petición ganó la carrera. */
    boolean marcarUsado(Long id, LocalDateTime ahora);

    void revocarFamilia(UUID familia, LocalDateTime ahora);

    /** Limpieza: los vencidos hace más de un día ya no sirven ni para detectar reuso. */
    void borrarVencidos(LocalDateTime antesDe);
}
