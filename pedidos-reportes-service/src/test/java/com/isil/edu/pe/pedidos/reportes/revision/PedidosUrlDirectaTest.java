package com.isil.edu.pe.pedidos.reportes.revision;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** PEDIDOS_URL con host y puerto: se llama directo, sin buscar el nombre en Eureka. */
@SpringBootTest(properties = "eureka.client.enabled=false")
@AutoConfigureMockMvc
class PedidosUrlDirectaTest {

  private static final ServidorPedidos PEDIDOS = new ServidorPedidos();

  @Autowired
  private MockMvc mvc;

  @DynamicPropertySource
  static void propiedades(DynamicPropertyRegistry registro) {
    registro.add("PEDIDOS_URL", PEDIDOS::url);
  }

  @AfterAll
  static void cerrarServidor() {
    PEDIDOS.close();
  }

  @Test
  void consultaLaUrlConfigurada() throws Exception {
    mvc.perform(get("/api/v1/pedidos/revisiones")).andExpect(status().isOk());
  }
}
