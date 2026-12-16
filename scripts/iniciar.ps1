# Compila y arranca los seis proyectos en orden, y espera a que cada uno responda.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\iniciar.ps1
# Requisito: MySQL en 3306 y SQL Server en 1433 con los scripts ya ejecutados.
# Se puede repetir: lo que ya funciona no se reinicia.
. "$PSScriptRoot\entorno.ps1"
Import-Entorno
Set-CarpetaSockets

# Todo corre en este equipo, así que los servicios se registran en Eureka como localhost.
# Con el nombre del equipo, las llamadas dependerían de que la red sepa resolverlo.
$env:SPRING_CLOUD_CLIENT_HOSTNAME = 'localhost'
$env:EUREKA_INSTANCE_HOSTNAME = 'localhost'
$env:EUREKA_INSTANCE_IP_ADDRESS = '127.0.0.1'

$logs = Join-Path $Raiz 'logs'
New-Item -ItemType Directory -Force $logs, (Join-Path $Raiz '.run') | Out-Null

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

function Start-Proyecto($p) {
  $carpeta = Join-Path $Raiz $p.Nombre

  # Se compila siempre, para no arrancar un paquete antiguo. La primera vez Maven descarga
  # dependencias y WildFly; ese tiempo queda fuera del límite de arranque.
  Write-Host "Compilando $($p.Nombre)..."
  Push-Location $carpeta
  try { mvn.cmd -q -B -DskipTests package | Out-Host } finally { Pop-Location }
  if ($LASTEXITCODE) { throw "No compiló $($p.Nombre)." }

  $opciones = @{
    WorkingDirectory       = $carpeta
    WindowStyle            = 'Hidden'
    PassThru               = $true
    RedirectStandardOutput = Join-Path $logs "$($p.Nombre).log"
    RedirectStandardError  = Join-Path $logs "$($p.Nombre).error.log"
  }
  $memoria = '-Xmx256m', '-XX:+UseSerialGC', '-XX:TieredStopAtLevel=1'
  if ($p.Nombre -eq 'inventario-service') {
    # WildFly se provisiona y arranca con el plugin del proyecto, como en clase.
    $proceso = Start-Process 'mvn.cmd' -ArgumentList '-B', '-DskipTests', 'wildfly:run' @opciones
  } elseif ($p.Nombre -eq 'pedidos-web-client') {
    # Las JSP no se leen desde un WAR empaquetado si la ruta tiene espacios.
    # spring-boot:run usa la carpeta del proyecto y funciona en cualquier ruta.
    $proceso = Start-Process 'mvn.cmd' -ArgumentList '-B', 'spring-boot:run', "`"-Dspring-boot.run.jvmArguments=$memoria`"" @opciones
  } else {
    $jar = Get-ChildItem (Join-Path $carpeta 'target') -Filter '*.jar' | Select-Object -First 1
    $proceso = Start-Process 'java' -ArgumentList ($memoria + '-jar', "`"$($jar.FullName)`"") @opciones
  }
  Save-ProcesoProyecto $p.Nombre $proceso
  return $proceso
}

foreach ($p in $proyectos) {
  $proceso = Get-ProcesoProyecto $p.Nombre
  if (-not $proceso) {
    if (Test-Puerto $p.Puerto) {
      if ((Get-EstadoHttp $p.Url) -eq 200) { Write-Host "$($p.Nombre) ya responde en $($p.Puerto)."; continue }
      throw "El puerto $($p.Puerto) está ocupado y no responde como $($p.Nombre). Cierre el programa que lo usa y repita."
    }
    $proceso = Start-Proyecto $p
  }

  Write-Host "Esperando a $($p.Nombre) en $($p.Puerto)..."
  $limite = (Get-Date).AddMinutes(4)
  while ((Get-EstadoHttp $p.Url) -ne 200) {
    $motivo = if ($proceso.HasExited) { 'se detuvo' } elseif ((Get-Date) -gt $limite) { 'no respondió a tiempo' }
    if ($motivo) {
      Stop-Proyecto $p.Nombre | Out-Null
      throw "$($p.Nombre) $motivo. Revise logs\$($p.Nombre).log."
    }
    Start-Sleep -Seconds 2
  }
}

# Un servicio recién iniciado se registra UP, pasa a DOWN hasta su primer control de salud y
# vuelve a UP unos 5 segundos después. El Gateway y Reportes renuevan su copia del registro cada
# 5 segundos, así que pueden recibir ese DOWN cuando todo parecía bien. Por eso el sistema está
# listo solo si todo responde durante 18 segundos seguidos.
Write-Host 'Esperando a que Eureka y el Gateway se estabilicen...'
$limite = (Get-Date).AddMinutes(4)
$bienDesde = $null
$urls = @($proyectos | ForEach-Object { $_.Url }) + 'http://localhost:18080/api/v1/inventario/productos',
  'http://localhost:18080/api/v1/pedidos', 'http://localhost:18080/api/v1/reportes/estadisticas/resumen'
while ($true) {
  $pendientes = @('API-GATEWAY', 'PEDIDOS-REPORTES-SERVICE', 'PEDIDOS-SERVICE' | Where-Object { $_ -notin (Get-ServiciosUp) })
  $pendientes += @($urls | Where-Object { (Get-EstadoHttp $_) -ne 200 })
  if ($pendientes) { $bienDesde = $null }
  elseif (-not $bienDesde) { $bienDesde = Get-Date }
  elseif (((Get-Date) - $bienDesde).TotalSeconds -ge 18) { break }
  if ((Get-Date) -gt $limite) { throw "El sistema no se estabilizó. Sin respuesta: $($pendientes -join ', ')." }
  Start-Sleep -Seconds 3
}

Write-Host 'Sistema listo.'
Write-Host 'Web:    http://localhost:8081/sistema-pedidos/'
Write-Host 'Eureka: http://localhost:8761/'
