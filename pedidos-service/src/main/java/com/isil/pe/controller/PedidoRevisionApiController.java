package com.isil.pe.controller;

import com.isil.pe.dto.PedidoRevisionDto;
import com.isil.pe.controller.dto.RevisarPedidoRequest;
import com.isil.pe.dto.RevisionDto;
import com.isil.pe.entity.EstadoRevision;
import com.isil.pe.service.PedidoRevisionService;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/pedidos")
public class PedidoRevisionApiController {

  private final PedidoRevisionService service;

  public PedidoRevisionApiController(PedidoRevisionService service) {
    this.service = service;
  }

  /** Operación pública: el Gateway la expone con una ruta específica. */
  @PostMapping("/{id}/revisiones")
  @ResponseStatus(HttpStatus.CREATED)
  public RevisionDto revisar(@PathVariable long id, @RequestBody RevisarPedidoRequest solicitud) {
    return service.revisar(id, solicitud.observacion());
  }

  /** Consulta interna para pedidos-reportes-service: el Gateway no la publica. */
  @GetMapping("/revisiones")
  public List<PedidoRevisionDto> listar(@RequestParam(required = false) EstadoRevision estado) {
    return service.listar(estado);
  }
}
