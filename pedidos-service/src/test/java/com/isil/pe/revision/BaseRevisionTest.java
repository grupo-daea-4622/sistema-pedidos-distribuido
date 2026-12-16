package com.isil.pe.revision;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

/**
 * Datos y consultas comunes. Las pruebas no llevan @Transactional: así el servicio abre y
 * confirma su propia transacción, y cada consulta de verificación lee lo que quedó en la base.
 */
@SpringBootTest
@ActiveProfiles("prueba")
abstract class BaseRevisionTest {

  @Autowired
  protected JdbcTemplate jdbc;

  @BeforeEach
  void vaciarBaseDePrueba() {
    String base = jdbc.queryForObject("SELECT DATABASE()", String.class);
    assertThat(base).as("las pruebas borran datos: solo pueden usar una base de prueba").endsWith("prueba");
    jdbc.update("DELETE FROM pedido_revision");
    jdbc.update("DELETE FROM pedido");
  }

  protected long crearPedidoPendiente(String cliente) {
    jdbc.update("""
        INSERT INTO pedido (cliente, producto_codigo, producto_nombre, precio_unitario, cantidad, total, fecha)
        VALUES (?, 'TEC-001', 'Teclado', ?, 2, ?, ?)
        """, cliente, new BigDecimal("120.00"), new BigDecimal("240.00"), LocalDateTime.now());
    return jdbc.queryForObject("SELECT MAX(id) FROM pedido", Long.class);
  }

  protected boolean estaRevisado(long pedidoId) {
    return Boolean.TRUE.equals(jdbc.queryForObject("SELECT revisado FROM pedido WHERE id = ?", Boolean.class, pedidoId));
  }

  protected List<Map<String, Object>> revisionesDe(long pedidoId) {
    return jdbc.queryForList("SELECT observacion, fecha_revision FROM pedido_revision WHERE pedido_id = ?", pedidoId);
  }
}
