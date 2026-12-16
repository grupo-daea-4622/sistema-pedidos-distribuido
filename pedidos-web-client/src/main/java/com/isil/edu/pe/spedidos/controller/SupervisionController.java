package com.isil.edu.pe.spedidos.controller;

import com.isil.edu.pe.spedidos.client.supervision.RevisionRechazadaException;
import com.isil.edu.pe.spedidos.client.supervision.SupervisionClient;
import com.isil.edu.pe.spedidos.client.supervision.SupervisionNoDisponibleException;
import jakarta.servlet.http.HttpServletResponse;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.servlet.mvc.support.RedirectAttributes;

/** Pantalla de supervisión. Las reglas de la revisión están en pedidos-service. */
@Controller
@RequestMapping("/supervision/pedidos")
public class SupervisionController {

  private static final Logger log = LoggerFactory.getLogger(SupervisionController.class);

  private final SupervisionClient supervision;

  public SupervisionController(SupervisionClient supervision) {
    this.supervision = supervision;
  }

  @GetMapping
  public String listar(@RequestParam(defaultValue = "") String estado, Model model, HttpServletResponse response) {
    return mostrar(estado, model, response);
  }

  @PostMapping("/{id}/revisar")
  public String revisar(@PathVariable long id, @RequestParam(defaultValue = "") String observacion,
      @RequestParam(defaultValue = "") String estado, Model model, HttpServletResponse response,
      RedirectAttributes redirect) {
    try {
      supervision.revisar(id, observacion);
      redirect.addFlashAttribute("exito", "Pedido #" + id + " revisado correctamente.");
      if (!estado.isBlank()) {
        redirect.addAttribute("estado", estado);
      }
      return "redirect:/supervision/pedidos";
    } catch (RevisionRechazadaException e) {
      return mostrarError(e.getStatus(), e, id, observacion, estado, model, response);
    } catch (SupervisionNoDisponibleException e) {
      return mostrarError(HttpStatus.SERVICE_UNAVAILABLE.value(), e, id, observacion, estado, model, response);
    }
  }

  private String mostrarError(int status, RuntimeException e, long id, String observacion, String estado,
      Model model, HttpServletResponse response) {
    log.warn("No se revisó el pedido {}: {}", id, e.getMessage());
    response.setStatus(status);
    model.addAttribute("error", e.getMessage());
    model.addAttribute("pedidoIngresado", id);
    model.addAttribute("observacionIngresada", observacion);
    return mostrar(estado, model, response);
  }

  private String mostrar(String estado, Model model, HttpServletResponse response) {
    model.addAttribute("estado", estado);
    try {
      model.addAttribute("pedidos", supervision.listar(estado));
      model.addAttribute("resumen", supervision.obtenerResumen());
    } catch (RevisionRechazadaException e) {
      response.setStatus(e.getStatus());
      sinDatos(model, e);
    } catch (SupervisionNoDisponibleException e) {
      log.warn("Supervisión sin datos: {}", String.valueOf(e.getCause()));
      response.setStatus(HttpStatus.SERVICE_UNAVAILABLE.value());
      sinDatos(model, e);
    }
    return "supervision-pedidos";
  }

  /** Conserva el mensaje de una revisión fallida, que es más útil que el de la consulta. */
  private static void sinDatos(Model model, RuntimeException e) {
    model.addAttribute("pedidos", List.of());
    if (!model.containsAttribute("error")) {
      model.addAttribute("error", e.getMessage());
    }
  }
}
