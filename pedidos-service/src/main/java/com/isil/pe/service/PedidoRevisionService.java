package com.isil.pe.service;

import com.isil.pe.dto.PedidoRevisionDto;
import com.isil.pe.dto.RevisionDto;
import com.isil.pe.entity.EstadoRevision;
import com.isil.pe.exception.PedidoException;
import com.isil.pe.exception.PedidoNoEncontradoException;
import com.isil.pe.exception.PedidoYaRevisadoException;
import com.isil.pe.repository.PedidoRevisionJdbcRepository;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.List;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Revisión de pedidos, migrada de la PA4 al servicio dueño de los datos.
 * Un pedido existente y pendiente se revisa una sola vez. Revisar no toca el stock.
 */
@Service
public class PedidoRevisionService {

  static final int LONGITUD_MAXIMA_OBSERVACION = 250;

  private final PedidoRevisionJdbcRepository repository;

  public PedidoRevisionService(PedidoRevisionJdbcRepository repository) {
    this.repository = repository;
  }

  /**
   * Marca el pedido y guarda su revisión en una sola transacción local de MySQL.
   * Si falla el INSERT, la excepción revierte también el UPDATE.
   */
  @Transactional
  public RevisionDto revisar(long pedidoId, String observacion) {
    if (pedidoId <= 0) {
      throw new PedidoException("El ID del pedido debe ser mayor que cero.");
    }
    if (observacion == null || observacion.isBlank()) {
      throw new PedidoException("La observación es obligatoria.");
    }
    String texto = observacion.strip();
    if (texto.length() > LONGITUD_MAXIMA_OBSERVACION) {
      throw new PedidoException(
          "La observación no puede superar los " + LONGITUD_MAXIMA_OBSERVACION + " caracteres.");
    }

    if (repository.marcarRevisado(pedidoId) == 0) {
      throw repository.existePedido(pedidoId)
          ? new PedidoYaRevisadoException(pedidoId)
          : new PedidoNoEncontradoException(pedidoId);
    }

    // DATETIME(6) guarda microsegundos: se recorta aquí para responder lo mismo que se guarda.
    LocalDateTime fecha = LocalDateTime.now().truncatedTo(ChronoUnit.MICROS);
    try {
      repository.insertarRevision(pedidoId, texto, fecha);
    } catch (DuplicateKeyException e) {
      // Segunda barrera: la clave única rechaza una revisión previa aunque la bandera diga lo contrario.
      throw new PedidoYaRevisadoException(pedidoId, e);
    }
    return new RevisionDto(pedidoId, true, texto, fecha);
  }

  @Transactional(readOnly = true)
  public List<PedidoRevisionDto> listar(EstadoRevision estado) {
    return repository.listar(estado);
  }
}
