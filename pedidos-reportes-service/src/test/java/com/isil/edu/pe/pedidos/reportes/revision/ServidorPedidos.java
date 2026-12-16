package com.isil.edu.pe.pedidos.reportes.revision;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;

/** Servidor HTTP mínimo que hace de pedidos-service. Guarda las solicitudes que recibe. */
class ServidorPedidos implements AutoCloseable {

  final List<String> solicitudes = new CopyOnWriteArrayList<>();
  volatile int estado = 200;
  volatile String cuerpo = "[]";
  private final HttpServer servidor;

  ServidorPedidos() {
    try {
      servidor = HttpServer.create(new InetSocketAddress(InetAddress.getLoopbackAddress(), 0), 0);
    } catch (IOException e) {
      throw new IllegalStateException(e);
    }
    servidor.createContext("/", intercambio -> {
      solicitudes.add(intercambio.getRequestMethod() + " " + intercambio.getRequestURI());
      byte[] datos = cuerpo.getBytes(StandardCharsets.UTF_8);
      intercambio.getResponseHeaders().add("Content-Type", "application/json");
      intercambio.sendResponseHeaders(estado, datos.length);
      intercambio.getResponseBody().write(datos);
      intercambio.close();
    });
    servidor.start();
  }

  String url() {
    return "http://localhost:" + servidor.getAddress().getPort();
  }

  @Override
  public void close() {
    servidor.stop(0);
  }
}
