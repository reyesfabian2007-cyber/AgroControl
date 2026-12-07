package com.agrocontrol.auth.infrastructure.adapter.out.persistence;

import com.agrocontrol.auth.domain.TokenRenovacion;
import com.agrocontrol.auth.domain.TokenRenovacionRepository;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.sql.Timestamp;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

@Component
public class TokenRenovacionJdbcAdapter implements TokenRenovacionRepository {

    private final JdbcTemplate jdbc;

    public TokenRenovacionJdbcAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public void guardar(String hash, UUID familia, Long usuarioId, int versionToken, LocalDateTime venceEn) {
        // La empresa sale del propio usuario: el login llega sin token, así que no hay empresa "actual"
        jdbc.update("""
                INSERT INTO agrocontrol.token_renovacion (hash, familia, id_usuario, version_token, vence_en, id_empresa)
                SELECT ?, ?, u.id_usuario, ?, ?, u.id_empresa FROM agrocontrol.usuario u WHERE u.id_usuario = ?""",
                hash, familia, versionToken, Timestamp.valueOf(venceEn), usuarioId);
    }

    @Override
    public Optional<TokenRenovacion> buscarPorHash(String hash) {
        return jdbc.query("""
                SELECT id_token, familia, id_usuario, version_token, vence_en, usado_en, revocado_en
                FROM agrocontrol.token_renovacion WHERE hash = ?""",
                (rs, i) -> new TokenRenovacion(
                        rs.getLong("id_token"),
                        rs.getObject("familia", UUID.class),
                        rs.getLong("id_usuario"),
                        rs.getInt("version_token"),
                        rs.getTimestamp("vence_en").toLocalDateTime(),
                        fecha(rs.getTimestamp("usado_en")),
                        fecha(rs.getTimestamp("revocado_en"))),
                hash).stream().findFirst();
    }

    @Override
    public boolean marcarUsado(Long id, LocalDateTime ahora) {
        return jdbc.update("""
                UPDATE agrocontrol.token_renovacion SET usado_en = ?
                WHERE id_token = ? AND usado_en IS NULL AND revocado_en IS NULL""", Timestamp.valueOf(ahora), id) == 1;
    }

    @Override
    public void revocarFamilia(UUID familia, LocalDateTime ahora) {
        jdbc.update("UPDATE agrocontrol.token_renovacion SET revocado_en = ? WHERE familia = ? AND revocado_en IS NULL",
                Timestamp.valueOf(ahora), familia);
    }

    @Override
    public void borrarVencidos(LocalDateTime antesDe) {
        jdbc.update("DELETE FROM agrocontrol.token_renovacion WHERE vence_en < ?", Timestamp.valueOf(antesDe));
    }

    private static LocalDateTime fecha(Timestamp t) {
        return t == null ? null : t.toLocalDateTime();
    }
}
