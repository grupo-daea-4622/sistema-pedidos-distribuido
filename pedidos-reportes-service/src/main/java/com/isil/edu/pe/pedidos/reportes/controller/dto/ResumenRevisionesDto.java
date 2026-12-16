package com.isil.edu.pe.pedidos.reportes.controller.dto;

import java.math.BigDecimal;

/** porcentajeRevisado va de 0 a 100, con dos decimales. Sin pedidos, vale 0. */
public record ResumenRevisionesDto(
    long totalPedidos,
    long totalRevisados,
    long totalPendientes,
    BigDecimal porcentajeRevisado
) { }
