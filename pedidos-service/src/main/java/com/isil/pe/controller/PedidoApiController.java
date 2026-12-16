package com.isil.pe.controller;

import com.isil.pe.controller.dto.CrearPedidoRequest;
import com.isil.pe.controller.dto.PedidoDto;
import com.isil.pe.service.PedidoService;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/pedidos")
public class PedidoApiController {

  private final PedidoService service;

  public PedidoApiController(PedidoService service) {
    this.service = service;
  }

  @GetMapping
  public List<PedidoDto> listar() {
    return service.listarPedidos().stream().map(PedidoDto::from).toList();
  }

  @PostMapping
  @ResponseStatus(HttpStatus.CREATED)
  public PedidoDto crear(@RequestBody CrearPedidoRequest r) {
    return PedidoDto.from(service.registrarPedido(r.cliente(), r.productoCodigo(), r.cantidad()));
  }
}
