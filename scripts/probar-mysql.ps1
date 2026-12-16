# Repite las pruebas de pedidos-service sobre MySQL, en una base aparte llamada pedidosdb_prueba.
# La base de prueba se crea con los scripts reales 01 y 03, así que también prueba la migración.
# No toca pedidosdb: el usuario temporal solo tiene permisos en pedidosdb_prueba.
. "$PSScriptRoot\entorno.ps1"
Import-Entorno
Push-Location $Raiz
try {
  docker compose exec -T mysql bash /sql/preparar-prueba.sh
  if ($LASTEXITCODE) { throw 'No se pudo crear pedidosdb_prueba.' }
  $env:PRUEBA_DB_URL = 'jdbc:mysql://localhost:3306/pedidosdb_prueba?serverTimezone=America/Lima'
  $env:PRUEBA_DB_USERNAME = 'spedidos_prueba'
  $env:PRUEBA_DB_PASSWORD = $env:PEDIDOS_DB_PASSWORD
  $env:PRUEBA_DB_INIT = 'never'
  Set-Location pedidos-service
  mvn.cmd -B test
  if ($LASTEXITCODE) { throw 'Fallaron las pruebas sobre MySQL.' }
} finally { Pop-Location }
