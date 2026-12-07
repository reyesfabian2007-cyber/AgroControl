package com.agrocontrol.auth.domain;

import java.time.LocalDateTime;
import java.util.UUID;

/** Un token de renovación tal como lo guarda el servidor: solo el hash, nunca el valor. */
public record TokenRenovacion(
        Long id,
        UUID familia,
        Long usuarioId,
        int versionToken,
        LocalDateTime venceEn,
        LocalDateTime usadoEn,
        LocalDateTime revocadoEn
) {
    public boolean usado() {
        return usadoEn != null;
    }

    public boolean revocado() {
        return revocadoEn != null;
    }

    public boolean vencido(LocalDateTime ahora) {
        return !venceEn.isAfter(ahora);
    }
}
