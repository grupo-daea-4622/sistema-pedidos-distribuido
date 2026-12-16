package com.isil.edu.pe.pedidos.reportes.controller;

import com.isil.edu.pe.pedidos.reportes.client.EstadoRevision;
import com.isil.edu.pe.pedidos.reportes.client.dto.PedidoRevision;
import com.isil.edu.pe.pedidos.reportes.controller.dto.ResumenRevisionesDto;
import com.isil.edu.pe.pedidos.reportes.service.RevisionReporteService;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** El Gateway publica estas consultas como /api/v1/reportes/revisiones y /api/v1/reportes/estadisticas/revisiones. */
@RestController
@RequestMapping("/api/v1/pedidos")
public class RevisionReporteController {

  private final RevisionReporteService service;

  public RevisionReporteController(RevisionReporteService service) {
    this.service = service;
  }

  @GetMapping("/revisiones")
  public List<PedidoRevision> listar(@RequestParam(required = false) EstadoRevision estado) {
    return service.listar(estado);
  }

  @GetMapping("/estadisticas/revisiones")
  public ResumenRevisionesDto resumir() {
    return service.resumir();
  }
}
