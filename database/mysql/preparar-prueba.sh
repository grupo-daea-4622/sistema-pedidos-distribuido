#!/bin/bash
# Recrea pedidosdb_prueba con los scripts reales 01 y 03 (sin sus permisos) y su usuario exclusivo.
set -euo pipefail
export MYSQL_PWD="$MYSQL_ROOT_PASSWORD"
cliente="mysql -uroot --default-character-set=utf8mb4"
$cliente -e "DROP DATABASE IF EXISTS pedidosdb_prueba"
for script in 01_crear_pedidosdb.sql 03_migracion_revision.sql; do
  sed -e 's/pedidosdb/pedidosdb_prueba/g' -e '/^GRANT/d' "/sql/$script" | $cliente
done
$cliente -e "
  CREATE USER IF NOT EXISTS 'spedidos_prueba'@'%' IDENTIFIED BY '$PEDIDOS_DB_PASSWORD';
  ALTER USER 'spedidos_prueba'@'%' IDENTIFIED BY '$PEDIDOS_DB_PASSWORD';
  GRANT ALL ON pedidosdb_prueba.* TO 'spedidos_prueba'@'%';"
