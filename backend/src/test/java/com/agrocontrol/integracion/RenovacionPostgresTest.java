package com.agrocontrol.integracion;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

// Token de renovación de la app móvil, de punta a punta: login, renovación con rotación, reuso y cierre.
@SpringBootTest(properties = "agrocontrol.avisos.activos=false")
@AutoConfigureMockMvc
@Testcontainers(disabledWithoutDocker = true)
class RenovacionPostgresTest {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:17");

    @Autowired private MockMvc mvc;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private ObjectMapper json;

    private JsonNode login(boolean renovable) throws Exception {
        String cuerpo = json.writeValueAsString(java.util.Map.of(
                "email", "jefe@agrocontrol.com", "password", "agro123", "renovable", renovable));
        String r = mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(cuerpo))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return json.readTree(r);
    }

    private org.springframework.test.web.servlet.ResultActions renovar(String token) throws Exception {
        return mvc.perform(post("/api/auth/renovar").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(java.util.Map.of("tokenRenovacion", token))));
    }

    @Test
    void laWebNoRecibeTokenDeRenovacion() throws Exception {
        assertThat(login(false).get("tokenRenovacion").isNull()).isTrue();
    }

    @Test
    void elCelularRenuevaSinContrasenaYUnTokenCopiadoCierraTodo() throws Exception {
        String primero = login(true).get("tokenRenovacion").asText();
        assertThat(primero).hasSizeGreaterThan(40);
        // En la base queda solo el hash
        assertThat(jdbc.queryForObject("SELECT count(*) FROM agrocontrol.token_renovacion WHERE hash = ?", Integer.class, primero))
                .isZero();

        JsonNode renovada = json.readTree(renovar(primero).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        String jwtNuevo = renovada.get("token").asText();
        String segundo = renovada.get("tokenRenovacion").asText();
        assertThat(segundo).isNotEqualTo(primero);
        assertThat(renovada.get("rol").asText()).isEqualTo("JEFE_DE_CAMPO");

        // El JWT nuevo funciona en la API (y respeta la empresa del usuario)
        mvc.perform(get("/api/predios").header("Authorization", "Bearer " + jwtNuevo)).andExpect(status().isOk());

        // Reusar el primero = robo: 401 y el segundo, aunque sea el legítimo, también deja de servir
        renovar(primero).andExpect(status().isUnauthorized());
        renovar(segundo).andExpect(status().isUnauthorized());
    }

    @Test
    void cerrarSesionInvalidaElToken() throws Exception {
        String token = login(true).get("tokenRenovacion").asText();
        mvc.perform(post("/api/auth/salir").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(java.util.Map.of("tokenRenovacion", token)))).andExpect(status().isNoContent());
        renovar(token).andExpect(status().isUnauthorized());
    }

    @Test
    void cambiarLaContrasenaCierraLasSesionesDelCelular() throws Exception {
        String token = login(true).get("tokenRenovacion").asText();
        jdbc.update("UPDATE agrocontrol.usuario SET token_version = token_version + 1 WHERE email = 'jefe@agrocontrol.com'");
        try {
            renovar(token).andExpect(status().isUnauthorized());
        } finally {
            jdbc.update("UPDATE agrocontrol.usuario SET token_version = token_version - 1 WHERE email = 'jefe@agrocontrol.com'");
        }
    }
}
