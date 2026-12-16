package com.isil.pe.dto;

import java.time.LocalDateTime;

/** Resultado de revisar un pedido. */
public record RevisionDto(Long pedidoId, boolean revisado, String observacion, LocalDateTime fechaRevision) {
}
