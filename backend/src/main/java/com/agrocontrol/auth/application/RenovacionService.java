package com.agrocontrol.auth.application;

import com.agrocontrol.auth.domain.GeneradorToken;
import com.agrocontrol.auth.domain.TokenRenovacion;
import com.agrocontrol.auth.domain.TokenRenovacionRepository;
import com.agrocontrol.auth.domain.exception.CredencialesInvalidasException;
import com.agrocontrol.rol.domain.Rol;
import com.agrocontrol.rol.domain.RolRepository;
import com.agrocontrol.usuario.domain.Usuario;
import com.agrocontrol.usuario.domain.UsuarioRepository;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.HexFormat;
import java.util.UUID;

/**
 * Tokens de renovación de la app móvil: el JWT dura pocas horas y este token (30 días por defecto) permite
 * pedir uno nuevo sin volver a escribir la contraseña.
 * <ul>
 *   <li>Rotación: cada token sirve UNA vez y devuelve otro de la misma familia.</li>
 *   <li>Reuso = robo: si llega un token ya usado, se revoca toda la familia.</li>
 *   <li>Cambiar contraseña, rol o desactivar al usuario invalida sus tokens (tokenVersion).</li>
 * </ul>
 */
public class RenovacionService {

    private static final String SESION_VENCIDA = "Su sesión venció. Inicie sesión de nuevo.";
    private static final SecureRandom AZAR = new SecureRandom();

    private final TokenRenovacionRepository tokens;
    private final UsuarioRepository usuarios;
    private final RolRepository roles;
    private final GeneradorToken generadorToken;
    private final Duration duracion;
    private final Clock reloj;

    public RenovacionService(TokenRenovacionRepository tokens, UsuarioRepository usuarios, RolRepository roles,
                             GeneradorToken generadorToken, Duration duracion, Clock reloj) {
        this.tokens = tokens;
        this.usuarios = usuarios;
        this.roles = roles;
        this.generadorToken = generadorToken;
        this.duracion = duracion;
        this.reloj = reloj;
    }

    public record Renovacion(Sesion sesion, String tokenRenovacion) {
    }

    /** Primer token de una sesión nueva (después de un login correcto). */
    @Transactional
    public String emitir(Usuario usuario) {
        LocalDateTime ahora = LocalDateTime.now(reloj);
        tokens.borrarVencidos(ahora.minusDays(1));
        return crear(usuario, UUID.randomUUID(), ahora);
    }

    // noRollbackFor: si se detecta un reuso, la revocación de la familia debe quedar guardada aunque se responda 401
    @Transactional(noRollbackFor = CredencialesInvalidasException.class)
    public Renovacion renovar(String token) {
        LocalDateTime ahora = LocalDateTime.now(reloj);
        TokenRenovacion guardado = tokens.buscarPorHash(hash(token)).orElseThrow(RenovacionService::vencida);
        if (guardado.revocado() || guardado.vencido(ahora)) throw vencida();
        if (guardado.usado()) {
            tokens.revocarFamilia(guardado.familia(), ahora); // alguien guardó una copia del token
            throw vencida();
        }
        Usuario usuario = usuarios.buscarPorId(guardado.usuarioId()).orElse(null);
        if (usuario == null || !usuario.isActivo() || usuario.isDebeCambiarPassword()
                || usuario.getTokenVersion() != guardado.versionToken()) {
            tokens.revocarFamilia(guardado.familia(), ahora);
            throw vencida();
        }
        // Dos renovaciones simultáneas con el mismo token: solo una gana; la otra se trata como reuso
        if (!tokens.marcarUsado(guardado.id(), ahora)) {
            tokens.revocarFamilia(guardado.familia(), ahora);
            throw vencida();
        }
        String rol = roles.buscarPorId(usuario.getRolId()).map(Rol::getNombre)
                .orElseThrow(() -> new IllegalStateException("El usuario no tiene un rol válido"));
        Sesion sesion = new Sesion(generadorToken.generar(usuario, rol), usuario, rol);
        return new Renovacion(sesion, crear(usuario, guardado.familia(), ahora));
    }

    /** Cerrar sesión en el celular: ese token y los que derivaron de él dejan de servir. */
    @Transactional
    public void cerrar(String token) {
        LocalDateTime ahora = LocalDateTime.now(reloj);
        tokens.buscarPorHash(hash(token)).ifPresent(t -> tokens.revocarFamilia(t.familia(), ahora));
    }

    private String crear(Usuario usuario, UUID familia, LocalDateTime ahora) {
        byte[] bytes = new byte[32]; // 256 bits: imposible de adivinar
        AZAR.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        tokens.guardar(hash(token), familia, usuario.getId(), usuario.getTokenVersion(), ahora.plus(duracion));
        return token;
    }

    static String hash(String token) {
        try {
            byte[] resumen = MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(resumen);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 no disponible", e);
        }
    }

    private static CredencialesInvalidasException vencida() {
        return new CredencialesInvalidasException(SESION_VENCIDA);
    }
}
