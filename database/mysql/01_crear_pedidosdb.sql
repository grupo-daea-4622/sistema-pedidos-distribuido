-- Crea pedidosdb con la tabla que usa la base S15, antes de la Evaluación Integral.
-- Ejecutar con una cuenta administradora. Se puede repetir: no borra datos.

CREATE DATABASE IF NOT EXISTS pedidosdb
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;

USE pedidosdb;

CREATE TABLE IF NOT EXISTS pedido (
  id              BIGINT        NOT NULL AUTO_INCREMENT,
  cliente         VARCHAR(120)  NOT NULL,
  producto_codigo VARCHAR(30)   NOT NULL,
  producto_nombre VARCHAR(120)  NOT NULL,
  precio_unitario DECIMAL(12,2) NOT NULL,
  cantidad        INT           NOT NULL,
  total           DECIMAL(12,2) NOT NULL,
  fecha           DATETIME(6)   NOT NULL,
  CONSTRAINT pk_pedido PRIMARY KEY (id),
  CONSTRAINT ck_pedido_precio CHECK (precio_unitario >= 0),
  CONSTRAINT ck_pedido_cantidad CHECK (cantidad > 0),
  CONSTRAINT ck_pedido_total CHECK (total >= 0)
) ENGINE = InnoDB;
