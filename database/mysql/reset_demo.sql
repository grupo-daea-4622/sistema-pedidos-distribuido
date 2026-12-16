-- Deja pedidosdb sin pedidos ni revisiones y reinicia los ID. Solo para datos de prueba.
USE pedidosdb;

DELETE FROM pedido_revision;
DELETE FROM pedido;
ALTER TABLE pedido_revision AUTO_INCREMENT = 1;
ALTER TABLE pedido AUTO_INCREMENT = 1;

SELECT (SELECT COUNT(*) FROM pedido) AS pedidos, (SELECT COUNT(*) FROM pedido_revision) AS revisiones;
