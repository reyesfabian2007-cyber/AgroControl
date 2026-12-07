package com.agrocontrol.auth.infrastructure.adapter.in.web.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record RenovarRequest(
        @NotBlank(message = "El token de renovación es obligatorio.")
        @Size(max = 100, message = "Token de renovación inválido.")
        String tokenRenovacion
) {
}
