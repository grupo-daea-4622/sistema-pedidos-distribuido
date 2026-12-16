package com.isil.edu.pe.pedidos.reportes.service;

import com.isil.edu.pe.pedidos.reportes.client.EstadoRevision;
import com.isil.edu.pe.pedidos.reportes.client.PedidosRestClient;
import com.isil.edu.pe.pedidos.reportes.client.dto.PedidoRevision;
import com.isil.edu.pe.pedidos.reportes.controller.dto.ResumenRevisionesDto;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import org.springframework.stereotype.Service;

@Service
public class RevisionReporteService {

  private final PedidosRestClient pedidos;

  public RevisionReporteService(PedidosRestClient pedidos) {
    this.pedidos = pedidos;
  }

  public List<PedidoRevision> listar(EstadoRevision estado) {
    return pedidos.listarRevisiones(estado);
  }

  /** Calcula el resumen con una sola consulta sin filtro, para que los totales sean coherentes entre sí. */
  public ResumenRevisionesDto resumir() {
    List<PedidoRevision> todos = pedidos.listarRevisiones(null);
    long total = todos.size();
    long revisados = todos.stream().filter(PedidoRevision::revisado).count();
    BigDecimal porcentaje = total == 0
        ? BigDecimal.ZERO
        : BigDecimal.valueOf(revisados * 100).divide(BigDecimal.valueOf(total), 2, RoundingMode.HALF_UP);
    return new ResumenRevisionesDto(total, revisados, total - revisados, porcentaje);
  }
}
