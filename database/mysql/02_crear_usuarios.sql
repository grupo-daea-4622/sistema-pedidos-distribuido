-- Crea los usuarios de Pedidos y Reportes con los permisos que necesita cada uno.
-- Las claves no están en este archivo. Definirlas antes, en la misma sesión:
--   SET @clave_pedidos = '...';
--   SET @clave_reportes = '...';
-- Si falta alguna, CREATE USER recibe NULL y el script se detiene con un error.

SET @sql = CONCAT('CREATE USER IF NOT EXISTS ''spedidos_app''@''%'' IDENTIFIED BY ', QUOTE(@clave_pedidos));
PREPARE orden FROM @sql; EXECUTE orden; DEALLOCATE PREPARE orden;
SET @sql = CONCAT('ALTER USER ''spedidos_app''@''%'' IDENTIFIED BY ', QUOTE(@clave_pedidos));
PREPARE orden FROM @sql; EXECUTE orden; DEALLOCATE PREPARE orden;

SET @sql = CONCAT('CREATE USER IF NOT EXISTS ''spedidos_reportes''@''%'' IDENTIFIED BY ', QUOTE(@clave_reportes));
PREPARE orden FROM @sql; EXECUTE orden; DEALLOCATE PREPARE orden;
SET @sql = CONCAT('ALTER USER ''spedidos_reportes''@''%'' IDENTIFIED BY ', QUOTE(@clave_reportes));
PREPARE orden FROM @sql; EXECUTE orden; DEALLOCATE PREPARE orden;

-- Pedidos es dueño de los datos: consulta, registra y actualiza.
GRANT SELECT, INSERT, UPDATE ON pedidosdb.pedido TO 'spedidos_app'@'%';

-- Reportes solo lee la tabla histórica.
GRANT SELECT ON pedidosdb.pedido TO 'spedidos_reportes'@'%';
