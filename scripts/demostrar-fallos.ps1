# Muestra, con datos antes y después, los dos fallos de MySQL que analiza el informe:
#   1. Falla el INSERT de la revisión después del UPDATE: la transacción local revierte todo.
#   2. Falla el INSERT del pedido con la reserva ya confirmada: el stock queda descontado.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\demostrar-fallos.ps1
# Para provocar cada fallo retira un momento el permiso de INSERT de spedidos_app y lo repone.
# Requisitos: sistema iniciado y bases en los contenedores de docker-compose.yml.
. "$PSScriptRoot\entorno.ps1"
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$Gateway = 'http://localhost:18080/api/v1'
$lineas = New-Object Collections.Generic.List[string]

function Write-Linea($Texto) { $lineas.Add($Texto); Write-Host $Texto }

function Invoke-MySql($Sql) {
  $r = $Sql | docker compose -f "$Raiz\docker-compose.yml" exec -T mysql bash -c 'MYSQL_PWD=$MYSQL_ROOT_PASSWORD mysql -uroot -N -B pedidosdb'
  if ($LASTEXITCODE) { throw "Falló la consulta MySQL: $Sql" }
  return ($r -join ' ').Trim()
}

function Send-Post($Ruta, $Datos) {
  $cuerpo = [Text.Encoding]::UTF8.GetBytes(($Datos | ConvertTo-Json -Compress))
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Method Post -ContentType 'application/json' -Body $cuerpo "$Gateway/$Ruta"
    return @{ Estado = [int]$r.StatusCode; Texto = $r.Content }
  } catch {
    if (-not $_.Exception.Response) { throw }
    $lector = New-Object IO.StreamReader $_.Exception.Response.GetResponseStream(), ([Text.Encoding]::UTF8)
    return @{ Estado = [int]$_.Exception.Response.StatusCode; Texto = $lector.ReadToEnd() }
  }
}

# Ejecuta la acción sin permiso de INSERT en la tabla indicada y siempre lo repone.
function Invoke-SinInsert($Tabla, $Accion) {
  Invoke-MySql "REVOKE INSERT ON pedidosdb.$Tabla FROM 'spedidos_app'@'%';" | Out-Null
  try { & $Accion } finally { Invoke-MySql "GRANT INSERT ON pedidosdb.$Tabla TO 'spedidos_app'@'%';" | Out-Null }
}

function Get-Revision($Id) { Invoke-MySql "SELECT CONCAT('revisado=', p.revisado, ', filas en pedido_revision=', COUNT(r.id)) FROM pedido p LEFT JOIN pedido_revision r ON r.pedido_id = p.id WHERE p.id = $Id GROUP BY p.id, p.revisado;" }
function Get-Conteos {
  $stock = (Invoke-RestMethod "$Gateway/inventario/productos/codigo/TEC-001/stock").stock
  return "stock de TEC-001=$stock, pedidos en MySQL=$(Invoke-MySql 'SELECT COUNT(*) FROM pedido;')"
}

Write-Linea "Fallos controlados. $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'). Commit $(git -C $Raiz rev-parse --short HEAD)."
Write-Linea ''
$id = ((Send-Post 'pedidos' @{ cliente = 'Demo Rollback'; productoCodigo = 'TEC-001'; cantidad = 1 }).Texto | ConvertFrom-Json).id
Write-Linea "1. Falla el INSERT en pedido_revision después del UPDATE de pedido #$id"
Write-Linea "   Antes:     $(Get-Revision $id)"
$r = Invoke-SinInsert 'pedido_revision' { Send-Post "pedidos/$id/revisiones" @{ observacion = 'Conforme' } }
Write-Linea "   Respuesta: $($r.Estado) $($r.Texto)"
Write-Linea "   Después:   $(Get-Revision $id)"
$r = Send-Post "pedidos/$id/revisiones" @{ observacion = 'Conforme' }
Write-Linea "   Con el permiso repuesto: $($r.Estado), $(Get-Revision $id)"

Write-Linea ''
Write-Linea '2. Falla el INSERT en pedido con la reserva de 1 unidad ya confirmada en SQL Server'
Write-Linea "   Antes:     $(Get-Conteos)"
$r = Invoke-SinInsert 'pedido' { Send-Post 'pedidos' @{ cliente = 'Demo Reserva'; productoCodigo = 'TEC-001'; cantidad = 1 } }
Write-Linea "   Respuesta: $($r.Estado) $($r.Texto)"
Write-Linea "   Después:   $(Get-Conteos)"

[IO.File]::WriteAllText((Join-Path $Raiz 'evidencias\fase-5\fallos-mysql.txt'), ($lineas -join "`n") + "`n", (New-Object Text.UTF8Encoding $false))
