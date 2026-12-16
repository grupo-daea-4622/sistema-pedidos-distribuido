package com.isil.pe.controller;

import com.isil.pe.entity.EstadoRevision;
import com.isil.pe.exception.PedidoException;
import com.isil.pe.exception.PedidoNoEncontradoException;
import com.isil.pe.exception.PedidoYaRevisadoException;
import com.isil.pe.inventario.InventarioNoDisponibleException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.transaction.CannotCreateTransactionException;
import org.springframework.transaction.TransactionException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

@RestControllerAdvice
public class PedidoApiAdvice {

  private static final Logger log = LoggerFactory.getLogger(PedidoApiAdvice.class);

  @ExceptionHandler(PedidoException.class)
  ProblemDetail negocio(PedidoException e) {
    return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, e.getMessage());
  }

  @ExceptionHandler(PedidoNoEncontradoException.class)
  ProblemDetail noEncontrado(PedidoNoEncontradoException e) {
    return ProblemDetail.forStatusAndDetail(HttpStatus.NOT_FOUND, e.getMessage());
  }

  @ExceptionHandler(PedidoYaRevisadoException.class)
  ProblemDetail yaRevisado(PedidoYaRevisadoException e) {
    return ProblemDetail.forStatusAndDetail(HttpStatus.CONFLICT, e.getMessage());
  }

  @ExceptionHandler(MethodArgumentTypeMismatchException.class)
  ProblemDetail parametroInvalido(MethodArgumentTypeMismatchException e) {
    String detalle = e.getRequiredType() == EstadoRevision.class
        ? "El estado debe ser PENDIENTE o REVISADO."
        : "El valor de '" + e.getName() + "' no es válido.";
    return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, detalle);
  }

  @ExceptionHandler(HttpMessageNotReadableException.class)
  ProblemDetail cuerpoInvalido(HttpMessageNotReadableException e) {
    return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, "El cuerpo JSON falta o no es válido.");
  }

  @ExceptionHandler(InventarioNoDisponibleException.class)
  ProblemDetail inventario(InventarioNoDisponibleException e) {
    return ProblemDetail.forStatusAndDetail(HttpStatus.SERVICE_UNAVAILABLE,
        "Inventario no disponible; si se inició una reserva, comprobar su resultado antes de repetir.");
  }

  /** No hubo conexión con MySQL, así que la operación no llegó a empezar ni se reservó stock. */
  @ExceptionHandler(CannotCreateTransactionException.class)
  ProblemDetail baseNoDisponible(CannotCreateTransactionException e) {
    log.error("No se pudo abrir la transacción", e);
    return ProblemDetail.forStatusAndDetail(HttpStatus.SERVICE_UNAVAILABLE,
        "La base de datos de pedidos no está disponible. No se realizó ningún cambio.");
  }

  /**
   * MySQL falló con la operación en curso. La transacción local se revierte, pero una reserva
   * de stock ya confirmada por Inventario no.
   */
  @ExceptionHandler({DataAccessException.class, TransactionException.class})
  ProblemDetail errorDePersistencia(RuntimeException e) {
    log.error("Falló la persistencia", e);
    return ProblemDetail.forStatusAndDetail(HttpStatus.INTERNAL_SERVER_ERROR,
        "La base de datos falló y la operación no se confirmó. Comprobar el pedido y el stock antes de repetir.");
  }
}
