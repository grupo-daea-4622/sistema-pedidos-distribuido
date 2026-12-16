package com.isil.pe;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;

/** pedidos-service figura en el registro pero no atiende; Reportes no figura; Inventario está detenido. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
    "eureka.client.enabled=false",
    "spring.cloud.discovery.client.simple.instances.pedidos-service[0].uri=http://localhost:1",
    "INVENTARIO_ORIGIN=http://localhost:1"
})
class ServicioCaidoTest {

  @LocalServerPort
  private int puerto;

  @ParameterizedTest
  @ValueSource(strings = {"/api/v1/pedidos", "/api/v1/reportes/revisiones", "/api/v1/inventario/productos"})
  void responde503SinTrazas(String ruta) throws Exception {
    try (HttpClient http = HttpClient.newHttpClient()) {
      HttpResponse<String> respuesta = http.send(
          HttpRequest.newBuilder(URI.create("http://localhost:" + puerto + ruta)).build(),
          HttpResponse.BodyHandlers.ofString());

      assertThat(respuesta.statusCode()).isEqualTo(503);
      assertThat(respuesta.body()).doesNotContain("Exception");
    }
  }
}
