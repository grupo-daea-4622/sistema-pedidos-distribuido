package com.isil.pe.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/** Pedido con su estado de revisión. Mientras está pendiente, observacion y fechaRevision son null. */
public record PedidoRevisionDto(Long pedidoId, String cliente, String productoCodigo, BigDecimal total,
                                boolean revisado, String observacion, LocalDateTime fechaRevision) {
}
