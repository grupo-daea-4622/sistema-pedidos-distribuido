package com.isil.pe.controller.dto;

import com.isil.pe.entity.Pedido;
import java.math.BigDecimal;
import java.time.LocalDateTime;

public record PedidoDto(Long id, String cliente, String productoCodigo, String productoNombre,
                        BigDecimal precioUnitario, int cantidad, BigDecimal total, LocalDateTime fecha) {
 public static PedidoDto from(Pedido p) {
    return new PedidoDto(p.getId(), p.getCliente(), p.getProductoCodigo(), p.getProductoNombre(), p.getPrecioUnitario(),
        p.getCantidad(), p.getTotal(), p.getFecha());
  }
}
