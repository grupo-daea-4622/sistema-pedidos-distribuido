package com.isil.edu.pe.spedidos.config;

import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;

@Configuration
public class PedidosHttpConfig {

  @Bean("pedidosGatewayClient")
  RestClient pedidosGatewayClient(
      @Value("${services.gateway.base-url}") String url,
      @Value("${services.gateway.connect-timeout-ms}") long conexion,
      @Value("${services.gateway.read-timeout-ms}") long lectura) {
    var factory = new SimpleClientHttpRequestFactory();
    factory.setConnectTimeout(Duration.ofMillis(conexion));
    factory.setReadTimeout(Duration.ofMillis(lectura));
    return RestClient.builder().baseUrl(url).requestFactory(factory).build();
  }

}
