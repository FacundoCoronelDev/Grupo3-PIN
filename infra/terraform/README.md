# Infraestructura local: VM de monitoreo en VirtualBox

Terraform crea una VM Ubuntu 22.04 en VirtualBox con Docker instalado, copia la carpeta `monitoring/` del repo y levanta el stack (app, Prometheus, Grafana, node-exporter y cAdvisor) con Docker Compose. Reenvía estos puertos del host a la VM:

| Servicio   | Host                    | VM   |
|------------|-------------------------|------|
| SSH        | `127.0.0.1:2222`        | 22   |
| Prometheus | `http://127.0.0.1:9090` | 9090 |
| Grafana    | `http://127.0.0.1:3000` | 3000 |
| App        | `http://127.0.0.1:8080` | 8080 |

## Cómo funciona

No hay un provider oficial de VirtualBox para Terraform, así que se usa `terraform_data` con scripts de PowerShell que llaman a `VBoxManage`:

1. `get-box.ps1` descarga la imagen oficial de Ubuntu (Vagrant box), verifica su SHA-256 y la extrae en `.cache/`.
2. `create-vm.ps1` la importa, configura CPU, RAM, red NAT con reenvío de puertos y la arranca sin ventana.
3. Terraform entra por SSH con la clave pública de Vagrant (la única que acepta la imagen), la reemplaza por una clave ED25519 propia y deshabilita la insegura.
4. `install-docker.sh` instala Docker Engine y Docker Compose desde el repositorio oficial de Docker.
5. `monitoring.tf` copia `monitoring/` a `~/monitoring` en la VM, genera el `.env` (imagen de la app y contraseña de Grafana) y corre `docker compose up -d`. Si cambia cualquier archivo de `monitoring/` o la imagen, el próximo `apply` vuelve a desplegar.
6. `terraform destroy` ejecuta `destroy-vm.ps1`, que apaga y borra la VM con sus discos.

## Requisitos (Windows)

- VirtualBox 7 instalado en la ruta por defecto (si no, ajustá `vboxmanage_path`).
- Terraform 1.5 o superior en el `PATH`.
- Internet en el primer `apply` (descarga unos 680 MB).
- Los puertos 2222, 9090, 3000 y 8080 libres en el host.

## Uso

```powershell
cd infra\terraform
copy terraform.tfvars.example terraform.tfvars   # completar app_image
terraform init
terraform apply
```

`app_image` es la imagen que publica el CI en GHCR al mergear a `main` (tag = SHA del commit). Tiene que ser una versión que ya tenga `GET /metrics`.

Si el paquete de GHCR es privado, la VM necesita login: completá `ghcr_username` y `ghcr_token` (token *classic* con `read:packages`) en `terraform.tfvars`. Lo más simple es que el dueño del repo haga público el paquete (GitHub > Packages > grupo3-pin-api > Package settings > Change visibility).

Usuario de Grafana: `admin`. Contraseña:

```powershell
terraform output -raw grafana_admin_password
```

El primer `apply` tarda entre 5 y 15 minutos. Al terminar muestra el comando SSH y las URLs.

```powershell
terraform output ssh_command
```

Windows OpenSSH rechaza claves con permisos abiertos. Si dice `UNPROTECTED PRIVATE KEY FILE`, corré una vez:

```powershell
icacls .cache\id_ed25519 /inheritance:r /grant:r "$($env:USERNAME):(R)"
```

Para borrar todo: `terraform destroy`.

## Notas

- Canonical solo conserva algunas compilaciones fechadas de la imagen. Si la descarga da 404, elegí una carpeta más nueva en <https://cloud-images.ubuntu.com/jammy/> y actualizá `box_url` y `box_sha256` (desde su `SHA256SUMS`).
- `.cache/`, el estado de Terraform y `terraform.tfvars` contienen secretos (clave de la VM, contraseña de Grafana, token de GHCR) y están en `.gitignore`: no se suben al repo.
- Dentro de la VM, los contenedores tienen que publicar los puertos en todas las interfaces (por ejemplo `"8080:8080"`, no `"127.0.0.1:8080:8080"`), porque el reenvío de VirtualBox llega por la red de la VM y no por su loopback.
