# Detiene los proyectos que arrancó iniciar.ps1. No toca las bases de datos.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\detener.ps1 [-Proyecto pedidos-service]
param([string]$Proyecto = '*')
. "$PSScriptRoot\entorno.ps1"

foreach ($archivo in Get-ChildItem (Join-Path $Raiz '.run') -Filter "$Proyecto.pid" -ErrorAction SilentlyContinue) {
  if (Stop-Proyecto $archivo.BaseName) { Write-Host "Detenido $($archivo.BaseName)." }
}
