package com.isil.pe.exception;

/** El pedido indicado no existe. La API responde 404. */
public class PedidoNoEncontradoException extends PedidoException {

  public PedidoNoEncontradoException(long pedidoId) {
    super("No existe el pedido con ID " + pedidoId + ".");
  }
}
