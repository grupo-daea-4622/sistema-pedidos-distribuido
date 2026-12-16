package com.isil.pe.inventario;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.isil.pe.config.InventarioHttpConfig;
import java.io.IOException;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.Test;
import org.springframework.web.client.RestClient;

/**
 * Si Inventario recibe la reserva y corta la conexión sin responder, no se sabe si descontó stock.
 * El cliente debe informar el fallo y enviar el POST una sola vez.
 */
class ReservaSinReintentoTest {

  @Test
  void unaReservaSinRespuestaNoSeRepite() throws Exception {
    List<String> recibidas = new CopyOnWriteArrayList<>();
    try (ServerSocket servidor = new ServerSocket(0, 50, InetAddress.getLoopbackAddress())) {
      Thread atencion = Thread.ofVirtual().start(() -> atender(servidor, recibidas));
      RestClient http = new InventarioHttpConfig().inventarioHttpClient(1000, 2000);
      InventarioRestClient cliente = new InventarioRestClient(http, "http://localhost:" + servidor.getLocalPort());

      // La primera respuesta deja la conexión abierta: el reenvío silencioso de Java solo
      // se produce al reutilizar una conexión.
      assertThat(cliente.listarProductos()).isEmpty();
      assertThatThrownBy(() -> cliente.reservarStock("TEC-001", 1))
          .isInstanceOf(InventarioNoDisponibleException.class);

      servidor.close();
      atencion.join();
    }
    assertThat(recibidas).filteredOn(linea -> linea.startsWith("POST")).hasSize(1);
  }

  private static void atender(ServerSocket servidor, List<String> recibidas) {
    while (!servidor.isClosed()) {
      try (Socket conexion = servidor.accept()) {
        conexion.setSoTimeout(3000);
        while (true) {
          String solicitud = leerSolicitud(conexion);
          recibidas.add(solicitud.lines().findFirst().orElse(""));
          if (solicitud.startsWith("POST")) {
            break;
          }
          conexion.getOutputStream().write(
              "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n[]"
                  .getBytes(StandardCharsets.US_ASCII));
        }
      } catch (IOException e) {
        // El servidor se cerró o el cliente terminó.
      }
    }
  }

  private static String leerSolicitud(Socket conexion) throws IOException {
    byte[] datos = new byte[4096];
    int leidos = conexion.getInputStream().read(datos);
    if (leidos < 0) {
      throw new IOException("conexión cerrada");
    }
    return new String(datos, 0, leidos, StandardCharsets.US_ASCII);
  }
}
