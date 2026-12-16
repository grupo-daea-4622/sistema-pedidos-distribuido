# Comprobaciones de punta a punta, acumuladas por fase. Con -Fase 2 ejecuta las fases 0, 1 y 2.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\qa.ps1. Sin -Fase ejecuta las seis.
# Requisitos: sistema iniciado y bases de datos en los contenedores de docker-compose.yml.
# Registra pedidos de prueba y descuenta stock. Para volver al inicio: scripts\reiniciar-datos.ps1.
param([int]$Fase = 5)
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

# docker compose escribe el avance en la salida de error, que PowerShell trataría como fallo.
function Invoke-Compose($Accion, $Servicio) {
  $ErrorActionPreference = 'Continue'
  docker compose -f "$Raiz\docker-compose.yml" $Accion $Servicio 2>&1 | Out-Null
  if ($LASTEXITCODE) { throw "Falló docker compose $Accion $Servicio." }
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
  if ((Get-StockSqlServer 'TEC-001') -lt 15) { throw 'Stock insuficiente de TEC-001. Ejecute scripts\reiniciar-datos.ps1.' }

  $apps = (Invoke-Http GET 'http://localhost:8761/eureka/apps' -Cliente $ApiJson).Json.applications.application
  foreach ($nombre in 'API-GATEWAY', 'PEDIDOS-SERVICE', 'PEDIDOS-REPORTES-SERVICE') {
    $estados = @($apps | Where-Object name -eq $nombre | ForEach-Object { $_.instance } | ForEach-Object { $_.status })
    Test-Igual 'C7 Eureka' "$nombre, una instancia" 'UP' ($estados -join ',')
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
    Test-Igual 'C7 Actuator' "health de $nombre" '200 UP' "$($r.Estado) $($r.Json.status)"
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

# ---------- Datos comunes de las fases de revisión ----------
function Send-Revision($Base, $Id, $Observacion) {
  Invoke-Http POST "$Base/api/v1/pedidos/$Id/revisiones" (@{ observacion = $Observacion } | ConvertTo-Json -Compress)
}

# Bandera del pedido, cantidad de revisiones y texto guardado.
function Get-RevisionMySql($Id) {
  Invoke-MySql "SELECT CONCAT_WS('|', p.revisado, COUNT(r.id), COALESCE(MAX(r.observacion), '-')) FROM pedido p LEFT JOIN pedido_revision r ON r.pedido_id = p.id WHERE p.id = $Id GROUP BY p.id, p.revisado;"
}

# Entra a MySQL con el usuario de Reportes e intenta leer las dos tablas.
function Get-AccesoReportes {
  # El # final absorbe el salto de línea de Windows que agrega PowerShell.
  $orden = 'for t in pedido pedido_revision; do MYSQL_PWD=$REPORTES_DB_PASSWORD mysql -uspedidos_reportes -h127.0.0.1 -N -B pedidosdb -e "SELECT COUNT(*) FROM $t" 2>&1; done #'
  $r = @($orden | docker compose -f "$Raiz\docker-compose.yml" exec -T mysql bash)
  return "pedido: $(if ($r[0] -match '^\d+$') { 'sí' } else { $r[0] }), pedido_revision: $(if ($r[1] -match 'ERROR 1142') { 'denegado' } else { $r[1] })"
}

# Estado del pedido en la JSP: la celda de su fila.
function Get-EstadoJsp($Html, $Id) {
  $fila = [regex]::Match($Html, '(?s)<tr[^>]*id="pedido-' + $Id + '".*?</tr>').Value
  if (-not $fila) { return 'no aparece' }
  if ($fila -match 'estado-revisado') { return 'Revisado' }
  return 'Pendiente'
}

function Get-IdsMySql($Condicion) { Invoke-MySql "SELECT COALESCE(GROUP_CONCAT(id ORDER BY id DESC), 'ninguno') FROM pedido WHERE $Condicion;" }

# ---------- Fase 1: revisión transaccional en pedidos-service ----------
function Test-Fase1 {
  $directo = 'http://localhost:8085'
  $id = (New-Pedido 'QA Revisión' 'TEC-001' 1).Json.id
  $pendiente = (New-Pedido 'QA Pendiente' 'TEC-001' 1).Json.id
  $stock = Get-StockSqlServer 'TEC-001'

  foreach ($caso in @(@('vacía', ''), @('con espacios', '   '), @('de 251 caracteres', ('x' * 251)))) {
    Test-Igual 'F1 Validación' "observación $($caso[0])" 400 (Send-Revision $directo $id $caso[1]).Estado
  }
  Test-Igual 'F1 Validación' 'sin cambios parciales en MySQL' '0|0|-' (Get-RevisionMySql $id)

  $r = Send-Revision $directo $id 'Conforme, revisión válida'
  Test-Igual 'F1 Revisión' 'POST revisión válida' "201|$id|True|Conforme, revisión válida" "$($r.Estado)|$($r.Json.pedidoId)|$($r.Json.revisado)|$($r.Json.observacion)"
  Test-Igual 'F1 Revisión' 'bandera y fila única en MySQL' '1|1' ((Get-RevisionMySql $id) -replace '\|[^|]*$')
  $guardada = Invoke-MySql "SELECT DATE_FORMAT(fecha_revision, '%Y-%m-%dT%H:%i:%s') FROM pedido_revision WHERE pedido_id = $id;"
  Test-Igual 'F1 Revisión' 'fechaRevision igual a la guardada' $guardada "$($r.Json.fechaRevision)".Substring(0, 19)
  Test-Igual 'F1 Duplicada' 'segunda revisión' 409 (Send-Revision $directo $id 'Segunda').Estado
  Test-Igual 'F1 Duplicada' 'observación y filas sin cambios' 'Conforme|1' (Invoke-MySql "SELECT CONCAT_WS('|', LEFT(MAX(observacion), 8), COUNT(*)) FROM pedido_revision WHERE pedido_id = $id;")
  Test-Igual 'F1 Validación' 'ID inexistente' 404 (Send-Revision $directo 99999999 'Conforme').Estado
  Test-Igual 'F1 Validación' 'ID cero' 400 (Send-Revision $directo 0 'Conforme').Estado
  Test-Igual 'F1 Revisión' 'stock sin cambios' $stock (Get-StockSqlServer 'TEC-001')

  $lista = "$directo/api/v1/pedidos/revisiones"
  Test-Igual 'F1 Listado' 'REVISADO coincide con MySQL' (Get-IdsMySql 'revisado = TRUE') (@((Invoke-Http GET "${lista}?estado=REVISADO").Json.pedidoId) -join ',')
  Test-Igual 'F1 Listado' 'PENDIENTE coincide con MySQL' (Get-IdsMySql 'revisado = FALSE') (@((Invoke-Http GET "${lista}?estado=PENDIENTE").Json.pedidoId) -join ',')
  Test-Igual 'F1 Listado' 'sin filtro coincide con MySQL' (Get-IdsMySql 'TRUE') (@((Invoke-Http GET $lista).Json.pedidoId) -join ',')
  Test-Igual 'F1 Listado' 'estado desconocido' 400 (Invoke-Http GET "${lista}?estado=ANULADO").Estado
  Test-Igual 'F1 Permisos' 'spedidos_reportes lee pedido y no pedido_revision' 'pedido: sí, pedido_revision: denegado' (Get-AccesoReportes)
}

# ---------- Fase 2: consultas de revisiones en Reportes ----------
function Test-Fase2 {
  $lista = "$Gateway/api/v1/reportes/revisiones"
  foreach ($caso in @(@('REVISADO', 'revisado = TRUE'), @('PENDIENTE', 'revisado = FALSE'))) {
    $r = Invoke-Http GET "${lista}?estado=$($caso[0])"
    Test-Igual 'F2 Listado' "$($caso[0]) coincide con MySQL" "200 $(Get-IdsMySql $caso[1])" "$($r.Estado) $(@($r.Json.pedidoId) -join ',')"
  }
  $origen = Invoke-Http GET 'http://localhost:8085/api/v1/pedidos/revisiones'
  $r = Invoke-Http GET $lista
  Test-Igual 'F2 Listado' 'mismo JSON que pedidos-service' '200 200 igual' "$($origen.Estado) $($r.Estado) $(if ($origen.Texto -ceq $r.Texto) { 'igual' } else { 'distinto' })"
  Test-Igual 'F2 Listado' 'estado desconocido' 400 (Invoke-Http GET "${lista}?estado=ANULADO").Estado
  $r = Invoke-Http GET "$Gateway/api/v1/reportes/estadisticas/revisiones"
  $esperado = Invoke-MySql "SELECT CONCAT_WS('|', COUNT(*), SUM(revisado), SUM(NOT revisado), ROUND(100 * SUM(revisado) / COUNT(*), 2)) FROM pedido;"
  $porcentaje = ([decimal]$r.Json.porcentajeRevisado).ToString('0.00', [Globalization.CultureInfo]::InvariantCulture)
  Test-Igual 'F2 Resumen' 'totales y porcentaje de MySQL' "200 $esperado" "$($r.Estado) $($r.Json.totalPedidos)|$($r.Json.totalRevisados)|$($r.Json.totalPendientes)|$porcentaje"
}

# ---------- Fase 3: rutas del Gateway ----------
function Test-Fase3 {
  $id = (New-Pedido 'QA Gateway' 'TEC-001' 1).Json.id
  Test-Igual 'F3 Ruta pública' 'POST revisión' "201 $id" ("{0} {1}" -f ($r = Send-Revision $Gateway $id 'Conforme').Estado, $r.Json.pedidoId)
  Test-Igual 'F3 Ruta pública' 'POST revisión repetida' 409 (Send-Revision $Gateway $id 'Otra').Estado
  Test-Igual 'F3 Ruta pública' 'POST revisión vacía' 400 (Send-Revision $Gateway $id '').Estado
  Test-Igual 'F3 Ruta pública' 'POST revisión de ID inexistente' 404 (Send-Revision $Gateway 99999999 'Conforme').Estado
  Test-Igual 'C7 No publicada' 'GET /api/v1/pedidos/revisiones' 404 (Invoke-Http GET "$Gateway/api/v1/pedidos/revisiones").Estado
  $stock = Get-StockSqlServer 'TEC-001'
  Test-Igual 'C7 No publicada' 'POST de reserva' 404 (Invoke-Http POST "$Gateway/api/v1/inventario/productos/codigo/TEC-001/reservas" '{"cantidad":1}').Estado
  Test-Igual 'C7 No publicada' 'POST de reserva con la ruta interna' 404 (Invoke-Http POST "$Gateway/inventario-service/api/inventario/productos/codigo/TEC-001/reservas" '{"cantidad":1}').Estado
  Test-Igual 'C7 No publicada' 'stock sin cambios' $stock (Get-StockSqlServer 'TEC-001')
}

# ---------- Fase 4: pantalla de supervisión ----------
function Test-Fase4 {
  $vista = "$Web/supervision/pedidos"
  $id = (New-Pedido 'QA Supervisión' 'TEC-001' 1).Json.id
  Test-Igual 'F4 Seguridad' 'sin sesión redirige a login' 302 (Invoke-Http GET $vista).Estado
  $operador = Open-SesionWeb 'operador' $env:PEDIDOS_OPERADOR_PASSWORD
  $consulta = Open-SesionWeb 'consulta' $env:PEDIDOS_CONSULTA_PASSWORD

  $pagina = Invoke-Http GET $vista -Cliente $consulta
  $verPedido = $pagina.Texto.Contains('id="pedido-' + $id + '"')
  Test-Igual 'F4 Seguridad' 'consulta ve la lista sin formularios de revisión' '200 True False' "$($pagina.Estado) $verPedido $($pagina.Texto.Contains('/revisar'))"
  Test-Igual 'F4 Seguridad' 'consulta no puede revisar' 403 (Invoke-Http POST "$vista/$id/revisar" -Formulario @{ observacion = 'No'; _csrf = (Get-TokenCsrf $pagina.Texto) } -Cliente $consulta).Estado
  Test-Igual 'F4 Seguridad' 'operador sin token CSRF' 403 (Invoke-Http POST "$vista/$id/revisar" -Formulario @{ observacion = 'No' } -Cliente $operador).Estado

  $token = Get-TokenCsrf (Invoke-Http GET $vista -Cliente $operador).Texto
  $r = Invoke-Http POST "$vista/$id/revisar" -Formulario @{ observacion = '   '; _csrf = $token } -Cliente $operador
  Test-Igual 'F4 Errores' 'observación vacía: mensaje y sin cambios' '400 True 0|0|-' "$($r.Estado) $($r.Texto -match 'La observación es obligatoria') $(Get-RevisionMySql $id)"
  $r = Invoke-Http POST "$vista/$id/revisar" -Formulario @{ observacion = 'Visto <b>web</b>'; _csrf = $token } -Cliente $operador
  Test-Igual 'F4 PRG' 'revisión válida redirige' '302 True' "$($r.Estado) $($r.Destino -match '/supervision/pedidos$')"
  $pagina = Invoke-Http GET $vista -Cliente $operador
  Test-Igual 'F4 PRG' 'confirmación y observación escapada' 'True True' "$($pagina.Texto.Contains('Pedido #' + $id + ' revisado correctamente')) $($pagina.Texto.Contains('Visto &lt;b&gt;web&lt;/b&gt;'))"
  $r = Invoke-Http GET $vista -Cliente $operador
  Test-Igual 'F4 PRG' 'el aviso no se repite al recargar' '200 False' "$($r.Estado) $($r.Texto -match 'revisado correctamente')"
  $r = Invoke-Http POST "$vista/$id/revisar" -Formulario @{ observacion = 'Otra'; _csrf = $token } -Cliente $operador
  Test-Igual 'F4 Errores' 'revisión repetida' '409 True' "$($r.Estado) $($r.Texto.Contains('El pedido con ID ' + $id + ' ya fue revisado'))"

  $resumen = (Invoke-Http GET "$Gateway/api/v1/reportes/estadisticas/revisiones").Json
  foreach ($campo in 'totalPedidos', 'totalRevisados', 'totalPendientes') {
    Test-Igual 'F4 Resumen' "$campo igual a Reportes" $resumen.$campo ([regex]::Match($pagina.Texto, 'id="' + $campo + '">(\d+)<').Groups[1].Value)
  }
  $otro = Get-IdsMySql 'revisado = FALSE' | ForEach-Object { ($_ -split ',')[0] }
  foreach ($caso in @(@('PENDIENTE', 'Pendiente', 'no aparece'), @('REVISADO', 'no aparece', 'Revisado'))) {
    $r = Invoke-Http GET "${vista}?estado=$($caso[0])" -Cliente $operador
    Test-Igual 'F4 Filtro' "$($caso[0]): pendiente #$otro y revisado #$id" "200 $($caso[1]), $($caso[2])" "$($r.Estado) $(Get-EstadoJsp $r.Texto $otro), $(Get-EstadoJsp $r.Texto $id)"
  }
}

# ---------- Fase 5: Postman y fallos controlados ----------
function Invoke-Script($Nombre) {
  # Proceso aparte con salida a archivo: los servicios iniciados no heredan la salida del QA.
  $p = Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\$Nombre`"" `
    -PassThru -WindowStyle Hidden -RedirectStandardOutput "$Raiz\logs\qa-$Nombre.txt"
  $null = $p.Handle
  $p.WaitForExit()
  return $p.ExitCode
}

# Casos C1 a C5 del enunciado con un mismo pedido, siempre por el Gateway y la Web.
function Test-Casos {
  $reportes = "$Gateway/api/v1/reportes"
  $operador = Open-SesionWeb 'operador' $env:PEDIDOS_OPERADOR_PASSWORD
  function Get-Jsp($Id) { Get-EstadoJsp (Invoke-Http GET "$Web/supervision/pedidos" -Cliente $operador).Texto $Id }
  function Get-Reporte($Id) {
    $p = (Invoke-Http GET "$reportes/revisiones").Json | Where-Object pedidoId -eq $Id
    return "$($p.pedidoId)|$($p.revisado)|$(if ($p.observacion) { $p.observacion } else { '-' })"
  }
  function Get-Resumen { $s = (Invoke-Http GET "$reportes/estadisticas/revisiones").Json; return "$($s.totalPedidos)|$($s.totalRevisados)|$($s.totalPendientes)" }

  $stock = Get-StockSqlServer 'TEC-001'
  $r = New-Pedido 'QA Casos' 'TEC-001' 2
  $id = $r.Json.id
  Test-Igual 'C1 Registro' "pedido #$id en MySQL: cliente, cantidad y total" "QA Casos|2|$([decimal]$r.Json.precioUnitario * 2)" (Invoke-MySql "SELECT CONCAT_WS('|', cliente, cantidad, total) FROM pedido WHERE id = $id;")
  Test-Igual 'C1 Registro' 'stock en SQL Server antes y después' "$stock, $($stock - 2)" "$stock, $(Get-StockSqlServer 'TEC-001')"

  foreach ($caso in @(@('observación vacía', $id, '  ', 400), @('ID inexistente', 99999999, 'Conforme', 404))) {
    Test-Igual 'C4 Validaciones' $caso[0] $caso[3] (Send-Revision $Gateway $caso[1] $caso[2]).Estado
  }
  Test-Igual 'C4 Validaciones' 'estado inválido' 400 (Invoke-Http GET "$reportes/revisiones?estado=ANULADO").Estado
  Test-Igual 'C4 Validaciones' "pedido #$id sin cambios: bandera, filas, observación" '0|0|-' (Get-RevisionMySql $id)

  $total, $revisados, $pendientes = (Get-Resumen) -split '\|' | ForEach-Object { [int]$_ }
  Test-Igual 'C2 Revisión válida' 'POST por Gateway' 201 (Send-Revision $Gateway $id 'Conforme').Estado
  Test-Igual 'C2 Revisión válida' "MySQL #${id}: bandera, filas, observación" '1|1|Conforme' (Get-RevisionMySql $id)
  Test-Igual 'C2 Revisión válida' "JSP #$id" 'Revisado' (Get-Jsp $id)
  Test-Igual 'C2 Revisión válida' "listado de Reportes #$id" "$id|True|Conforme" (Get-Reporte $id)
  $despues = "$total|$($revisados + 1)|$($pendientes - 1)"
  Test-Igual 'C2 Revisión válida' 'resumen: total, revisados, pendientes' $despues (Get-Resumen)

  Test-Igual 'C3 Duplicada' 'segundo POST por Gateway' 409 (Send-Revision $Gateway $id 'Otra observación').Estado
  Test-Igual 'C3 Duplicada' "MySQL #${id}: bandera, filas, observación" '1|1|Conforme' (Get-RevisionMySql $id)
  Test-Igual 'C3 Duplicada' 'resumen sin cambios' $despues (Get-Resumen)

  $pendiente = (New-Pedido 'QA Casos pendiente' 'TEC-001' 1).Json.id
  foreach ($caso in @(@('PENDIENTE', $false, $true), @('REVISADO', $true, $false))) {
    $ids = @((Invoke-Http GET "$reportes/revisiones?estado=$($caso[0])").Json.pedidoId)
    Test-Igual 'C5 Consultas' "$($caso[0]) contiene #$id, #$pendiente" "$($caso[1]), $($caso[2])" "$($id -in $ids), $($pendiente -in $ids)"
  }
  Test-Igual 'C5 Consultas' 'resumen igual a MySQL' (Invoke-MySql "SELECT CONCAT_WS('|', COUNT(*), SUM(revisado), SUM(NOT revisado)) FROM pedido;") (Get-Resumen)
}

function Test-Fase5 {
  Test-Casos
  Test-Igual 'F5 Postman' 'colección completa sin fallos' 0 (Invoke-Script 'ejecutar-postman.ps1')
  $runner = [xml](Get-Content "$Raiz\evidencias\postman\runner.xml" -Raw -Encoding UTF8)
  Test-Igual 'F5 Postman' 'al menos 8 solicitudes con aserciones' $true (@($runner.SelectNodes('//testsuite[testcase]')).Count -ge 8)

  # El permiso de INSERT se retira un momento para que MySQL falle en el paso elegido.
  $id = (New-Pedido 'QA Rollback' 'TEC-001' 1).Json.id
  Invoke-MySql "REVOKE INSERT ON pedidosdb.pedido_revision FROM 'spedidos_app'@'%';" | Out-Null
  try { $r = Send-Revision $Gateway $id 'No debe guardarse' }
  finally { Invoke-MySql "GRANT SELECT, INSERT ON pedidosdb.pedido_revision TO 'spedidos_app'@'%';" | Out-Null }
  Test-Igual 'C6 Rollback' 'falla el INSERT después del UPDATE' '500 sin trazas' "$($r.Estado) $(if ($r.Texto -match 'SQL|Exception') { 'con trazas' } else { 'sin trazas' })"
  Test-Igual 'C6 Rollback' 'la bandera se revirtió y no hay revisión' '0|0|-' (Get-RevisionMySql $id)
  Test-Igual 'C6 Rollback' 'el pedido se puede revisar después' 201 (Send-Revision $Gateway $id 'Conforme').Estado

  $stock = Get-StockSqlServer 'TEC-001'
  $filas = [int](Invoke-MySql 'SELECT COUNT(*) FROM pedido;')
  Invoke-MySql "REVOKE INSERT ON pedidosdb.pedido FROM 'spedidos_app'@'%';" | Out-Null
  try { $r = New-Pedido 'QA Sin MySQL' 'TEC-001' 1 }
  finally { Invoke-MySql "GRANT INSERT ON pedidosdb.pedido TO 'spedidos_app'@'%';" | Out-Null }
  Test-Igual 'F5 Consistencia' 'MySQL falla con la reserva confirmada' 500 $r.Estado
  Test-Igual 'F5 Consistencia' 'no se guardó el pedido' $filas (Invoke-MySql 'SELECT COUNT(*) FROM pedido;')
  Test-Igual 'F5 Consistencia' 'SQL Server conserva la reserva de 1 unidad' ($stock - 1) (Get-StockSqlServer 'TEC-001')

  # Con SQL Server en pausa, Inventario no contesta y vence la espera de Pedidos.
  $filas = [int](Invoke-MySql 'SELECT COUNT(*) FROM pedido;')
  Invoke-Compose 'pause' 'sqlserver'
  try { $r = New-Pedido 'QA Espera' 'TEC-001' 1 } finally { Invoke-Compose 'unpause' 'sqlserver' }
  Test-Igual 'F5 Espera vencida' 'Inventario no contesta a tiempo' 503 $r.Estado
  Test-Igual 'F5 Espera vencida' 'no se guardó el pedido' $filas (Invoke-MySql 'SELECT COUNT(*) FROM pedido;')
  Start-Sleep -Seconds 10

  $stock = Get-StockSqlServer 'TEC-001'
  Stop-Proyecto 'inventario-service' | Out-Null
  try {
    Test-Igual 'F5 Caída de Inventario' 'registrar un pedido' 503 (New-Pedido 'QA Sin Inventario' 'TEC-001' 1).Estado
    Test-Igual 'F5 Caída de Inventario' 'Gateway: catálogo' 503 (Invoke-Http GET "$Gateway/api/v1/inventario/productos").Estado
    Test-Igual 'F5 Caída de Inventario' 'no se guardó el pedido y el stock no cambió' "$filas, $stock" "$(Invoke-MySql 'SELECT COUNT(*) FROM pedido;'), $(Get-StockSqlServer 'TEC-001')"
    Test-Igual 'F5 Caída de Inventario' 'las revisiones siguen disponibles' 200 (Invoke-Http GET "$Gateway/api/v1/reportes/revisiones").Estado
  } finally {
    Test-Igual 'F5 Recuperación' 'iniciar.ps1 repone Inventario' 0 (Invoke-Script 'iniciar.ps1')
  }
  Test-Igual 'F5 Recuperación' 'catálogo por Gateway' 200 (Invoke-Http GET "$Gateway/api/v1/inventario/productos").Estado

  $operador = Open-SesionWeb 'operador' $env:PEDIDOS_OPERADOR_PASSWORD
  Stop-Proyecto 'pedidos-service' | Out-Null
  try {
    Test-Igual 'F5 Caída de Pedidos' 'Gateway: GET /api/v1/pedidos' 503 (Invoke-Http GET "$Gateway/api/v1/pedidos").Estado
    Test-Igual 'F5 Caída de Pedidos' 'Reportes: listado de revisiones' 503 (Invoke-Http GET "$Gateway/api/v1/reportes/revisiones").Estado
    Test-Igual 'F5 Caída de Pedidos' 'Reportes: resumen de revisiones' 503 (Invoke-Http GET "$Gateway/api/v1/reportes/estadisticas/revisiones").Estado
    Test-Igual 'F5 Caída de Pedidos' 'Reportes: consulta previa sigue disponible' 200 (Invoke-Http GET "$Gateway/api/v1/reportes/estadisticas/resumen").Estado
    $r = Invoke-Http GET "$Web/supervision/pedidos" -Cliente $operador
    Test-Igual 'F5 Caída de Pedidos' 'Web: mensaje comprensible y sin trazas' '503 True False' "$($r.Estado) $($r.Texto.Contains('No fue posible consultar las revisiones')) $($r.Texto -match 'Exception')"
  } finally {
    Test-Igual 'F5 Recuperación' 'iniciar.ps1 repone Pedidos' 0 (Invoke-Script 'iniciar.ps1')
  }
  # Varias consultas seguidas: "Sistema listo" no debe llegar antes de que Eureka se estabilice.
  $malas = 0
  1..30 | ForEach-Object { if ((Invoke-Http GET "$Gateway/api/v1/reportes/revisiones").Estado -ne 200) { $malas++ }; Start-Sleep -Milliseconds 500 }
  Test-Igual 'F5 Recuperación' 'consultas fallidas de 30 tras el arranque' 0 $malas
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
$columnas = 'Resultado', 'Caso', 'Comprobacion', 'Esperado', 'Observado'
$anchos = @{}
foreach ($c in $columnas) { $anchos[$c] = ($Resultados | ForEach-Object { $_.$c.Length } | Measure-Object -Maximum).Maximum, $c.Length | Measure-Object -Maximum | ForEach-Object Maximum }
$salida += ($columnas | ForEach-Object { $_.PadRight($anchos[$_]) }) -join '  '
$salida += $Resultados | ForEach-Object { $fila = $_; (($columnas | ForEach-Object { $fila.$_.PadRight($anchos[$_]) }) -join '  ').TrimEnd() }
$salida += "", "Total: $($Resultados.Count). Aprobadas: $($Resultados.Count - $fallos). Fallidas: $fallos."
$salida | ForEach-Object { Write-Output $_ }
$destino = Join-Path $Raiz "evidencias\qa\fase-$Fase.txt"
[IO.File]::WriteAllText($destino, (($salida -join "`n") -replace "`r", ''), (New-Object Text.UTF8Encoding $false))
if ($fallos) { exit 1 }
