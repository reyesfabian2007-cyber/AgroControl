package com.agrocontrol.auth.infrastructure.config;

import com.agrocontrol.auth.application.AuthService;
import com.agrocontrol.auth.application.RenovacionService;
import com.agrocontrol.auth.domain.TokenRenovacionRepository;
import com.agrocontrol.auth.domain.GeneradorToken;
import com.agrocontrol.rol.domain.RolRepository;
import com.agrocontrol.usuario.domain.CodificadorPassword;
import com.agrocontrol.usuario.domain.UsuarioRepository;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.time.Clock;
import java.time.Duration;

@Configuration
public class AuthConfig {

    @Bean
    public AuthService authService(UsuarioRepository usuarioRepository, RolRepository rolRepository,
                                   CodificadorPassword codificadorPassword, GeneradorToken generadorToken) {
        return new AuthService(usuarioRepository, rolRepository, codificadorPassword, generadorToken);
    }

    @Bean
    public RenovacionService renovacionService(TokenRenovacionRepository tokens, UsuarioRepository usuarioRepository,
                                               RolRepository rolRepository, GeneradorToken generadorToken,
                                               @Value("${agrocontrol.renovacion.dias}") long dias) {
        return new RenovacionService(tokens, usuarioRepository, rolRepository, generadorToken,
                Duration.ofDays(dias), Clock.systemDefaultZone());
    }
}
