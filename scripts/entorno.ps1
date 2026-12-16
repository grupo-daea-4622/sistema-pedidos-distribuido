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
