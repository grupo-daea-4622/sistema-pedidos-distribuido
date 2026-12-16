package com.isil.pe.config;

import org.apache.hc.client5.http.impl.classic.HttpClientBuilder;
import org.springframework.boot.http.client.HttpComponentsClientHttpRequestFactoryBuilder;
import org.springframework.boot.http.client.autoconfigure.ClientHttpRequestFactoryBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class GatewayHttpConfig {

  /**
   * Apache HttpClient repite por su cuenta algunas solicitudes, por ejemplo un GET que recibe 503.
   * El Gateway envía cada solicitud una sola vez, para que su tiempo de espera sea el configurado.
   */
  @Bean
  ClientHttpRequestFactoryBuilderCustomizer<HttpComponentsClientHttpRequestFactoryBuilder> sinReintentos() {
    return builder -> builder.withHttpClientCustomizer(HttpClientBuilder::disableAutomaticRetries);
  }
}
