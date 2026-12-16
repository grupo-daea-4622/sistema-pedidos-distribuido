# Ejecuta la colección de Postman por el Gateway y guarda el resultado del Runner en evidencias\postman.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\ejecutar-postman.ps1
# Requisitos: sistema iniciado y Postman CLI instalado. No hace falta cuenta de Postman.
. "$PSScriptRoot\entorno.ps1"
$destino = Join-Path $Raiz 'evidencias\postman'
$perfil = Join-Path $Raiz 'logs\postman-perfil'
New-Item -ItemType Directory -Force $destino, $perfil | Out-Null

# Si el equipo tiene una sesión de Postman vencida, el CLI se niega a ejecutar hasta un archivo
# local. Con un perfil vacío trabaja sin sesión y no publica nada en la nube.
$env:USERPROFILE = $perfil
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
Push-Location $Raiz
try {
  $salida = & postman collection run 'postman\EI-4622.postman_collection.json' -e 'postman\EI-4622.postman_environment.json' `
    --reporters 'cli,html,junit' --reporter-html-export 'evidencias\postman\runner.html' --reporter-junit-export 'evidencias\postman\runner.xml'
  $codigo = $LASTEXITCODE
} finally { Pop-Location }

# El resumen conserva solicitudes y aserciones; se quitan las rutas del equipo y los avisos del CLI.
$texto = @($salida | Where-Object { $_ -notmatch 'Report created|run report|Postman cloud|postman login|new version|To update|postman update|^Refer|postman-login' }) -join "`n"
[IO.File]::WriteAllText((Join-Path $destino 'runner.txt'), $texto.TrimEnd() + "`n", (New-Object Text.UTF8Encoding $false))
# La respuesta de Eureka incluye el nombre y la IP del equipo: no se guardan en la evidencia.
$html = Join-Path $destino 'runner.html'
$contenido = [IO.File]::ReadAllText($html)
$contenido = $contenido -replace "$([regex]::Escape($env:COMPUTERNAME))(\.[\w-]+)*", 'equipo-local' -replace '(ipAddr\\*":\\*")[\d.]+', '${1}127.0.0.1'
[IO.File]::WriteAllText($html, $contenido, (New-Object Text.UTF8Encoding $false))
$salida | Where-Object { $_ -match 'requests|assertions|Fail' } | ForEach-Object { Write-Host $_ }
exit $codigo
