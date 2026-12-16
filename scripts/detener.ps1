# Detiene los proyectos que arrancó iniciar.ps1. No toca las bases de datos.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\detener.ps1 [-Proyecto pedidos-service]
param([string]$Proyecto = '*')
. "$PSScriptRoot\entorno.ps1"

foreach ($archivo in Get-ChildItem (Join-Path $Raiz '.run') -Filter "$Proyecto.pid" -ErrorAction SilentlyContinue) {
  $id = [int](Get-Content $archivo.FullName)
  $proceso = Get-CimInstance Win32_Process -Filter "ProcessId = $id"
  # Windows reutiliza los números de proceso: se comprueba que siga siendo Java o Maven.
  if ($proceso -and $proceso.Name -in 'java.exe', 'cmd.exe') {
    taskkill.exe /PID $id /T /F | Out-Null
    Write-Host "Detenido $($archivo.BaseName)."
  }
  Remove-Item $archivo.FullName
}
