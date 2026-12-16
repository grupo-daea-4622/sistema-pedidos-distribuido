package com.isil.edu.pe.spedidos.client.supervision;

import com.isil.edu.pe.spedidos.client.supervision.dto.PedidoRevisionResponse;
import com.isil.edu.pe.spedidos.client.supervision.dto.ResumenRevisionesResponse;
import com.isil.edu.pe.spedidos.client.supervision.dto.RevisarPedidoRequest;
import java.util.List;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.ProblemDetail;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;

/** Consulta y registra revisiones a través del Gateway. */
@Component
public class SupervisionClient {

  private static final String CONSULTA_NO_DISPONIBLE =
      "No fue posible consultar las revisiones. Intente nuevamente en unos segundos.";

  private final RestClient http;

  public SupervisionClient(@Qualifier("pedidosGatewayClient") RestClient http) {
    this.http = http;
  }

  /** Un estado nulo o vacío devuelve todos los pedidos. */
  public List<PedidoRevisionResponse> listar(String estado) {
    Optional<String> filtro = Optional.ofNullable(estado).filter(valor -> !valor.isBlank());
    try {
      List<PedidoRevisionResponse> pedidos = http.get()
          .uri(uri -> uri.path("/api/v1/reportes/revisiones").queryParamIfPresent("estado", filtro).build())
          .retrieve()
          .body(new ParameterizedTypeReference<List<PedidoRevisionResponse>>() { });
      return exigir(pedidos);
    } catch (RestClientResponseException e) {
      if (e.getStatusCode().value() == 400) {
        throw rechazo(e);
      }
      throw new SupervisionNoDisponibleException(CONSULTA_NO_DISPONIBLE, e);
    } catch (RestClientException e) {
      throw new SupervisionNoDisponibleException(CONSULTA_NO_DISPONIBLE, e);
    }
  }

  public ResumenRevisionesResponse obtenerResumen() {
    try {
      return exigir(http.get().uri("/api/v1/reportes/estadisticas/revisiones")
          .retrieve().body(ResumenRevisionesResponse.class));
    } catch (RestClientException e) {
      throw new SupervisionNoDisponibleException(CONSULTA_NO_DISPONIBLE, e);
    }
  }

  /** Envía la revisión una sola vez. Si no hay respuesta, pudo haberse guardado: no se reintenta. */
  public void revisar(long pedidoId, String observacion) {
    try {
      http.post().uri("/api/v1/pedidos/{id}/revisiones", pedidoId)
          .body(new RevisarPedidoRequest(observacion))
          .retrieve()
          .toBodilessEntity();
    } catch (RestClientResponseException e) {
      int status = e.getStatusCode().value();
      if (status == 400 || status == 404 || status == 409) {
        throw rechazo(e);
      }
      throw sinConfirmar(pedidoId, e);
    } catch (RestClientException e) {
      throw sinConfirmar(pedidoId, e);
    }
  }

  private static <T> T exigir(T respuesta) {
    if (respuesta == null) {
      throw new SupervisionNoDisponibleException(CONSULTA_NO_DISPONIBLE, null);
    }
    return respuesta;
  }

  private static SupervisionNoDisponibleException sinConfirmar(long pedidoId, RestClientException e) {
    return new SupervisionNoDisponibleException("No se pudo confirmar la revisión del pedido " + pedidoId
        + ". Compruebe su estado en la lista antes de repetirla.", e);
  }

  private static RevisionRechazadaException rechazo(RestClientResponseException e) {
    String mensaje = "La solicitud no es válida.";
    try {
      ProblemDetail problema = e.getResponseBodyAs(ProblemDetail.class);
      if (problema != null && problema.getDetail() != null) {
        mensaje = problema.getDetail();
      }
    } catch (RuntimeException ignored) {
      // El cuerpo no es un ProblemDetail: se usa el mensaje general.
    }
    return new RevisionRechazadaException(e.getStatusCode().value(), mensaje, e);
  }
}
