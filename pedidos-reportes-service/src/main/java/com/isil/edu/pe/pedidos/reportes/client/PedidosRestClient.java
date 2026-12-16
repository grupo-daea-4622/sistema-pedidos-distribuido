package com.isil.edu.pe.pedidos.reportes.client;

import com.isil.edu.pe.pedidos.reportes.client.dto.PedidoRevision;
import java.util.List;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

/**
 * Consulta las revisiones por HTTP. Este servicio no lee la tabla pedido_revision:
 * pertenece a pedidos-service y su usuario de MySQL no tiene permiso sobre ella.
 */
@Component
public class PedidosRestClient {

  private final RestClient http;

  public PedidosRestClient(@Qualifier("pedidosHttpClient") RestClient http) {
    this.http = http;
  }

  /** Sin estado, devuelve todos los pedidos. */
  public List<PedidoRevision> listarRevisiones(EstadoRevision estado) {
    try {
      List<PedidoRevision> pedidos = http.get()
          .uri(uri -> uri.path("/api/v1/pedidos/revisiones")
              .queryParamIfPresent("estado", Optional.ofNullable(estado)).build())
          .retrieve()
          .body(new ParameterizedTypeReference<List<PedidoRevision>>() { });
      if (pedidos == null) {
        throw new PedidosNoDisponibleException(null);
      }
      return pedidos;
    } catch (RestClientException | IllegalStateException e) {
      // LoadBalancer lanza IllegalStateException cuando Eureka no tiene instancias del servicio.
      throw new PedidosNoDisponibleException(e);
    }
  }
}
