package com.isil.edu.pe.spedidos.client.supervision;

/** pedidos-service rechazó la revisión (400, 404 o 409). El mensaje es el que entrega la API. */
public class RevisionRechazadaException extends RuntimeException {

  private final int status;

  public RevisionRechazadaException(int status, String message, Throwable cause) {
    super(message, cause);
    this.status = status;
  }

  public int getStatus() {
    return status;
  }
}
