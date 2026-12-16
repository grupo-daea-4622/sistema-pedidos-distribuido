package com.isil.edu.pe.spedidos.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.flash;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.model;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.redirectedUrl;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.view;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;

/** Pantalla de supervisión contra un Gateway simulado por HTTP: roles, CSRF, PRG y errores. */
@SpringBootTest
@ActiveProfiles("test")
class SupervisionControllerTest {

  private static final String PEDIDOS = """
      [{"pedidoId":7,"cliente":"Ana Torres","productoCodigo":"TEC-001","total":120.00,"revisado":false,
        "observacion":null,"fechaRevision":null}]
      """;
  private static final String RESUMEN = """
      {"totalPedidos":1,"totalRevisados":0,"totalPendientes":1,"porcentajeRevisado":0}
      """;

  private static final List<String> RECIBIDAS = new CopyOnWriteArrayList<>();
  private static volatile int estadoRevision;
  private static volatile String cuerpoRevision;
  private static final HttpServer GATEWAY = iniciarGateway();

  private MockMvc mvc;

  @Autowired
  private WebApplicationContext context;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("services.gateway.base-url", () -> "http://localhost:" + GATEWAY.getAddress().getPort());
  }

  @BeforeEach
  void preparar() {
    mvc = MockMvcBuilders.webAppContextSetup(context).apply(springSecurity()).build();
    RECIBIDAS.clear();
    estadoRevision = 201;
    cuerpoRevision = "{\"pedidoId\":7,\"revisado\":true}";
  }

  @AfterAll
  static void cerrar() {
    GATEWAY.stop(0);
  }

  @Test
  void sinSesionPideIniciarla() throws Exception {
    mvc.perform(get("/supervision/pedidos")).andExpect(status().is3xxRedirection());
    assertThat(RECIBIDAS).isEmpty();
  }

  @Test
  void consultaVeLaListaYElResumen() throws Exception {
    mvc.perform(get("/supervision/pedidos").param("estado", "PENDIENTE").with(user("consulta").roles("CONSULTA")))
        .andExpect(status().isOk())
        .andExpect(view().name("supervision-pedidos"))
        .andExpect(model().attribute("pedidos", hasSize(1)))
        .andExpect(model().attributeExists("resumen"));

    assertThat(RECIBIDAS).containsExactly(
        "GET /api/v1/reportes/revisiones?estado=PENDIENTE ", "GET /api/v1/reportes/estadisticas/revisiones ");
  }

  @Test
  void consultaNoPuedeRevisar() throws Exception {
    mvc.perform(revision().with(user("consulta").roles("CONSULTA")).with(csrf())).andExpect(status().isForbidden());
    assertThat(RECIBIDAS).isEmpty();
  }

  @Test
  void sinTokenCsrfNoSeRevisa() throws Exception {
    mvc.perform(revision().with(user("operador").roles("OPERADOR"))).andExpect(status().isForbidden());
    assertThat(RECIBIDAS).isEmpty();
  }

  @Test
  void operadorRevisaYSeRedirige() throws Exception {
    mvc.perform(revision().with(user("operador").roles("OPERADOR")).with(csrf()))
        .andExpect(status().isFound())
        .andExpect(redirectedUrl("/supervision/pedidos"))
        .andExpect(flash().attribute("exito", "Pedido #7 revisado correctamente."));

    assertThat(RECIBIDAS).containsExactly("POST /api/v1/pedidos/7/revisiones {\"observacion\":\"Conforme\"}");
  }

  @ParameterizedTest
  @CsvSource({"400, La observación es obligatoria.", "404, No existe el pedido con ID 7.",
      "409, El pedido con ID 7 ya fue revisado."})
  void elRechazoMuestraElMensajeDeLaApi(int estado, String mensaje) throws Exception {
    estadoRevision = estado;
    cuerpoRevision = "{\"status\":" + estado + ",\"detail\":\"" + mensaje + "\"}";

    mvc.perform(revision().with(user("operador").roles("OPERADOR")).with(csrf()))
        .andExpect(status().is(estado))
        .andExpect(view().name("supervision-pedidos"))
        .andExpect(model().attribute("error", mensaje))
        .andExpect(model().attribute("observacionIngresada", "Conforme"));
  }

  @ParameterizedTest
  @CsvSource({"500", "503", "504"})
  void sinConfirmacionAvisaYNoRepiteElPost(int estado) throws Exception {
    estadoRevision = estado;
    cuerpoRevision = "{\"detail\":\"java.sql.SQLException: detalle interno\"}";

    mvc.perform(revision().with(user("operador").roles("OPERADOR")).with(csrf()))
        .andExpect(status().isServiceUnavailable())
        .andExpect(model().attribute("error", containsString("No se pudo confirmar la revisión del pedido 7")));

    assertThat(RECIBIDAS).filteredOn(solicitud -> solicitud.startsWith("POST")).hasSize(1);
  }

  private static MockHttpServletRequestBuilder revision() {
    return post("/supervision/pedidos/{id}/revisar", 7).param("observacion", "Conforme");
  }

  private static HttpServer iniciarGateway() {
    try {
      HttpServer servidor = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
      servidor.createContext("/", intercambio -> {
        String ruta = intercambio.getRequestURI().toString();
        String recibido = new String(intercambio.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
        RECIBIDAS.add(intercambio.getRequestMethod() + " " + ruta + " " + recibido);
        boolean esRevision = intercambio.getRequestMethod().equals("POST");
        String cuerpo = esRevision ? cuerpoRevision : ruta.contains("estadisticas") ? RESUMEN : PEDIDOS;
        byte[] datos = cuerpo.getBytes(StandardCharsets.UTF_8);
        intercambio.getResponseHeaders().add("Content-Type", "application/json");
        intercambio.sendResponseHeaders(esRevision ? estadoRevision : 200, datos.length);
        intercambio.getResponseBody().write(datos);
        intercambio.close();
      });
      servidor.start();
      return servidor;
    } catch (IOException e) {
      throw new IllegalStateException(e);
    }
  }
}
