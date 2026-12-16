package com.isil.pe.error;

import java.net.SocketTimeoutException;
import java.net.http.HttpConnectTimeoutException;
import java.net.http.HttpTimeoutException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.client.HttpServerErrorException;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.context.request.ServletWebRequest;

/**
 * Traduce los fallos de comunicación con un servicio. Sin esta clase, el Gateway responde 500.
 * No reintenta: solo informa el resultado.
 */
@RestControllerAdvice
public class GatewayErrorAdvice {

  private static final Logger log = LoggerFactory.getLogger(GatewayErrorAdvice.class);

  @ExceptionHandler(ResourceAccessException.class)
  ProblemDetail sinRespuesta(ResourceAccessException e, ServletWebRequest solicitud) {
    log.warn("Sin respuesta para {} {}: {}", solicitud.getHttpMethod(),
        solicitud.getRequest().getRequestURI(), e.getMessage());
    if (!venceLaLectura(e)) {
      return noDisponible();
    }
    return ProblemDetail.forStatusAndDetail(HttpStatus.GATEWAY_TIMEOUT,
        HttpMethod.GET.equals(solicitud.getHttpMethod())
            ? "El servicio tardó demasiado en responder."
            : "El servicio tardó demasiado en responder y el resultado no está confirmado. "
                + "Comprobar el pedido antes de repetir la operación.");
  }

  /** La lanza LoadBalancer cuando Eureka no tiene instancias UP. Los errores del servicio se reenvían sin cambios. */
  @ExceptionHandler(HttpServerErrorException.class)
  ProblemDetail sinInstancias(HttpServerErrorException e) {
    return noDisponible();
  }

  private static ProblemDetail noDisponible() {
    return ProblemDetail.forStatusAndDetail(HttpStatus.SERVICE_UNAVAILABLE,
        "El servicio solicitado no está disponible.");
  }

  /** Si vence la conexión, el servicio no recibió nada. Si vence la lectura, pudo haber procesado la solicitud. */
  private static boolean venceLaLectura(Throwable e) {
    for (Throwable causa = e; causa != null; causa = causa.getCause()) {
      if (causa instanceof HttpConnectTimeoutException) {
        return false;
      }
      if (causa instanceof SocketTimeoutException || causa instanceof HttpTimeoutException) {
        return !String.valueOf(causa.getMessage()).toLowerCase().contains("connect");
      }
    }
    return false;
  }
}
