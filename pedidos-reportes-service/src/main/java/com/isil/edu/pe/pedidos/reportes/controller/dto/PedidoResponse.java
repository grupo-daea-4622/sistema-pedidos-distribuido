package com.isil.edu.pe.pedidos.reportes.controller.dto;

import com.isil.edu.pe.pedidos.reportes.service.domain.Pedido;
import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * DTO de respuesta utilizado para exponer un pedido mediante JSON.
 *
 * <p>El {@code record} es apropiado para DTO inmutables cuyo propósito
 * principal es transportar información.</p>
 */
public record PedidoResponse(
    Long id,
    String cliente,
    String productoCodigo,
    String productoNombre,
    BigDecimal precioUnitario,
    int cantidad,
    BigDecimal total,
    LocalDateTime fecha
) {

  /**
   * Convierte una entidad {@link Pedido} en el DTO utilizado
   * por la capa HTTP.
   *
   * @param pedido entidad que se desea transformar
   * @return representación del pedido para la API
   */
  public static PedidoResponse from(Pedido pedido) {
    return new PedidoResponse(
        pedido.id(),
        pedido.cliente(),
        pedido.productoCodigo(),
        pedido.productoNombre(),
        pedido.precioUnitario(),
        pedido.cantidad(),
        pedido.total(),
        pedido.fecha()
    );
  }
}
