package com.isil.pe.entity;

/**
 * Estado de supervisión de un pedido. También es el filtro aceptado por la API:
 * cualquier otro valor se rechaza con 400.
 */
public enum EstadoRevision {
  PENDIENTE,
  REVISADO
}
