package com.agrocontrol.auth.infrastructure.adapter.in.web.dto;

import com.agrocontrol.auth.application.Sesion;

public record SesionResponse(
        String token,
        Long usuarioId,
        String nombreCompleto,
        String email,
        String rol,
        boolean debeCambiarPassword,
        // Solo para la app móvil (login con renovable=true y /api/auth/renovar); null en la web
        String tokenRenovacion
) {
    public static SesionResponse desde(Sesion sesion) {
        return desde(sesion, null);
    }

    public static SesionResponse desde(Sesion sesion, String tokenRenovacion) {
        return new SesionResponse(
                sesion.token(),
                sesion.usuario().getId(),
                sesion.usuario().getNombreCompleto(),
                sesion.usuario().getEmail(),
                sesion.rol(),
                sesion.usuario().isDebeCambiarPassword(),
                tokenRenovacion
        );
    }
}
