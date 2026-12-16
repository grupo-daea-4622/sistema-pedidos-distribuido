package com.isil.pe.revision;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.nullValue;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.isil.pe.inventario.InventarioClient;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

/** Contrato HTTP de la revisión: rutas, estados y JSON. */
@AutoConfigureMockMvc
class PedidoRevisionApiTest extends BaseRevisionTest {

  @Autowired
  private MockMvc mvc;

  @MockitoBean
  private InventarioClient inventario;

  @AfterEach
  void revisarNuncaLlamaAInventario() {
    verifyNoInteractions(inventario);
  }

  @Test
  void revisionValidaResponde201ConElContrato() throws Exception {
    long id = crearPedidoPendiente("Rosa Quispe");

    revisar(id, "{\"observacion\":\"Conforme\"}")
        .andExpect(status().isCreated())
        .andExpect(jsonPath("$.length()").value(4))
        .andExpect(jsonPath("$.pedidoId").value(id))
        .andExpect(jsonPath("$.revisado").value(true))
        .andExpect(jsonPath("$.observacion").value("Conforme"))
        .andExpect(jsonPath("$.fechaRevision").isNotEmpty());
  }

  @Test
  void revisionDuplicadaResponde409YConservaLaPrimera() throws Exception {
    long id = crearPedidoPendiente("Luis Rojas");
    revisar(id, "{\"observacion\":\"Primera\"}").andExpect(status().isCreated());

    revisar(id, "{\"observacion\":\"Segunda\"}")
        .andExpect(status().isConflict())
        .andExpect(jsonPath("$.detail").value("El pedido con ID " + id + " ya fue revisado."));

    assertThat(revisionesDe(id)).singleElement()
        .satisfies(fila -> assertThat(fila.get("observacion")).isEqualTo("Primera"));
  }

  @ParameterizedTest
  @ValueSource(strings = {"{\"observacion\":\"\"}", "{\"observacion\":\"   \"}", "{}", "", "no es json"})
  void observacionAusenteOVaciaResponde400SinCambios(String cuerpo) throws Exception {
    long id = crearPedidoPendiente("Ana Torres");

    revisar(id, cuerpo).andExpect(status().isBadRequest()).andExpect(jsonPath("$.detail").isNotEmpty());

    assertThat(estaRevisado(id)).isFalse();
    assertThat(revisionesDe(id)).isEmpty();
  }

  @Test
  void observacionDe250CaracteresEsElMaximo() throws Exception {
    long id = crearPedidoPendiente("Ana Torres");

    revisar(id, "{\"observacion\":\"" + "x".repeat(251) + "\"}").andExpect(status().isBadRequest());
    revisar(id, "{\"observacion\":\"" + "x".repeat(250) + "\"}").andExpect(status().isCreated());
  }

  @Test
  void pedidoInexistenteResponde404() throws Exception {
    revisar(99999999, "{\"observacion\":\"Conforme\"}")
        .andExpect(status().isNotFound())
        .andExpect(jsonPath("$.detail", containsString("99999999")));
  }

  @ParameterizedTest
  @ValueSource(strings = {"0", "-1", "abc"})
  void idInvalidoResponde400(String id) throws Exception {
    revisar(id, "{\"observacion\":\"Conforme\"}").andExpect(status().isBadRequest());
  }

  @Test
  void listadoFiltraPorEstado() throws Exception {
    long revisado = crearPedidoPendiente("Rosa Quispe");
    long pendiente = crearPedidoPendiente("Luis Rojas");
    revisar(revisado, "{\"observacion\":\"Conforme\"}").andExpect(status().isCreated());

    mvc.perform(get("/api/v1/pedidos/revisiones")).andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(2));
    mvc.perform(get("/api/v1/pedidos/revisiones").param("estado", "REVISADO")).andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(1))
        .andExpect(jsonPath("$[0].pedidoId").value(revisado))
        .andExpect(jsonPath("$[0].observacion").value("Conforme"))
        .andExpect(jsonPath("$[0].fechaRevision").isNotEmpty());
    mvc.perform(get("/api/v1/pedidos/revisiones").param("estado", "PENDIENTE")).andExpect(status().isOk())
        .andExpect(jsonPath("$.length()").value(1))
        .andExpect(jsonPath("$[0].pedidoId").value(pendiente))
        .andExpect(jsonPath("$[0].cliente").value("Luis Rojas"))
        .andExpect(jsonPath("$[0].productoCodigo").value("TEC-001"))
        .andExpect(jsonPath("$[0].total").value(240.00))
        .andExpect(jsonPath("$[0].revisado").value(false))
        .andExpect(jsonPath("$[0].observacion", nullValue()))
        .andExpect(jsonPath("$[0].fechaRevision", nullValue()));
  }

  @Test
  void estadoDesconocidoResponde400() throws Exception {
    mvc.perform(get("/api/v1/pedidos/revisiones").param("estado", "ANULADO"))
        .andExpect(status().isBadRequest())
        .andExpect(jsonPath("$.detail").value("El estado debe ser PENDIENTE o REVISADO."));
  }

  private ResultActions revisar(Object id, String cuerpo) throws Exception {
    return mvc.perform(post("/api/v1/pedidos/{id}/revisiones", id)
        .contentType(MediaType.APPLICATION_JSON).content(cuerpo));
  }
}
