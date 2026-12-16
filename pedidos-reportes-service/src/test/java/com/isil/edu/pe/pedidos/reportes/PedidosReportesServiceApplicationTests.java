package com.isil.edu.pe.pedidos.reportes;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

// Con Eureka activo, la prueba daría de baja al servicio real si está en ejecución.
@SpringBootTest(properties = "eureka.client.enabled=false")
class PedidosReportesServiceApplicationTests {

	@Test
	void contextLoads() {
	}

}
