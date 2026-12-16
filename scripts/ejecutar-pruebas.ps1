# Ejecuta mvn test en los seis proyectos y repite las pruebas de pedidos-service sobre MySQL.
# Guarda cada prueba con su resultado en evidencias\qa\mvn-test.txt.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\ejecutar-pruebas.ps1
. "$PSScriptRoot\entorno.ps1"
Set-CarpetaSockets
$logs = Join-Path $Raiz 'logs'
New-Item -ItemType Directory -Force $logs | Out-Null
$lineas = New-Object Collections.Generic.List[string]
$fallo = $false

function Add-Resultados($Titulo, $Proyecto, $Codigo) {
  $total = 0; $mal = 0; $detalle = @()
  foreach ($archivo in Get-ChildItem "$Raiz\$Proyecto\target\surefire-reports\TEST-*.xml" -ErrorAction SilentlyContinue) {
    foreach ($prueba in ([xml](Get-Content $archivo.FullName -Raw -Encoding UTF8)).testsuite.testcase) {
      $estado = if ($prueba.SelectSingleNode('failure|error')) { 'FAIL'; $mal++ } elseif ($prueba.SelectSingleNode('skipped')) { 'SKIP' } else { 'PASS' }
      $detalle += "  $estado  $(($prueba.classname -split '\.')[-1]).$($prueba.name)"
      $total++
    }
  }
  $script:lineas.Add(''); $script:lineas.Add("$Titulo. Pruebas: $total. Fallidas: $mal. Maven: $(if ($Codigo) { 'BUILD FAILURE' } else { 'BUILD SUCCESS' })")
  $detalle | ForEach-Object { $script:lineas.Add($_) }
  if ($Codigo -or $mal -or -not $total) { $script:fallo = $true }
  Write-Host "${Titulo}: $total pruebas, $mal fallidas."
}

foreach ($proyecto in 'discovery-server', 'api-gateway', 'inventario-service', 'pedidos-service', 'pedidos-reportes-service', 'pedidos-web-client') {
  Remove-Item "$Raiz\$proyecto\target\surefire-reports" -Recurse -ErrorAction SilentlyContinue
  Push-Location "$Raiz\$proyecto"
  mvn.cmd -B test | Out-File "$logs\test-$proyecto.log" -Encoding utf8
  $codigo = $LASTEXITCODE
  Pop-Location
  Add-Resultados $proyecto $proyecto $codigo
}

Remove-Item "$Raiz\pedidos-service\target\surefire-reports" -Recurse -ErrorAction SilentlyContinue
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\probar-mysql.ps1" | Out-File "$logs\test-mysql.log" -Encoding utf8
Add-Resultados 'pedidos-service sobre MySQL (pedidosdb_prueba)' 'pedidos-service' $LASTEXITCODE

$cambios = if (git -C $Raiz status --porcelain -- . ':!evidencias') { ' con cambios sin confirmar' }
$texto = "mvn test. $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'). Commit $(git -C $Raiz rev-parse --short HEAD)$cambios.`n" + ($lineas -join "`n") + "`n"
[IO.File]::WriteAllText((Join-Path $Raiz 'evidencias\qa\mvn-test.txt'), $texto, (New-Object Text.UTF8Encoding $false))
if ($fallo) { exit 1 }
