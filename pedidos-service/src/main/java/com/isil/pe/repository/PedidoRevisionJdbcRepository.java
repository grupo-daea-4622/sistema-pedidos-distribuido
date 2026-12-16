package com.isil.pe.repository;

import com.isil.pe.dto.PedidoRevisionDto;
import com.isil.pe.entity.EstadoRevision;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Repository;

/**
 * Acceso JDBC a la revisión de pedidos. Todas las sentencias usan parámetros.
 * Las transacciones las define PedidoRevisionService.
 */
@Repository
public class PedidoRevisionJdbcRepository {

  private static final String SELECT_REVISIONES = """
      SELECT p.id, p.cliente, p.producto_codigo, p.total, p.revisado, r.observacion, r.fecha_revision
        FROM pedido p
        LEFT JOIN pedido_revision r ON r.pedido_id = p.id
      """;

  private static final RowMapper<PedidoRevisionDto> FILA = (rs, n) -> new PedidoRevisionDto(
      rs.getLong("id"),
      rs.getString("cliente"),
      rs.getString("producto_codigo"),
      rs.getBigDecimal("total"),
      rs.getBoolean("revisado"),
      rs.getString("observacion"),
      rs.getObject("fecha_revision", LocalDateTime.class));

  private final JdbcTemplate jdbcTemplate;

  public PedidoRevisionJdbcRepository(JdbcTemplate jdbcTemplate) {
    this.jdbcTemplate = jdbcTemplate;
  }

  /**
   * Marca el pedido solo si sigue pendiente. La condición está en el propio UPDATE: si llegan
   * dos solicitudes a la vez, la segunda espera el bloqueo de la fila y ya no cumple la condición.
   *
   * @return 1 si el pedido cambió; 0 si no existe o ya estaba revisado
   */
  public int marcarRevisado(long pedidoId) {
    return jdbcTemplate.update("UPDATE pedido SET revisado = TRUE WHERE id = ? AND revisado = FALSE", pedidoId);
  }

  public void insertarRevision(long pedidoId, String observacion, LocalDateTime fechaRevision) {
    jdbcTemplate.update("INSERT INTO pedido_revision (pedido_id, observacion, fecha_revision) VALUES (?, ?, ?)",
        pedidoId, observacion, fechaRevision);
  }

  public boolean existePedido(long pedidoId) {
    Integer filas = jdbcTemplate.queryForObject("SELECT COUNT(*) FROM pedido WHERE id = ?", Integer.class, pedidoId);
    return filas != null && filas > 0;
  }

  /** Lista los pedidos con su revisión, del más reciente al más antiguo. Sin estado, devuelve todos. */
  public List<PedidoRevisionDto> listar(EstadoRevision estado) {
    if (estado == null) {
      return jdbcTemplate.query(SELECT_REVISIONES + " ORDER BY p.id DESC", FILA);
    }
    return jdbcTemplate.query(SELECT_REVISIONES + " WHERE p.revisado = ? ORDER BY p.id DESC", FILA,
        estado == EstadoRevision.REVISADO);
  }
}
