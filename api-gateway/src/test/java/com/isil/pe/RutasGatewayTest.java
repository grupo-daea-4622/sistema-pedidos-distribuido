package com.isil.pe;

import static org.assertj.core.api.Assertions.assertThat;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/**
 * Rutas publicadas, rutas que no deben publicarse y respuestas ante demoras. Un servidor local
 * hace de los tres servicios y guarda lo que recibe.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
    "eureka.client.enabled=false",
    "spring.http.clients.read-timeout=1s"
})
class RutasGatewayTest {

  private static final List<String> RECIBIDAS = new CopyOnWriteArrayList<>();
  private static volatile int estado;
  private static volatile long demora;
  private static volatile boolean corta;
  private static final HttpServer SERVICIO = iniciarServicio();

  @LocalServerPort
  private int puerto;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    String url = "http://localhost:" + SERVICIO.getAddress().getPort();
    registro.add("spring.cloud.discovery.client.simple.instances.pedidos-service[0].uri", () -> url);
    registro.add("spring.cloud.discovery.client.simple.instances.pedidos-reportes-service[0].uri", () -> url);
    registro.add("INVENTARIO_ORIGIN", () -> url);
  }

  @BeforeEach
  void reiniciar() {
    RECIBIDAS.clear();
    estado = 200;
    demora = 0;
    corta = false;
  }

  @AfterAll
  static void cerrar() {
    SERVICIO.stop(0);
  }

  @ParameterizedTest
  @CsvSource({
      "GET,  /api/v1/pedidos,                                    /api/v1/pedidos",
      "POST, /api/v1/pedidos,                                    /api/v1/pedidos",
      "POST, /api/v1/pedidos/7/revisiones,                       /api/v1/pedidos/7/revisiones",
      "GET,  /api/v1/reportes/revisiones?estado=REVISADO,        /pedidos-reportes-service/api/v1/pedidos/revisiones?estado=REVISADO",
      "GET,  /api/v1/reportes/estadisticas/revisiones,           /pedidos-reportes-service/api/v1/pedidos/estadisticas/revisiones",
      "GET,  /api/v1/reportes/7,                                 /pedidos-reportes-service/api/v1/pedidos/7",
      "GET,  /api/v1/reportes?cliente=Ana,                       /pedidos-reportes-service/api/v1/pedidos?cliente=Ana",
      "GET,  /api/v1/reportes/estadisticas/resumen,              /pedidos-reportes-service/api/v1/pedidos/estadisticas/resumen",
      "GET,  /api/v1/inventario/productos,                       /inventario-service/api/inventario/productos",
      "GET,  /api/v1/inventario/productos/codigo/TEC-001/stock,  /inventario-service/api/inventario/productos/codigo/TEC-001/stock"
  })
  void publicaLaRuta(String metodo, String publica, String interna) throws Exception {
    assertThat(llamar(metodo, publica).statusCode()).isEqualTo(200);
    assertThat(RECIBIDAS).containsExactly(metodo + " " + interna);
  }

  @ParameterizedTest
  @CsvSource({
      "POST,   /api/v1/inventario/productos/codigo/TEC-001/reservas",
      "POST,   /inventario-service/api/inventario/productos/codigo/TEC-001/reservas",
      "POST,   /api/v1/inventario/productos/codigo/TEC-001/stock",
      "GET,    /api/v1/pedidos/revisiones",
      "GET,    /api/v1/pedidos/7/revisiones",
      "DELETE, /api/v1/pedidos/7/revisiones",
      "POST,   /api/v1/reportes/revisiones"
  })
  void noPublicaLaRuta(String metodo, String ruta) throws Exception {
    assertThat(llamar(metodo, ruta).statusCode()).isEqualTo(404);
    assertThat(RECIBIDAS).isEmpty();
  }

  @Test
  void siElServicioTardaInformaElTimeoutSinRepetirElPost() throws Exception {
    demora = 2000;

    HttpResponse<String> respuesta = llamar("POST", "/api/v1/pedidos/7/revisiones");

    assertThat(respuesta.statusCode()).isEqualTo(504);
    assertThat(respuesta.body()).contains("resultado no está confirmado").doesNotContain("Exception");
    Thread.sleep(2500);
    assertThat(RECIBIDAS).containsExactly("POST /api/v1/pedidos/7/revisiones");
  }

  /** Repetir un GET duplicaría la espera y la Web cortaría antes de recibir el error. */
  @ParameterizedTest
  @ValueSource(strings = {"GET", "POST"})
  void unaSolicitudQueRecibe503NoSeRepite(String metodo) throws Exception {
    estado = 503;

    assertThat(llamar(metodo, "/api/v1/pedidos").statusCode()).isEqualTo(503);
    assertThat(RECIBIDAS).hasSize(1);
  }

  @Test
  void siElServicioCortaUnPostAvisaQueElResultadoNoEstaConfirmado() throws Exception {
    corta = true;

    HttpResponse<String> respuesta = llamar("POST", "/api/v1/pedidos");

    assertThat(respuesta.statusCode()).isEqualTo(503);
    assertThat(respuesta.body()).contains("resultado no está confirmado").doesNotContain("Exception");
    assertThat(RECIBIDAS).hasSize(1);
  }

  private HttpResponse<String> llamar(String metodo, String ruta) throws Exception {
    HttpRequest.BodyPublisher cuerpo = metodo.equals("POST")
        ? HttpRequest.BodyPublishers.ofString("{\"observacion\":\"Conforme\"}")
        : HttpRequest.BodyPublishers.noBody();
    try (HttpClient http = HttpClient.newHttpClient()) {
      return http.send(HttpRequest.newBuilder(URI.create("http://localhost:" + puerto + ruta))
          .header("Content-Type", "application/json").method(metodo, cuerpo).build(),
          HttpResponse.BodyHandlers.ofString());
    }
  }

  private static HttpServer iniciarServicio() {
    try {
      HttpServer servidor = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
      servidor.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
      servidor.createContext("/", intercambio -> {
        RECIBIDAS.add(intercambio.getRequestMethod() + " " + intercambio.getRequestURI());
        intercambio.getRequestBody().readAllBytes();
        try {
          Thread.sleep(demora);
        } catch (InterruptedException e) {
          Thread.currentThread().interrupt();
        }
        if (corta) {
          intercambio.close();
          return;
        }
        byte[] datos = "{}".getBytes(StandardCharsets.UTF_8);
        intercambio.getResponseHeaders().add("Content-Type", "application/json");
        intercambio.sendResponseHeaders(estado, datos.length);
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
