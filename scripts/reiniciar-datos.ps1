# Vuelve a los datos iniciales: sin pedidos y con el stock de fábrica (10, 20 y 30).
# Borra los pedidos registrados. Solo actúa sobre los contenedores de docker-compose.yml.
. "$PSScriptRoot\entorno.ps1"
Import-Entorno
Push-Location $Raiz
try {
  docker compose exec -T mysql bash /sql/aplicar.sh reset_demo.sql
  if ($LASTEXITCODE) { throw 'Falló reset_demo.sql.' }
  docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD=$MSSQL_SA_PASSWORD /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U sa -b -W -i /sql/02_reset_stock_demo.sql'
  if ($LASTEXITCODE) { throw 'Falló 02_reset_stock_demo.sql.' }
} finally { Pop-Location }
