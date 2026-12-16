package com.isil.edu.pe.pedidos.reportes.revision;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Consultas de revisiones contra un pedidos-service simulado por HTTP. El registro de Eureka
 * se reemplaza por una lista fija, así que también se prueba la resolución por nombre.
 */
@SpringBootTest(properties = "eureka.client.enabled=false")
@AutoConfigureMockMvc
class RevisionReporteApiTest {

  private static final ServidorPedidos PEDIDOS = new ServidorPedidos();

  private static final String TRES_PEDIDOS = """
      [{"pedidoId":3,"cliente":"Ana Torres","productoCodigo":"LAP-001","total":3500.00,"revisado":false,
        "observacion":null,"fechaRevision":null},
       {"pedidoId":2,"cliente":"Luis Rojas","productoCodigo":"TEC-001","total":120.00,"revisado":true,
        "observacion":"Conforme","fechaRevision":"2026-12-16T10:15:30.123456"},
       {"pedidoId":1,"cliente":"Rosa Quispe","productoCodigo":"TEC-001","total":240.00,"revisado":true,
        "observacion":"Revisado","fechaRevision":"2026-12-16T10:10:00"}]
      """;

  @Autowired
  private MockMvc mvc;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("spring.cloud.discovery.client.simple.instances.pedidos-service[0].uri", PEDIDOS::url);
  }

  @BeforeEach
  void reiniciarServidor() {
    PEDIDOS.estado = 200;
    PEDIDOS.cuerpo = TRES_PEDIDOS;
    PEDIDOS.solicitudes.clear();
  }

  @AfterAll
  static void cerrarServidor() {
    PEDIDOS.close();
  }

  @Test
  void listadoSinFiltroConservaElContratoDePedidos() throws Exception {
    mvc.perform(get("/api/v1/pedidos/revisiones")).andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(3))
        .andExpect(jsonPath("$[0].length()").value(7))
        .andExpect(jsonPath("$[0].pedidoId").value(3))
        .andExpect(jsonPath("$[0].observacion", nullValue()))
        .andExpect(jsonPath("$[0].fechaRevision", nullValue()))
        .andExpect(jsonPath("$[1].observacion").value("Conforme"))
        .andExpect(jsonPath("$[1].fechaRevision").value("2026-12-16T10:15:30.123456"));

    assertThat(PEDIDOS.solicitudes).containsExactly("GET /api/v1/pedidos/revisiones");
  }

  @ParameterizedTest
  @ValueSource(strings = {"REVISADO", "PENDIENTE"})
  void elFiltroSeEnviaAPedidos(String estado) throws Exception {
    mvc.perform(get("/api/v1/pedidos/revisiones").param("estado", estado)).andExpect(status().isOk());

    assertThat(PEDIDOS.solicitudes).containsExactly("GET /api/v1/pedidos/revisiones?estado=" + estado);
  }

  @Test
  void estadoDesconocidoResponde400SinLlamarAPedidos() throws Exception {
    mvc.perform(get("/api/v1/pedidos/revisiones").param("estado", "ANULADO"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.detail").value("El estado debe ser PENDIENTE o REVISADO."));

    assertThat(PEDIDOS.solicitudes).isEmpty();
  }

  @Test
  void resumenCalculaTotalesYPorcentajeConUnaConsultaSinFiltro() throws Exception {
    mvc.perform(get("/api/v1/pedidos/estadisticas/revisiones")).andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(4))
        .andExpect(jsonPath("$.totalPedidos").value(3))
        .andExpect(jsonPath("$.totalRevisados").value(2))
        .andExpect(jsonPath("$.totalPendientes").value(1))
        .andExpect(jsonPath("$.porcentajeRevisado").value(66.67));

    assertThat(PEDIDOS.solicitudes).containsExactly("GET /api/v1/pedidos/revisiones");
  }

  @Test
  void resumenSinPedidosDevuelveCeros() throws Exception {
    PEDIDOS.cuerpo = "[]";

    mvc.perform(get("/api/v1/pedidos/estadisticas/revisiones")).andExpect(status().isOk())
        .andExpect(jsonPath("$.totalPedidos").value(0))
        .andExpect(jsonPath("$.totalRevisados").value(0))
        .andExpect(jsonPath("$.totalPendientes").value(0))
        .andExpect(jsonPath("$.porcentajeRevisado").value(0));
  }

  @ParameterizedTest
  @ValueSource(strings = {"/api/v1/pedidos/revisiones", "/api/v1/pedidos/estadisticas/revisiones"})
  void siPedidosFallaResponde503(String ruta) throws Exception {
    PEDIDOS.estado = 500;
    PEDIDOS.cuerpo = "{\"detail\":\"detalle interno\"}";

    mvc.perform(get(ruta)).andExpect(status().isServiceUnavailable())
        .andExpect(jsonPath("$.detail").value("pedidos-service no está disponible. Intente la consulta más tarde."));
  }
}
