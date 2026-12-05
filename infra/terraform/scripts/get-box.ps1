# Descarga la imagen base, verifica su SHA-256 y la extrae en CACHE_DIR.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$cache = $env:CACHE_DIR
$box = Join-Path $cache 'base.box'
$imageDir = Join-Path $cache 'image'
$stamp = Join-Path $imageDir '.sha256'

New-Item -ItemType Directory -Force -Path $cache | Out-Null

if ((Test-Path $stamp) -and ((Get-Content $stamp -Raw).Trim() -eq $env:BOX_SHA256)) {
    Write-Host 'La imagen base ya está descargada y extraída.'
    exit 0
}

function Test-BoxHash {
    (Test-Path $box) -and ((Get-FileHash -Path $box -Algorithm SHA256).Hash -eq $env:BOX_SHA256)
}

if (-not (Test-BoxHash)) {
    Write-Host "Descargando $env:BOX_URL (unos 680 MB)..."
    & curl.exe --fail --location --retry 3 --output $box $env:BOX_URL
    if ($LASTEXITCODE -ne 0) { throw "Falló la descarga de la imagen (curl salió con $LASTEXITCODE)." }
    if (-not (Test-BoxHash)) { throw 'El SHA-256 de la imagen descargada no coincide con box_sha256.' }
}

if (Test-Path $imageDir) { Remove-Item -Recurse -Force $imageDir }
New-Item -ItemType Directory -Force -Path $imageDir | Out-Null
& tar.exe -xf $box -C $imageDir
if ($LASTEXITCODE -ne 0) { throw "No se pudo extraer la imagen (tar salió con $LASTEXITCODE)." }

Set-Content -Path $stamp -Value $env:BOX_SHA256
Remove-Item -Force $box
Write-Host 'Imagen base lista.'
