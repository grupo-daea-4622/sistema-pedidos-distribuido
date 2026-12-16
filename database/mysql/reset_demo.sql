-- Deja pedidosdb sin pedidos y reinicia los ID. Solo para datos de prueba.
USE pedidosdb;

TRUNCATE TABLE pedido;

SELECT COUNT(*) AS pedidos FROM pedido;
