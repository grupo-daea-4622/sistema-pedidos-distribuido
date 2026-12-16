package com.isil.pe.exception;

/** El pedido ya tiene una revisión y no admite otra. La API responde 409. */
public class PedidoYaRevisadoException extends PedidoException {

  public PedidoYaRevisadoException(long pedidoId) {
    this(pedidoId, null);
  }

  public PedidoYaRevisadoException(long pedidoId, Throwable cause) {
    super("El pedido con ID " + pedidoId + " ya fue revisado.", cause);
  }
}
