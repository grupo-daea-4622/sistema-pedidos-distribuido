package com.isil.edu.pe.pedidos.reportes.exception;

import com.isil.edu.pe.pedidos.reportes.client.EstadoRevision;
import com.isil.edu.pe.pedidos.reportes.client.PedidosNoDisponibleException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.jdbc.CannotGetJdbcConnectionException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

@RestControllerAdvice
public class ApiExceptionHandler {

  private static final Logger log = LoggerFactory.getLogger(ApiExceptionHandler.class);

  @ExceptionHandler(PedidoNoEncontradoException.class)
  public ProblemDetail pedidoNoEncontrado(PedidoNoEncontradoException e) {
    ProblemDetail problem = ProblemDetail.forStatusAndDetail(HttpStatus.NOT_FOUND, e.getMessage());
    problem.setTitle("Pedido no encontrado");
    return problem;
  }

  @ExceptionHandler(MethodArgumentTypeMismatchException.class)
  public ProblemDetail parametroInvalido(MethodArgumentTypeMismatchException e) {
    String detalle = e.getRequiredType() == EstadoRevision.class
        ? "El estado debe ser PENDIENTE o REVISADO."
        : "El valor de '" + e.getName() + "' no es válido.";
    return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, detalle);
  }

  @ExceptionHandler(PedidosNoDisponibleException.class)
  public ProblemDetail pedidosNoDisponible(PedidosNoDisponibleException e) {
    log.warn("{} Causa: {}", e.getMessage(), String.valueOf(e.getCause()));
    return ProblemDetail.forStatusAndDetail(HttpStatus.SERVICE_UNAVAILABLE, e.getMessage());
  }

  @ExceptionHandler(CannotGetJdbcConnectionException.class)
  public ProblemDetail baseNoDisponible(CannotGetJdbcConnectionException e) {
    log.error("Sin conexión con MySQL", e);
    return ProblemDetail.forStatusAndDetail(HttpStatus.SERVICE_UNAVAILABLE,
        "La base de datos de reportes no está disponible.");
  }
}
