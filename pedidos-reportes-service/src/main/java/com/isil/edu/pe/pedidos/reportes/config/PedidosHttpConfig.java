package com.isil.edu.pe.pedidos.reportes.config;

import java.net.URI;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.client.loadbalancer.DeferringLoadBalancerInterceptor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

@Configuration
public class PedidosHttpConfig {

  /**
   * Cliente de pedidos-service. El interceptor cambia el nombre del servicio por una instancia
   * registrada en Eureka. Se aplica solo a este cliente para no afectar al de Eureka.
   * Si la URL trae puerto, ya señala un servidor y se usa directo.
   */
  @Bean("pedidosHttpClient")
  RestClient pedidosHttpClient(
      DeferringLoadBalancerInterceptor balanceador,
      @Value("${pedidos.api.base-url}") String url,
      @Value("${pedidos.api.connect-timeout-ms}") long conexion,
      @Value("${pedidos.api.read-timeout-ms}") long lectura) {
    SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
    factory.setConnectTimeout(Duration.ofMillis(conexion));
    factory.setReadTimeout(Duration.ofMillis(lectura));
    RestClient.Builder cliente = RestClient.builder().baseUrl(url).requestFactory(factory);
    if (URI.create(url).getPort() == -1) {
      cliente.requestInterceptor(balanceador);
    }
    return cliente.build();
  }
}
