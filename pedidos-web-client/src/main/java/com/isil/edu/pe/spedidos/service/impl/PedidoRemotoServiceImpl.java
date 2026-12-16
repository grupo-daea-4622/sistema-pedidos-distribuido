package com.isil.edu.pe.spedidos.service.impl;

import com.isil.edu.pe.spedidos.client.inventario.InventarioClient;
import com.isil.edu.pe.spedidos.client.inventario.dto.ProductoInventarioResponse;
import com.isil.edu.pe.spedidos.controller.dto.CrearPedidoRequest;
import com.isil.edu.pe.spedidos.controller.dto.PedidoDto;
import com.isil.edu.pe.spedidos.exception.PedidoException;
import com.isil.edu.pe.spedidos.exception.PedidosRemotoException;
import com.isil.edu.pe.spedidos.service.PedidoRemotoService;
import java.util.List;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;

/**
 * Implementación de las operaciones de negocio definidas por
 * {@link PedidoRemotoService}.
 *
 * <p>Esta clase contiene la lógica de negocio del Sistema de Pedidos y
 * coordina dos dependencias principales:</p>
 *
 * <ul>
 *   <li>
 *     {@link InventarioClient}, encargado de comunicarse con
 *     {@code inventario-service}.
 *   </li>
 * </ul>
 *
 * <p>La anotación {@link Service @Service} indica a Spring que esta
 * clase forma parte de la capa de servicios y que debe ser registrada
 * como un bean dentro del contenedor IoC.</p>
 *
 * <p>Las dependencias se reciben mediante Constructor Injection:</p>
 *
 * <pre>
 * Spring IoC Container
 *        |
 *        +--> PedidoRepository
 *        |
 *        +--> InventarioClient
 *                 |
 *                 v
 *         PedidoServiceImpl
 * </pre>
 *
 * <p>La clase no construye directamente sus dependencias mediante
 * {@code new}. Spring se encarga de localizarlas, crearlas e
 * inyectarlas al construir este bean.</p>
 *
 * @see PedidoRemotoService
 * @see InventarioClient
 */
@Service
public class PedidoRemotoServiceImpl implements PedidoRemotoService {

  private final RestClient http;
  private final InventarioClient inventarioClient;

  /**
   * Construye el servicio utilizando las dependencias proporcionadas
   * por el contenedor IoC de Spring.
   *
   * <p>Conceptualmente, Spring realiza una operación semejante a:</p>
   *
   * <pre>
   * new PedidoServiceImpl(
   *     pedidoRepository,
   *     inventarioClient
   * );
   * </pre>
   *
   * <p>Como existe un único constructor, no es necesario utilizar
   * {@code @Autowired}.</p>
   *
   * @param inventarioClient cliente utilizado para comunicarse
   *                         con el servicio de Inventario
   */
  public PedidoRemotoServiceImpl(@Qualifier("pedidosGatewayClient") RestClient http, InventarioClient inventarioClient) {
    this.http = http;
    this.inventarioClient = inventarioClient;
  }

  @Override
  public List<ProductoInventarioResponse> listarProductos() {
    return inventarioClient.listarProductos();
  }

  /**
   * Obtiene todos los pedidos registrados en la base de datos local.
   *
   * <p>{@code readOnly = true} indica que la transacción se utiliza
   * únicamente para lectura y no pretende modificar información.</p>
   *
   * @return lista de pedidos ordenados por identificador descendente
   */
  @Override
  public List<PedidoDto> listarPedidos() {
    try {
      var result = http.get().uri("/api/v1/pedidos").retrieve().body(new ParameterizedTypeReference<List<PedidoDto>>() {
      });
      if (result == null) throw new PedidosRemotoException("Respuesta de pedidos vacía.", null);
      return result;
    } catch (RestClientException e) {
      throw new PedidosRemotoException("No fue posible consultar pedidos mediante Gateway.", e);
    }
  }

  /**
   * Registra un pedido coordinando la lógica local con el servicio
   * externo de Inventario.
   *
   * <p>La operación realiza las siguientes acciones:</p>
   *
   * <ol>
   *   <li>Valida los datos recibidos.</li>
   *   <li>Solicita la reserva de stock a Inventario.</li>
   *   <li>Valida la información retornada.</li>
   *   <li>Calcula el importe total.</li>
   * </ol>
   *
   *
   * <p>Debe tenerse en cuenta que esta transacción no incluye la
   * operación remota realizada sobre {@code inventario-service},
   * porque dicha aplicación posee su propia transacción y base de
   * datos.</p>
   *
   * @param cliente nombre del cliente
   * @param productoCodigo código del producto
   * @param cantidad cantidad solicitada
   * @return pedido registrado
   * @throws PedidoException si la solicitud contiene datos inválidos
   *         o se produce un error de negocio durante la reserva
   */
  @Override
  public PedidoDto registrarPedido(String cliente, String productoCodigo, int cantidad) {
    try {
      var result = http.post().uri("/api/v1/pedidos").body(new CrearPedidoRequest(cliente, productoCodigo, cantidad)).retrieve().body(PedidoDto.class);
      if (result == null || result.getId() == null)
        throw new PedidosRemotoException("Resultado no confirmado. Consultar pedidos y stock antes de repetir.", null);
      return result;
    } catch (RestClientResponseException e) {
      if (e.getStatusCode().value() == 400)
        throw new PedidoException("Solicitud rechazada. Verifique cliente, producto, cantidad y stock.", e);
      throw new PedidosRemotoException("Resultado no confirmado. Consultar pedidos y stock antes de repetir.", e);
    } catch (RestClientException e) {
      throw new PedidosRemotoException("Resultado no confirmado. Consultar pedidos y stock antes de repetir.", e);
    }
  }

}
