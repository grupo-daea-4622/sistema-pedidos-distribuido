package com.isil.pe.error;

import java.net.ConnectException;
import java.net.NoRouteToHostException;
import java.net.SocketTimeoutException;
import java.net.UnknownHostException;
import java.net.http.HttpConnectTimeoutException;
import java.net.http.HttpTimeoutException;
import org.apache.hc.client5.http.ConnectTimeoutException;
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
    if (!seConecto(e)) {
      return noDisponible();
    }
    boolean vencio = tieneCausa(e, SocketTimeoutException.class) || tieneCausa(e, HttpTimeoutException.class);
    String motivo = vencio ? "El servicio tardó demasiado en responder" : "El servicio cortó la conexión sin responder";
    return ProblemDetail.forStatusAndDetail(
        vencio ? HttpStatus.GATEWAY_TIMEOUT : HttpStatus.SERVICE_UNAVAILABLE,
        HttpMethod.GET.equals(solicitud.getHttpMethod())
            ? motivo + "."
            : motivo + " y el resultado no está confirmado. "
                + "Comprobar el pedido y el stock antes de repetir la operación.");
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

  /** Si no hubo conexión, el servicio no recibió nada. Si la hubo, pudo haber procesado la solicitud. */
  private static boolean seConecto(Throwable e) {
    return !(tieneCausa(e, ConnectException.class)
        || tieneCausa(e, ConnectTimeoutException.class)
        || tieneCausa(e, HttpConnectTimeoutException.class)
        || tieneCausa(e, NoRouteToHostException.class)
        || tieneCausa(e, UnknownHostException.class));
  }

  private static boolean tieneCausa(Throwable e, Class<? extends Throwable> tipo) {
    for (Throwable causa = e; causa != null; causa = causa.getCause()) {
      if (tipo.isInstance(causa)) {
        return true;
      }
    }
    return false;
  }
}
