# Funciones compartidas por los demás scripts. No se ejecuta solo.
$ErrorActionPreference = 'Stop'
$Raiz = Split-Path $PSScriptRoot -Parent

function Import-Entorno {
  $archivo = Join-Path $Raiz '.env'
  if (-not (Test-Path $archivo)) { throw 'Falta el archivo .env. Ejecute scripts\crear-entorno.ps1.' }
  foreach ($linea in Get-Content $archivo -Encoding UTF8) {
    if ($linea -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') {
      if (-not $Matches[2]) { throw "La variable $($Matches[1]) está vacía en .env." }
      [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2], 'Process')
    }
  }
}

# En algunos equipos Windows, Java no puede crear su socket interno en la carpeta temporal y
# falla con "Unable to establish loopback connection" (en WildFly: "No XNIO provider found").
# Con una carpeta de ruta corta funciona.
function Set-CarpetaSockets {
  $carpeta = Join-Path $env:PUBLIC 'ei4622'
  New-Item -ItemType Directory -Force $carpeta | Out-Null
  $env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=$carpeta"
}

function Test-Puerto([int]$Puerto) {
  $tcp = New-Object Net.Sockets.TcpClient
  try { $tcp.Connect('127.0.0.1', $Puerto); return $true } catch { return $false } finally { $tcp.Dispose() }
}

function Get-EstadoHttp([string]$Url) {
  try { return [int](Invoke-WebRequest -UseBasicParsing -TimeoutSec 10 $Url).StatusCode }
  catch {
    if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
    return 0
  }
}

# Servicios que figuran UP en Eureka, en orden alfabético.
function Get-ServiciosUp {
  try { $registro = Invoke-RestMethod -TimeoutSec 10 -Headers @{ Accept = 'application/json' } 'http://localhost:8761/eureka/apps' }
  catch { return @() }
  return @($registro.applications.application | Where-Object { $_.instance.status -contains 'UP' } | ForEach-Object { $_.name } | Sort-Object)
}

# Cada proyecto iniciado deja en .run su número de proceso y su hora de inicio. Windows
# reutiliza los números, así que solo cuenta como propio si también coincide la hora.
function Get-ArchivoProceso([string]$Nombre) { Join-Path $Raiz ".run\$Nombre.pid" }

function Save-ProcesoProyecto([string]$Nombre, $Proceso) {
  Set-Content (Get-ArchivoProceso $Nombre) "$($Proceso.Id) $($Proceso.StartTime.Ticks)"
}

function Get-ProcesoProyecto([string]$Nombre) {
  $archivo = Get-ArchivoProceso $Nombre
  if (-not (Test-Path $archivo)) { return $null }
  $id, $inicio = (Get-Content $archivo) -split ' '
  $proceso = Get-Process -Id $id -ErrorAction SilentlyContinue
  if ($proceso -and "$($proceso.StartTime.Ticks)" -eq $inicio) { return $proceso }
  return $null
}

# Devuelve $true si el proyecto estaba en ejecución y se detuvo.
function Stop-Proyecto([string]$Nombre) {
  $proceso = Get-ProcesoProyecto $Nombre
  if ($proceso) { taskkill.exe /PID $proceso.Id /T /F | Out-Null }
  Remove-Item (Get-ArchivoProceso $Nombre) -ErrorAction SilentlyContinue
  return [bool]$proceso
}
