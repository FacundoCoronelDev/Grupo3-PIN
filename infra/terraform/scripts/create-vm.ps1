# Importa la imagen en VirtualBox, configura CPU/RAM/red con reenvío de puertos y arranca la VM.
# 'Continue': en Windows PowerShell 5.1, 'Stop' corta el script cuando VBoxManage
# escribe en stderr. Los errores se detectan con $LASTEXITCODE.
$ErrorActionPreference = 'Continue'

$vbox = $env:VBOXMANAGE
$name = $env:VM_NAME
$imageDir = Join-Path $env:CACHE_DIR 'image'
$ovf = Join-Path $imageDir 'box.ovf'
$consoleLog = Join-Path $env:CACHE_DIR "$name-console.log"

function Invoke-VBox {
    & $vbox @args
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage $($args -join ' ') falló (código $LASTEXITCODE)." }
}

if (-not (Test-Path $vbox)) { throw "No encuentro VBoxManage en '$vbox'. Ajustá la variable vboxmanage_path." }
if (-not (Test-Path $ovf)) { throw "No encuentro $ovf. Corré terraform apply de nuevo para descargar la imagen." }

& $vbox showvminfo $name *> $null
if ($LASTEXITCODE -eq 0) {
    throw "Ya existe una VM llamada '$name' (quizás de un intento fallido). Borrala en VirtualBox con 'Eliminar > Borrar todos los archivos' o cambiá vm_name."
}

Write-Host "Importando la VM '$name'..."
Invoke-VBox import $ovf --vsys 0 --vmname $name --cpus $env:CPUS --memory $env:MEMORY_MB

# Red NAT con placa virtio y reenvío de puertos host -> VM.
Invoke-VBox modifyvm $name --nic1 nat --nictype1 virtio --cableconnected1 on
foreach ($rule in $env:NAT_RULES.Split(';')) {
    Invoke-VBox modifyvm $name --natpf1 $rule
}

# Las imágenes cloud de Ubuntu esperan un puerto serie; sin él el arranque tarda varios minutos.
Invoke-VBox modifyvm $name --uart1 0x3F8 4 --uartmode1 file $consoleLog

Write-Host "Arrancando la VM '$name' sin ventana..."
Invoke-VBox startvm $name --type headless
