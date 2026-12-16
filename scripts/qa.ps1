# Comprobaciones de punta a punta, acumuladas por fase. Con -Fase 2 ejecuta las fases 0, 1 y 2.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\qa.ps1 -Fase 0
# Requisitos: sistema iniciado y bases de datos en los contenedores de docker-compose.yml.
# Registra pedidos de prueba y descuenta stock. Para volver al inicio: scripts\reiniciar-datos.ps1.
param([int]$Fase = 0)
. "$PSScriptRoot\entorno.ps1"
Import-Entorno
Add-Type -AssemblyName System.Net.Http
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false

$Gateway = 'http://localhost:18080'
$Web = 'http://localhost:8081/sistema-pedidos'
$Resultados = New-Object Collections.Generic.List[object]

function New-Cliente {
  $manejador = New-Object Net.Http.HttpClientHandler
  $manejador.AllowAutoRedirect = $false
  $cliente = New-Object Net.Http.HttpClient $manejador
  $cliente.Timeout = [TimeSpan]::FromSeconds(20)
  return $cliente
}
$Api = New-Cliente

function Invoke-Http($Metodo, $Url, $Json, $Formulario, $Cliente = $Api) {
  $solicitud = New-Object Net.Http.HttpRequestMessage (New-Object Net.Http.HttpMethod $Metodo), $Url
  if ($null -ne $Json) { $solicitud.Content = New-Object Net.Http.StringContent $Json, ([Text.Encoding]::UTF8), 'application/json' }
  if ($Formulario) {
    $pares = New-Object 'Collections.Generic.Dictionary[string,string]'
    foreach ($k in $Formulario.Keys) { $pares[$k] = [string]$Formulario[$k] }
    $solicitud.Content = New-Object Net.Http.FormUrlEncodedContent $pares
  }
  # Un servicio caído cuenta como estado 0, para que la comprobación salga FAIL y el QA siga.
  try { $respuesta = $Cliente.SendAsync($solicitud).GetAwaiter().GetResult() }
  catch { return @{ Estado = 0; Texto = $_.Exception.Message; Json = $null; Destino = '' } }
  $texto = $respuesta.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  $objeto = $null
  if ("$($respuesta.Content.Headers.ContentType)" -match 'json') { $objeto = $texto | ConvertFrom-Json }
  return @{ Estado = [int]$respuesta.StatusCode; Texto = $texto; Json = $objeto; Destino = "$($respuesta.Headers.Location)" }
}

function Open-SesionWeb($Usuario, $Clave) {
  $cliente = New-Cliente
  $login = Invoke-Http GET "$Web/login" -Cliente $cliente
  $token = [regex]::Match($login.Texto, 'name="_csrf"[^>]*value="([^"]+)"').Groups[1].Value
  $r = Invoke-Http POST "$Web/login" -Formulario @{ username = $Usuario; password = $Clave; _csrf = $token } -Cliente $cliente
  if ($r.Destino -match 'error') { throw "No se pudo iniciar sesión como $Usuario." }
  return $cliente
}

function Get-TokenCsrf($Html) { [regex]::Match($Html, 'name="_csrf"\s+value="([^"]+)"').Groups[1].Value }

function Invoke-MySql($Sql) {
  $r = $Sql | docker compose -f "$Raiz\docker-compose.yml" exec -T mysql bash -c 'MYSQL_PWD=$MYSQL_ROOT_PASSWORD mysql -uroot -N -B pedidosdb'
  if ($LASTEXITCODE) { throw "Falló la consulta MySQL: $Sql" }
  return ($r -join "`n").Trim()
}

function Get-StockSqlServer($Codigo) {
  $sql = "SET NOCOUNT ON; SELECT stock FROM dbo.producto_inventario WHERE codigo = '$Codigo';`nGO"
  $r = $sql | docker compose -f "$Raiz\docker-compose.yml" exec -T sqlserver bash -c 'SQLCMDPASSWORD=$MSSQL_SA_PASSWORD /opt/mssql-tools18/bin/sqlcmd -C -S localhost -U sa -d InventarioDB -h -1 -W'
  if ($LASTEXITCODE) { throw 'Falló la consulta SQL Server.' }
  return [int](($r | Where-Object { $_ -match '^\d+$' }) | Select-Object -First 1)
}

function Test-Igual($Caso, $Comprobacion, $Esperado, $Observado) {
  # Un valor esperado vacío es un error de la propia comprobación: nunca aprueba.
  $ok = "$Esperado" -ne '' -and "$Esperado" -ceq "$Observado"
  $Resultados.Add([pscustomobject]@{ Caso = $Caso; Comprobacion = $Comprobacion; Esperado = "$Esperado"; Observado = "$Observado"; Resultado = $(if ($ok) { 'PASS' } else { 'FAIL' }) })
}

function New-Pedido($Cliente, $Codigo, $Cantidad) {
  Invoke-Http POST "$Gateway/api/v1/pedidos" (@{ cliente = $Cliente; productoCodigo = $Codigo; cantidad = $Cantidad } | ConvertTo-Json -Compress)
}

# Comprueba que cada proyecto en ejecución arrancó después del último cambio de su código.
function Test-CodigoActual {
  foreach ($nombre in 'discovery-server', 'api-gateway', 'inventario-service', 'pedidos-service', 'pedidos-reportes-service', 'pedidos-web-client') {
    $proceso = Get-ProcesoProyecto $nombre
    $cambio = Get-ChildItem "$Raiz\$nombre\src\main", "$Raiz\$nombre\pom.xml" -Recurse -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $estado = if (-not $proceso) { 'no lo inició iniciar.ps1' } elseif ($cambio.LastWriteTime -gt $proceso.StartTime) { 'código antiguo' } else { 'código actual' }
    Test-Igual 'Ejecución' $nombre 'código actual' $estado
  }
}

# ---------- Fase 0: base S15 funcionando ----------
function Test-Fase0 {
  if ((Get-StockSqlServer 'TEC-001') -lt 3) { throw 'Stock insuficiente de TEC-001. Ejecute scripts\reiniciar-datos.ps1.' }

  $apps = (Invoke-Http GET 'http://localhost:8761/eureka/apps' -Cliente $ApiJson).Json.applications.application
  foreach ($nombre in 'API-GATEWAY', 'PEDIDOS-SERVICE', 'PEDIDOS-REPORTES-SERVICE') {
    $estados = @($apps | Where-Object name -eq $nombre | ForEach-Object { $_.instance } | ForEach-Object { $_.status })
    Test-Igual 'F0 Eureka' "$nombre, una instancia" 'UP' ($estados -join ',')
  }

  $operador = Open-SesionWeb 'operador' $env:PEDIDOS_OPERADOR_PASSWORD
  $salud = [ordered]@{
    'discovery-server' = 'http://localhost:8761/actuator/health'
    'api-gateway' = "$Gateway/actuator/health"
    'pedidos-service' = 'http://localhost:8085/actuator/health'
    'pedidos-reportes-service' = 'http://localhost:8083/pedidos-reportes-service/actuator/health'
    'pedidos-web-client' = "$Web/actuator/health"
  }
  foreach ($nombre in $salud.Keys) {
    $r = Invoke-Http GET $salud[$nombre] -Cliente $operador
    Test-Igual 'F0 Actuator' "health de $nombre" '200 UP' "$($r.Estado) $($r.Json.status)"
  }

  # Registro integrado: API, MySQL, Jakarta y SQL Server deben coincidir.
  $stockAntes = Get-StockSqlServer 'TEC-001'
  $filasAntes = [int](Invoke-MySql 'SELECT COUNT(*) FROM pedido;')
  $r = New-Pedido 'QA María Núñez' 'TEC-001' 2
  Test-Igual 'F0 Registro' 'POST /api/v1/pedidos' 201 $r.Estado
  if (-not $r.Json.id) { throw "No se registró el pedido de prueba: $($r.Texto)" }
  Test-Igual 'F0 Registro' 'precio y total en la respuesta' '120.00|240.00' "$($r.Json.precioUnitario)|$($r.Json.total)"
  $fila = Invoke-MySql "SELECT CONCAT_WS('|', HEX(cliente), producto_codigo, cantidad, total) FROM pedido WHERE id = $($r.Json.id);"
  $nombreHex = -join ([Text.Encoding]::UTF8.GetBytes('QA María Núñez') | ForEach-Object { $_.ToString('X2') })
  Test-Igual 'F0 Registro' 'fila en MySQL con el mismo ID' "$nombreHex|TEC-001|2|240.00" $fila
  Test-Igual 'F0 Registro' 'stock en SQL Server' ($stockAntes - 2) (Get-StockSqlServer 'TEC-001')
  Test-Igual 'F0 Registro' 'stock público por Gateway' ($stockAntes - 2) (Invoke-Http GET "$Gateway/api/v1/inventario/productos/codigo/TEC-001/stock").Json.stock

  # Un rechazo de Inventario no deja pedido ni cambia stock.
  Test-Igual 'F0 Rechazo' 'pedido con stock insuficiente' 400 (New-Pedido 'QA Sin Stock' 'TEC-001' 9999).Estado
  Test-Igual 'F0 Rechazo' 'filas en MySQL' ($filasAntes + 1) (Invoke-MySql 'SELECT COUNT(*) FROM pedido;')
  Test-Igual 'F0 Rechazo' 'stock sin cambios' ($stockAntes - 2) (Get-StockSqlServer 'TEC-001')

  # Rutas que ya existían en S15.
  $id = $r.Json.id
  $lista = Invoke-Http GET "$Gateway/api/v1/pedidos"
  Test-Igual 'F0 Rutas previas' 'GET /api/v1/pedidos trae el nuevo' "200 $id" "$($lista.Estado) $(@($lista.Json | Where-Object id -eq $id).id)"
  Test-Igual 'F0 Rutas previas' 'GET /api/v1/reportes/{id}' "200 $($r.Json.id)" ("{0} {1}" -f ($x = Invoke-Http GET "$Gateway/api/v1/reportes/$($r.Json.id)").Estado, $x.Json.id)
  Test-Igual 'F0 Rutas previas' 'GET /api/v1/reportes/{id} inexistente' 404 (Invoke-Http GET "$Gateway/api/v1/reportes/99999999").Estado
  $porCliente = Invoke-Http GET "$Gateway/api/v1/reportes?cliente=QA"
  Test-Igual 'F0 Rutas previas' 'GET /api/v1/reportes?cliente= trae el nuevo' "200 $id" "$($porCliente.Estado) $(@($porCliente.Json | Where-Object id -eq $id).id)"
  $resumen = Invoke-Http GET "$Gateway/api/v1/reportes/estadisticas/resumen"
  Test-Igual 'F0 Rutas previas' 'resumen: pedidos e importe de MySQL' (Invoke-MySql "SELECT CONCAT_WS('|', COUNT(*), SUM(total)) FROM pedido;") "$($resumen.Json.totalPedidos)|$($resumen.Json.importeAcumulado)"
  $productos = Invoke-Http GET "$Gateway/api/v1/reportes/estadisticas/productos"
  Test-Igual 'F0 Rutas previas' 'productos: unidades de TEC-001 en MySQL' (Invoke-MySql "SELECT SUM(cantidad) FROM pedido WHERE producto_codigo = 'TEC-001';") "$(($productos.Json | Where-Object { $_.PSObject.Properties.Value -contains 'TEC-001' }).PSObject.Properties | Where-Object Name -match 'unidades' | ForEach-Object Value)"
  Test-Igual 'F0 Rutas previas' 'catálogo público' 'LAP-001,MON-001,TEC-001' (@((Invoke-Http GET "$Gateway/api/v1/inventario/productos").Json.codigo | Sort-Object) -join ',')

  # Web: sesión, roles y CSRF heredados.
  Test-Igual 'F0 Web' 'GET /pedidos sin sesión redirige a login' 302 (Invoke-Http GET "$Web/pedidos").Estado
  $pagina = Invoke-Http GET "$Web/pedidos" -Cliente $operador
  Test-Igual 'F0 Web' 'GET /pedidos como operador' 200 $pagina.Estado
  $alta = Invoke-Http POST "$Web/pedidos" -Formulario @{ cliente = 'QA Web'; productoCodigo = 'TEC-001'; cantidad = 1; _csrf = (Get-TokenCsrf $pagina.Texto) } -Cliente $operador
  Test-Igual 'F0 Web' 'POST /pedidos redirige tras registrar' $true ($alta.Estado -eq 302 -and $alta.Destino -match '/pedidos\?creado=\d+')
  Test-Igual 'F0 Web' 'POST /pedidos sin token CSRF' 403 (Invoke-Http POST "$Web/pedidos" -Formulario @{ cliente = 'QA'; productoCodigo = 'TEC-001'; cantidad = 1 } -Cliente $operador).Estado
  $consulta = Open-SesionWeb 'consulta' $env:PEDIDOS_CONSULTA_PASSWORD
  $vista = Invoke-Http GET "$Web/pedidos" -Cliente $consulta
  Test-Igual 'F0 Web' 'GET /pedidos como consulta' 200 $vista.Estado
  Test-Igual 'F0 Web' 'POST /pedidos como consulta' 403 (Invoke-Http POST "$Web/pedidos" -Formulario @{ cliente = 'QA'; productoCodigo = 'TEC-001'; cantidad = 1; _csrf = (Get-TokenCsrf $vista.Texto) } -Cliente $consulta).Estado
  Test-Igual 'F0 Web' 'GET /reportes/pedidos como operador' 200 (Invoke-Http GET "$Web/reportes/pedidos?cliente=QA" -Cliente $operador).Estado
}

$ApiJson = New-Cliente
$ApiJson.DefaultRequestHeaders.Add('Accept', 'application/json')

if (-not (Get-Command "Test-Fase$Fase" -ErrorAction SilentlyContinue)) { throw "No hay comprobaciones para la fase $Fase." }

# Si una fase se interrumpe, queda como FAIL y la evidencia se escribe igual.
Test-CodigoActual
for ($n = 0; $n -le $Fase; $n++) {
  try { & "Test-Fase$n" } catch { Test-Igual "F$n" 'la fase termina sin interrumpirse' 'sí' "no: $($_.Exception.Message)" }
}

$fallos = @($Resultados | Where-Object Resultado -eq 'FAIL').Count
$cambios = if (git -C $Raiz status --porcelain -- . ':!evidencias') { ' con cambios sin confirmar' }
$salida = @("QA acumulado hasta la fase $Fase. $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'). Commit $(git -C $Raiz rev-parse --short HEAD)$cambios.")
$salida += ($Resultados | Format-Table Resultado, Caso, Comprobacion, Esperado, Observado -AutoSize | Out-String -Width 400).TrimEnd()
$salida += "", "Total: $($Resultados.Count). Aprobadas: $($Resultados.Count - $fallos). Fallidas: $fallos."
$salida | ForEach-Object { Write-Output $_ }
$destino = Join-Path $Raiz "evidencias\qa\fase-$Fase.txt"
[IO.File]::WriteAllText($destino, (($salida -join "`n") -replace "`r", ''), (New-Object Text.UTF8Encoding $false))
if ($fallos) { exit 1 }
