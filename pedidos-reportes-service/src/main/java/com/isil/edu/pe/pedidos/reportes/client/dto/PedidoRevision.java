package com.isil.edu.pe.pedidos.reportes.client.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/** Pedido con su estado de revisión, tal como lo entrega pedidos-service. */
public record PedidoRevision(
    Long pedidoId,
    String cliente,
    String productoCodigo,
    BigDecimal total,
    boolean revisado,
    String observacion,
    LocalDateTime fechaRevision
) { }
