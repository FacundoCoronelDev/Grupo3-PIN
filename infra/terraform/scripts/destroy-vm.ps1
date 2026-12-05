# Apaga y borra la VM (incluidos sus discos). No falla si la VM ya no existe.
# 'Continue': en Windows PowerShell 5.1, 'Stop' corta el script cuando VBoxManage
# escribe en stderr. Los errores se detectan con $LASTEXITCODE.
$ErrorActionPreference = 'Continue'

$vbox = $env:VBOXMANAGE
$name = $env:VM_NAME

& $vbox showvminfo $name *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "La VM '$name' no existe; nada que borrar."
    exit 0
}

& $vbox controlvm $name poweroff *> $null
Start-Sleep -Seconds 3
& $vbox unregistervm $name --delete
if ($LASTEXITCODE -ne 0) { throw "No se pudo borrar la VM '$name' (código $LASTEXITCODE)." }
Write-Host "VM '$name' borrada."
