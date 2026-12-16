-- Evaluación Integral: agrega la revisión de pedidos a una pedidosdb existente.
-- Se puede repetir: no borra pedidos ni revisiones. Los pedidos anteriores quedan pendientes.

USE pedidosdb;

-- MySQL no tiene ADD COLUMN IF NOT EXISTS, por eso se consulta antes si la columna existe.
SET @sql = IF(
  EXISTS (SELECT 1 FROM information_schema.columns
           WHERE table_schema = 'pedidosdb' AND table_name = 'pedido' AND column_name = 'revisado'),
  'DO 0',
  'ALTER TABLE pedido ADD COLUMN revisado BOOLEAN NOT NULL DEFAULT FALSE');
PREPARE orden FROM @sql; EXECUTE orden; DEALLOCATE PREPARE orden;

CREATE TABLE IF NOT EXISTS pedido_revision (
  id             BIGINT       NOT NULL AUTO_INCREMENT,
  pedido_id      BIGINT       NOT NULL,
  observacion    VARCHAR(250) NOT NULL,
  fecha_revision DATETIME(6)  NOT NULL,
  CONSTRAINT pk_pedido_revision PRIMARY KEY (id),
  -- Un pedido tiene como máximo una revisión, aunque lleguen dos solicitudes a la vez.
  CONSTRAINT uq_pedido_revision_pedido UNIQUE (pedido_id),
  CONSTRAINT fk_pedido_revision_pedido FOREIGN KEY (pedido_id) REFERENCES pedido (id),
  CONSTRAINT ck_pedido_revision_observacion CHECK (CHAR_LENGTH(TRIM(observacion)) > 0)
) ENGINE = InnoDB;

-- Solo pedidos-service usa esta tabla. spedidos_reportes no recibe permisos: Reportes
-- obtiene las revisiones por HTTP.
GRANT SELECT, INSERT ON pedidosdb.pedido_revision TO 'spedidos_app'@'%';

SELECT COUNT(*) AS pedidos, COALESCE(SUM(revisado), 0) AS revisados FROM pedido;
