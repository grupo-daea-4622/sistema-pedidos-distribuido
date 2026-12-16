package com.isil.edu.pe.spedidos.client.inventario.dto;

import java.math.BigDecimal;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Contrato recibido desde GET /inventario/productos.
 */
@AllArgsConstructor
@NoArgsConstructor
@Getter
@Setter
public class ProductoInventarioResponse {

  private Long id;
  private String codigo;
  private String nombre;
  private BigDecimal precio;
  private int stock;
  private Long version;

}
