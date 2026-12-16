package com.isil.edu.pe.spedidos.client.inventario;

import com.isil.edu.pe.spedidos.client.inventario.dto.ProductoInventarioResponse;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;

/**
 * Implementación HTTP del contrato {@link InventarioClient}.
 *
 * <p>Esta clase es responsable de comunicar el Sistema de Pedidos,
 * desarrollado con Spring Boot, con la aplicación externa
 * {@code inventario-service}, que permanece implementada con
 * Jakarta EE y desplegada en WildFly.</p>
 *
 * <p>La comunicación entre ambas aplicaciones se realiza mediante
 * HTTP y JSON:</p>
 *
 * <pre>
 * Sistema de Pedidos
 * Spring Boot
 *       |
 *       v
 * InventarioClient
 *       |
 *       v
 * InventarioRestClient
 *       |
 *       | HTTP + JSON
 *       v
 * inventario-service
 * Jakarta EE / WildFly
 * </pre>
 *
 * <p>Esta clase implementa {@link InventarioClient}, permitiendo que
 * la capa de negocio dependa de una abstracción y no directamente
 * de los detalles técnicos de la comunicación HTTP.</p>
 *
 * <p>Por ejemplo, {@code PedidoService} puede depender únicamente de:</p>
 *
 * <pre>
 * InventarioClient
 * </pre>
 *
 * <p>sin conocer si la implementación concreta utiliza
 * {@link RestClient}, un servicio simulado para pruebas u otro
 * mecanismo de integración.</p>
 *
 * <p>La anotación {@link Component @Component} permite que Spring
 * detecte esta clase mediante component scanning, cree una instancia
 * y la registre como un bean dentro del contenedor IoC.</p>
 *
 * <p>Las dependencias necesarias para funcionar son recibidas mediante
 * constructor injection:</p>
 *
 * <ul>
 *   <li>
 *     {@link RestClient}: cliente HTTP configurado por Spring.
 *   </li>
 *   <li>
 *     {@code baseUrl}: URL base de {@code inventario-service},
 *     obtenida desde la configuración externa de la aplicación.
 *   </li>
 * </ul>
 *
 * <p>La clase también centraliza la transformación de los errores
 * técnicos HTTP en excepciones propias de la capa de integración.
 * De esta forma, el resto de la aplicación no necesita trabajar
 * directamente con excepciones específicas de {@link RestClient}.</p>
 *
 * @see InventarioClient
 * @see RestClient
 * @see ProductoInventarioResponse
 */
@Component
public class InventarioRestClient implements InventarioClient {

  private static final Logger log = LoggerFactory.getLogger(InventarioRestClient.class);

  private final RestClient http;

  private final String url;

  public InventarioRestClient(
      @Qualifier("inventarioHttpClient") RestClient http,
      @Value("${inventario.api.base-url}") String url) {
    this.http = http;
    this.url = url;
  }

  @Override
  public List<ProductoInventarioResponse> listarProductos() {
    String endpoint = url.replaceFirst("/+$", "") + "/productos";
    try {
      List<ProductoInventarioResponse> result = http.get()
          .uri(endpoint)
          .accept(MediaType.APPLICATION_JSON)
          .retrieve()
          .body(new ParameterizedTypeReference<List<ProductoInventarioResponse>>() {});

      if (result == null) {
        log.warn("Catalogo de Inventario sin cuerpo de respuesta: GET {}", endpoint);
        throw new InventarioNoDisponibleException("Catálogo sin respuesta válida.");
      }
      return result;
    } catch (RestClientResponseException ex) {
      log.error("Error HTTP de Inventario mediante Gateway: GET {} status={}",
          endpoint, ex.getStatusCode().value());
      log.debug("Detalle del error HTTP de Inventario", ex);
      throw new InventarioNoDisponibleException("Catálogo no disponible mediante Gateway.", ex);
    } catch (ResourceAccessException ex) {
      Throwable cause = ex.getMostSpecificCause();
      log.error("Error de conexion/lectura de Inventario: GET {} causa={}",
          endpoint, cause.getClass().getSimpleName());
      log.debug("Detalle del error de transporte de Inventario", ex);
      throw new InventarioNoDisponibleException("Catálogo no disponible mediante Gateway.", ex);
    } catch (RestClientException ex) {
      log.error("Error al procesar la respuesta de Inventario: GET {} tipo={}",
          endpoint, ex.getClass().getSimpleName());
      log.debug("Detalle del error del cliente HTTP de Inventario", ex);
      throw new InventarioNoDisponibleException("Catálogo no disponible mediante Gateway.", ex);
    }
  }

}
