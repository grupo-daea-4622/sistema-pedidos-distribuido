#!/bin/bash
# Ejecuta un script de esta carpeta dentro del contenedor de MySQL.
# Las claves salen de las variables del contenedor; no se escriben en la línea de comandos.
set -euo pipefail
export MYSQL_PWD="$MYSQL_ROOT_PASSWORD"
exec mysql -uroot --default-character-set=utf8mb4 --table \
  --init-command="SET @clave_pedidos='$PEDIDOS_DB_PASSWORD', @clave_reportes='$REPORTES_DB_PASSWORD'" \
  < "/sql/$1"
