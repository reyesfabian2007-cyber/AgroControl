package com.agrocontrol.auth.application;

import com.agrocontrol.auth.domain.GeneradorToken;
import com.agrocontrol.auth.domain.TokenRenovacion;
import com.agrocontrol.auth.domain.TokenRenovacionRepository;
import com.agrocontrol.auth.domain.exception.CredencialesInvalidasException;
import com.agrocontrol.rol.domain.Rol;
import com.agrocontrol.rol.domain.RolRepository;
import com.agrocontrol.usuario.domain.Usuario;
import com.agrocontrol.usuario.domain.UsuarioRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class RenovacionServiceTest {

    /** Repositorio en memoria: se prueban las reglas sin base de datos. */
    static class EnMemoria implements TokenRenovacionRepository {
        record Fila(Long id, String hash, UUID familia, Long usuarioId, int version, LocalDateTime vence,
                    LocalDateTime usado, LocalDateTime revocado) {
        }

        final List<Fila> filas = new ArrayList<>();

        @Override
        public void guardar(String hash, UUID familia, Long usuarioId, int versionToken, LocalDateTime venceEn) {
            filas.add(new Fila((long) filas.size() + 1, hash, familia, usuarioId, versionToken, venceEn, null, null));
        }

        @Override
        public Optional<TokenRenovacion> buscarPorHash(String hash) {
            return filas.stream().filter(f -> f.hash().equals(hash)).findFirst()
                    .map(f -> new TokenRenovacion(f.id(), f.familia(), f.usuarioId(), f.version(), f.vence(), f.usado(), f.revocado()));
        }

        @Override
        public boolean marcarUsado(Long id, LocalDateTime ahora) {
            for (int i = 0; i < filas.size(); i++) {
                Fila f = filas.get(i);
                if (f.id().equals(id) && f.usado() == null && f.revocado() == null) {
                    filas.set(i, new Fila(f.id(), f.hash(), f.familia(), f.usuarioId(), f.version(), f.vence(), ahora, null));
                    return true;
                }
            }
            return false;
        }

        @Override
        public void revocarFamilia(UUID familia, LocalDateTime ahora) {
            filas.replaceAll(f -> f.familia().equals(familia) && f.revocado() == null
                    ? new Fila(f.id(), f.hash(), f.familia(), f.usuarioId(), f.version(), f.vence(), f.usado(), ahora) : f);
        }

        @Override
        public void borrarVencidos(LocalDateTime antesDe) {
            filas.removeIf(f -> f.vence().isBefore(antesDe));
        }
    }

    private final EnMemoria tokens = new EnMemoria();
    private final UsuarioRepository usuarios = mock(UsuarioRepository.class);
    private final RolRepository roles = mock(RolRepository.class);
    private final GeneradorToken generador = mock(GeneradorToken.class);
    private Instant instante = Instant.parse("2026-05-10T12:00:00Z");
    private Usuario usuario;
    private RenovacionService service;

    @BeforeEach
    void preparar() {
        Clock reloj = new Clock() {
            @Override public ZoneId getZone() { return ZoneId.of("UTC"); }
            @Override public Clock withZone(ZoneId zone) { return this; }
            @Override public Instant instant() { return instante; }
        };
        usuario = new Usuario(3L, "Luis Choque", "operario1@agrocontrol.com", "hash", 2L, true, LocalDateTime.now());
        when(usuarios.buscarPorId(3L)).thenAnswer(i -> Optional.of(usuario));
        when(roles.buscarPorId(2L)).thenReturn(Optional.of(new Rol(2L, "OPERARIO", "Trabajo de campo")));
        when(generador.generar(any(), anyString())).thenReturn("jwt-nuevo");
        service = new RenovacionService(tokens, usuarios, roles, generador, Duration.ofDays(30), reloj);
    }

    @Test
    void renovarEntregaUnJwtNuevoYOtroTokenDeLaMismaFamilia() {
        String primero = service.emitir(usuario);
        RenovacionService.Renovacion r = service.renovar(primero);

        assertThat(r.sesion().token()).isEqualTo("jwt-nuevo");
        assertThat(r.sesion().rol()).isEqualTo("OPERARIO");
        assertThat(r.tokenRenovacion()).isNotEqualTo(primero);
        assertThat(tokens.filas).hasSize(2);
        assertThat(tokens.filas.get(0).familia()).isEqualTo(tokens.filas.get(1).familia());
        // Solo se guarda el hash: el valor del token no aparece en la tabla
        assertThat(tokens.filas).noneMatch(f -> f.hash().equals(primero));
    }

    @Test
    void usarDosVecesElMismoTokenRevocaTodaLaFamilia() {
        String primero = service.emitir(usuario);
        String segundo = service.renovar(primero).tokenRenovacion();

        assertThatThrownBy(() -> service.renovar(primero)).isInstanceOf(CredencialesInvalidasException.class);
        // El token legítimo más nuevo también deja de servir: no se sabe quién es el dueño
        assertThatThrownBy(() -> service.renovar(segundo)).isInstanceOf(CredencialesInvalidasException.class);
    }

    @Test
    void unTokenVencidoNoSirve() {
        String token = service.emitir(usuario);
        instante = instante.plus(Duration.ofDays(31));
        assertThatThrownBy(() -> service.renovar(token)).isInstanceOf(CredencialesInvalidasException.class);
    }

    @Test
    void cambiarLaContrasenaInvalidaLasSesionesDelCelular() {
        String token = service.emitir(usuario);
        usuario.cambiarPassword("otro-hash"); // sube tokenVersion
        assertThatThrownBy(() -> service.renovar(token)).isInstanceOf(CredencialesInvalidasException.class);
    }

    @Test
    void unUsuarioDesactivadoNoRenueva() {
        String token = service.emitir(usuario);
        usuario.desactivar();
        assertThatThrownBy(() -> service.renovar(token)).isInstanceOf(CredencialesInvalidasException.class);
    }

    @Test
    void cerrarSesionRevocaElTokenYLosDerivados() {
        String primero = service.emitir(usuario);
        String segundo = service.renovar(primero).tokenRenovacion();
        service.cerrar(segundo);
        assertThatThrownBy(() -> service.renovar(segundo)).isInstanceOf(CredencialesInvalidasException.class);
    }

    @Test
    void unTokenInventadoNoSirve() {
        assertThatThrownBy(() -> service.renovar("inventado")).isInstanceOf(CredencialesInvalidasException.class);
    }
}
