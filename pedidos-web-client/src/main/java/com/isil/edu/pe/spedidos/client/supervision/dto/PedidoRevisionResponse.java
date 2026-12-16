package com.isil.edu.pe.spedidos.client.supervision.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
public class PedidoRevisionResponse {

  private static final DateTimeFormatter FORMATO = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");

  private Long pedidoId;
  private String cliente;
  private String productoCodigo;
  private BigDecimal total;
  private boolean revisado;
  private String observacion;
  private LocalDateTime fechaRevision;

  /** Fecha para mostrar en la vista. Vacía mientras el pedido está pendiente. */
  public String getFechaRevisionTexto() {
    return fechaRevision == null ? "" : fechaRevision.format(FORMATO);
  }
}
