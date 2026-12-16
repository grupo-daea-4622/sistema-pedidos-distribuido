package com.isil.edu.pe.spedidos.client.inventario.dto;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Estructura de error publicada por inventario-service.
 */
@AllArgsConstructor
@NoArgsConstructor
@Getter
@Setter
public class ApiError {

  private int status;
  private String error;
  private String message;
  private String path;
  private String timestamp;

}
