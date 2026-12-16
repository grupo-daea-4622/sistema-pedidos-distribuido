package com.isil.edu.pe.pedidos.reportes.client;

/** No se obtuvo una respuesta válida de pedidos-service. La API responde 503. */
public class PedidosNoDisponibleException extends RuntimeException {

  public PedidosNoDisponibleException(Throwable cause) {
    super("pedidos-service no está disponible. Intente la consulta más tarde.", cause);
  }
}
