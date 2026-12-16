# Crea .env con claves aleatorias. No reemplaza un .env existente.
. "$PSScriptRoot\entorno.ps1"

$destino = Join-Path $Raiz '.env'
if (Test-Path $destino) { Write-Host 'Ya existe .env; no se modificó.'; return }

function New-Clave {
  $letras = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789'.ToCharArray()
  $azar = [Security.Cryptography.RandomNumberGenerator]::Create()
  $bytes = New-Object byte[] 16
  $azar.GetBytes($bytes)
  $texto = -join ($bytes | ForEach-Object { $letras[$_ % $letras.Length] })
  # SQL Server exige mayúscula, minúscula y número o símbolo.
  return "Ei7-$texto"
}

$lineas = foreach ($linea in Get-Content (Join-Path $Raiz '.env.example') -Encoding UTF8) {
  if ($linea -match '^[A-Z_]+=$') { $linea + (New-Clave) } else { $linea }
}
[IO.File]::WriteAllLines($destino, [string[]]$lineas, (New-Object Text.UTF8Encoding $false))
Write-Host 'Se creó .env con claves aleatorias.'

# Los datos de Docker sobreviven al borrar la carpeta del proyecto y conservan sus claves.
if (Get-Command docker -ErrorAction SilentlyContinue) {
  if (cmd /c 'docker volume ls -q --filter name=ei4622_ 2>nul') {
    Write-Warning 'Ya existen datos de ei4622 en Docker, creados con otras claves. Copie aquí el .env anterior, o borre esos datos de prueba con: docker compose down -v'
  }
}
