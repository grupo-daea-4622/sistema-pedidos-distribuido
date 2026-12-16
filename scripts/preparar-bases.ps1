# Levanta MySQL y SQL Server con Docker y ejecuta los scripts SQL en orden.
# Con instalaciones propias, ejecute los mismos scripts como indica el README.
. "$PSScriptRoot\entorno.ps1"
Import-Entorno
Push-Location $Raiz
try {
  docker compose up -d --wait
  if ($LASTEXITCODE) { throw 'Docker no pudo iniciar las bases de datos. Si ya existían con otras claves, copie el .env anterior o borre los datos de prueba con: docker compose down -v' }

  foreach ($script in Get-ChildItem 'database\mysql' -Filter '0?_*.sql' | Sort-Object Name) {
    Write-Host "MySQL: $($script.Name)"
    docker compose exec -T mysql bash /sql/aplicar.sh $script.Name
    if ($LASTEXITCODE) { throw "Falló $($script.Name)." }
  }

  Write-Host 'SQL Server: 01_crear_inventario.sql'
  docker compose exec -T sqlserver bash -c 'SQLCMDPASSWORD=$MSSQL_SA_PASSWORD /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U sa -b -W -i /sql/01_crear_inventario.sql'
  if ($LASTEXITCODE) { throw 'Falló 01_crear_inventario.sql.' }
  Write-Host 'Bases de datos listas.'
} finally { Pop-Location }
