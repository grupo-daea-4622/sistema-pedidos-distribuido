package com.isil.edu.pe.pedidos.reportes.revision;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.web.servlet.MockMvc;

/** Ninguna instancia de pedidos-service registrada. */
@SpringBootTest(properties = "eureka.client.enabled=false")
@AutoConfigureMockMvc
class PedidosSinInstanciasTest {

  @Autowired
  private MockMvc mvc;

  @ParameterizedTest
  @ValueSource(strings = {"/api/v1/pedidos/revisiones", "/api/v1/pedidos/estadisticas/revisiones"})
  void responde503(String ruta) throws Exception {
    mvc.perform(get(ruta)).andExpect(status().isServiceUnavailable());
  }
}
