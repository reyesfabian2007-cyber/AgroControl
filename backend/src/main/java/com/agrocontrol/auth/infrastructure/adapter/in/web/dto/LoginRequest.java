package com.agrocontrol.auth.infrastructure.adapter.in.web.dto;

import jakarta.validation.constraints.NotBlank;

public record LoginRequest(
        @NotBlank(message = "El email es obligatorio.")
        String email,

        @NotBlank(message = "La contraseña es obligatoria.")
        String password,

        // Solo si el usuario activó el doble factor
        String codigo,

        // true = la app móvil pide además un token de renovación (la web no lo usa)
        Boolean renovable
) {
    public boolean quiereRenovacion() {
        return Boolean.TRUE.equals(renovable);
    }
}
