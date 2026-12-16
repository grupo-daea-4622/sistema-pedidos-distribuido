package com.isil.edu.pe.spedidos.controller.dto;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
public class PedidoDto {

  private Long id;

  private String cliente;

  private String productoCodigo;

  private String productoNombre;

  private BigDecimal precioUnitario;

  private int cantidad;

  private BigDecimal total;

  private LocalDateTime fecha;

}
