-- Mismas tablas y restricciones que database/mysql/01 y 03, en sintaxis compatible con H2.
DROP TABLE IF EXISTS pedido_revision;
DROP TABLE IF EXISTS pedido;

CREATE TABLE pedido (
  id              BIGINT        NOT NULL AUTO_INCREMENT,
  cliente         VARCHAR(120)  NOT NULL,
  producto_codigo VARCHAR(30)   NOT NULL,
  producto_nombre VARCHAR(120)  NOT NULL,
  precio_unitario DECIMAL(12,2) NOT NULL,
  cantidad        INT           NOT NULL,
  total           DECIMAL(12,2) NOT NULL,
  fecha           DATETIME(6)   NOT NULL,
  revisado        BOOLEAN       NOT NULL DEFAULT FALSE,
  CONSTRAINT pk_pedido PRIMARY KEY (id)
);

CREATE TABLE pedido_revision (
  id             BIGINT       NOT NULL AUTO_INCREMENT,
  pedido_id      BIGINT       NOT NULL,
  observacion    VARCHAR(250) NOT NULL,
  fecha_revision DATETIME(6)  NOT NULL,
  CONSTRAINT pk_pedido_revision PRIMARY KEY (id),
  CONSTRAINT uq_pedido_revision_pedido UNIQUE (pedido_id),
  CONSTRAINT fk_pedido_revision_pedido FOREIGN KEY (pedido_id) REFERENCES pedido (id),
  CONSTRAINT ck_pedido_revision_observacion CHECK (CHAR_LENGTH(TRIM(observacion)) > 0)
);
