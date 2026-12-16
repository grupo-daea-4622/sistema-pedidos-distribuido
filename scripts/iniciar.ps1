# Arranca los seis proyectos en orden y espera a que cada uno responda.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\iniciar.ps1 [-Compilar]
# Requisito: MySQL en 3306 y SQL Server en 1433 con los scripts ya ejecutados.
param([switch]$Compilar)
. "$PSScriptRoot\entorno.ps1"
Import-Entorno
Set-CarpetaSockets

$logs = Join-Path $Raiz 'logs'
$run = Join-Path $Raiz '.run'
New-Item -ItemType Directory -Force $logs, $run | Out-Null

foreach ($bd in @(@('MySQL', 3306), @('SQL Server', 1433))) {
  if (-not (Test-Puerto $bd[1])) { throw "$($bd[0]) no responde en el puerto $($bd[1])." }
}

# El health de la Web pide sesión, por eso se espera su página de acceso.
$proyectos = @(
  @{ Nombre = 'inventario-service';       Puerto = 8082;  Url = 'http://localhost:8082/inventario-service/api/inventario/productos' }
  @{ Nombre = 'discovery-server';         Puerto = 8761;  Url = 'http://localhost:8761/actuator/health' }
  @{ Nombre = 'pedidos-service';          Puerto = 8085;  Url = 'http://localhost:8085/actuator/health' }
  @{ Nombre = 'pedidos-reportes-service'; Puerto = 8083;  Url = 'http://localhost:8083/pedidos-reportes-service/actuator/health' }
  @{ Nombre = 'api-gateway';              Puerto = 18080; Url = 'http://localhost:18080/actuator/health' }
  @{ Nombre = 'pedidos-web-client';       Puerto = 8081;  Url = 'http://localhost:8081/sistema-pedidos/login' }
)

foreach ($p in $proyectos) {
  if (Test-Puerto $p.Puerto) { Write-Host "$($p.Nombre) ya responde en $($p.Puerto)."; continue }
  $carpeta = Join-Path $Raiz $p.Nombre
  $opciones = @{
    WorkingDirectory       = $carpeta
    WindowStyle            = 'Hidden'
    PassThru               = $true
    RedirectStandardOutput = Join-Path $logs "$($p.Nombre).log"
    RedirectStandardError  = Join-Path $logs "$($p.Nombre).error.log"
  }

  if ($p.Nombre -eq 'inventario-service') {
    # WildFly se provisiona y arranca con el plugin del proyecto, como en clase.
    $proceso = Start-Process 'mvn.cmd' -ArgumentList '-B', 'wildfly:run' @opciones
  } elseif ($p.Nombre -eq 'pedidos-web-client') {
    # Las JSP no se leen desde un WAR empaquetado si la ruta tiene espacios.
    # spring-boot:run usa la carpeta del proyecto y funciona en cualquier ruta.
    $proceso = Start-Process 'mvn.cmd' -ArgumentList '-B', 'spring-boot:run', '"-Dspring-boot.run.jvmArguments=-Xmx256m -XX:+UseSerialGC -XX:TieredStopAtLevel=1"' @opciones
  } else {
    $buscar = { Get-ChildItem (Join-Path $carpeta 'target') -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.jar', '.war' } | Select-Object -First 1 }
    $paquete = & $buscar
    if ($Compilar -or -not $paquete) {
      Write-Host "Compilando $($p.Nombre)..."
      Push-Location $carpeta
      try { mvn.cmd -q -B -DskipTests clean package } finally { Pop-Location }
      if ($LASTEXITCODE) { throw "No compiló $($p.Nombre)." }
      $paquete = & $buscar
    }
    $proceso = Start-Process 'java' -ArgumentList '-Xmx256m', '-XX:+UseSerialGC', '-XX:TieredStopAtLevel=1', '-Dfile.encoding=UTF-8', '-jar', "`"$($paquete.FullName)`"" @opciones
  }
  Set-Content (Join-Path $run "$($p.Nombre).pid") $proceso.Id

  Write-Host "Iniciando $($p.Nombre) en $($p.Puerto)..."
  $limite = (Get-Date).AddMinutes(4)
  while ((Get-EstadoHttp $p.Url) -ne 200) {
    if ($proceso.HasExited) { throw "$($p.Nombre) se detuvo. Revise logs\$($p.Nombre).log." }
    if ((Get-Date) -gt $limite) { throw "$($p.Nombre) no respondió a tiempo. Revise logs\$($p.Nombre).log." }
    Start-Sleep -Seconds 2
  }
}

# Eureka actualiza sus copias cada 30 segundos. Durante el primer minuto el Gateway puede no
# encontrar a los demás servicios o informar DOWN, así que se espera hasta que todo responda.
Write-Host 'Esperando a que Eureka y el Gateway se estabilicen...'
$limite = (Get-Date).AddMinutes(4)
$urls = 'http://localhost:18080/actuator/health', 'http://localhost:18080/api/v1/pedidos',
  'http://localhost:18080/api/v1/reportes/estadisticas/resumen'
foreach ($url in $urls) {
  while ((Get-EstadoHttp $url) -ne 200) {
    if ((Get-Date) -gt $limite) { throw "No responde $url." }
    Start-Sleep -Seconds 3
  }
}

Write-Host 'Sistema listo.'
Write-Host 'Web:    http://localhost:8081/sistema-pedidos/'
Write-Host 'Eureka: http://localhost:8761/'
