# Integrante 2: infraestructura y monitoreo

Esta parte del proyecto crea una VM Ubuntu en VirtualBox con **Terraform** y despliega en ella la app junto con un stack de monitoreo: **Prometheus**, **Grafana**, **node-exporter** y **cAdvisor**.

## Índice

1. [Qué se construye](#qué-se-construye)
2. [Requisitos](#requisitos)
3. [Configurar `terraform.tfvars`](#configurar-terraformtfvars)
4. [Crear la VM y desplegar el monitoreo](#crear-la-vm-y-desplegar-el-monitoreo)
5. [Acceder a los servicios y credenciales](#acceder-a-los-servicios-y-credenciales)
6. [Qué muestra el dashboard](#qué-muestra-el-dashboard)
7. [Generar tráfico para ver datos](#generar-tráfico-para-ver-datos)
8. [Actualizar el despliegue](#actualizar-el-despliegue)
9. [Problemas comunes](#problemas-comunes)
10. [Borrar todo](#borrar-todo)
11. [Archivos de esta parte](#archivos-de-esta-parte)

## Qué se construye

```text
PC con Windows (host)
│
│  127.0.0.1:2222 ──► SSH
│  127.0.0.1:8080 ──► app
│  127.0.0.1:9090 ──► Prometheus
│  127.0.0.1:3000 ──► Grafana
▼
VM Ubuntu 22.04 en VirtualBox (creada por Terraform)
└── Docker Compose (carpeta ~/monitoring)
    ├── api            app .NET, imagen de GHCR, expone GET /metrics
    ├── prometheus     lee métricas cada 15 s y las guarda 7 días
    ├── grafana        dashboard "Grupo3 PIN - Monitoreo" ya cargado
    ├── node-exporter  métricas de la VM (CPU, memoria, disco)
    └── cadvisor       métricas de cada contenedor
```

Flujo completo:

1. El CI publica la imagen de la app en GHCR cuando se hace push a `main`.
2. `terraform apply` crea la VM, instala Docker, copia la carpeta `monitoring/` y corre `docker compose up`.
3. Prometheus consulta `/metrics` de la app y de los exporters. Grafana muestra esos datos en el dashboard.

## Requisitos

En la PC con Windows:

- **VirtualBox 7** en la ruta por defecto (`C:\Program Files\Oracle\VirtualBox`).
- **Terraform 1.5 o superior** en el `PATH` (`terraform version` para verificarlo).
- Conexión a internet. El primer `apply` descarga la imagen de Ubuntu (unos 680 MB) y las imágenes de Docker.
- Los puertos **2222, 8080, 9090 y 3000** libres. Si tenés otra cosa corriendo en el 8080 (por ejemplo, la app con `docker run`), frenala primero.
- Unos 4 GB de RAM libres para la VM.

En GitHub:

- Una imagen de la app publicada en GHCR **que ya tenga el endpoint `/metrics`**. Ver la sección siguiente.

## Configurar `terraform.tfvars`

Terraform necesita saber qué imagen de la app desplegar. Desde la raíz del repo:

```powershell
cd infra\terraform
copy terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars
```

`terraform.tfvars` está en `.gitignore`: **no se sube al repo**, porque puede tener un token.

### `app_image` (obligatoria)

```hcl
app_image = "ghcr.io/facundocoroneldev/grupo3-pin-api:<SHA-completo-de-main>"
```

- El CI solo publica imágenes con un **push a `main`**. El tag es el **SHA completo (40 caracteres) de ese commit de `main`**. Los commits de otras ramas no tienen imagen.
- Para obtener el SHA del último commit de `main`:

  ```powershell
  git fetch origin
  git log origin/main -1 --format=%H
  ```

- Verificá en GitHub, pestaña **Actions**, que el workflow **CI** de ese commit esté en verde y que haya corrido el job **Publish to GHCR**. En el resumen de ese job aparece la imagen con su digest (`ghcr.io/...@sha256:...`). Ese valor también se puede usar como `app_image`.
- La imagen tiene que estar en **minúsculas**. Terraform lo valida y frena el `plan` si no.

### `ghcr_username` y `ghcr_token` (opcionales)

Solo hacen falta si el paquete de GHCR es **privado**. Para saberlo, entrá al repo en GitHub y mirá **Packages** (columna derecha) > `grupo3-pin-api`: al lado del nombre dice *Public* o *Private*.

- **Público**: dejá esas líneas comentadas.
- **Privado**: hay dos opciones.
  - La más simple: el dueño del repo lo hace público en **Package settings > Change visibility**.
  - O usar credenciales. Creá un token en GitHub > **Settings > Developer settings > Personal access tokens > Tokens (classic)** con el permiso `read:packages` y completá:

    ```hcl
    ghcr_username = "tu-usuario-de-github"
    ghcr_token    = "ghp_..."
    ```

    Terraform sube el token a la VM como archivo temporal, hace `docker login ghcr.io` y lo borra. El token no aparece en pantalla porque la variable está marcada como `sensitive`.

## Crear la VM y desplegar el monitoreo

```powershell
cd infra\terraform
terraform init
terraform apply
```

Terraform muestra el plan y pide confirmación: escribí `yes`. El primer `apply` tarda entre 5 y 15 minutos.

Qué hace cada paso, en orden:

| # | Recurso | Qué hace |
|---|---------|----------|
| 1 | `terraform_data.base_image` | Descarga la imagen oficial de Ubuntu 22.04, verifica su SHA-256 y la guarda en `.cache/`. |
| 2 | `terraform_data.vm` | Con `VBoxManage` importa la VM, configura CPU, RAM y el reenvío de puertos, y la arranca sin ventana. |
| 3 | `terraform_data.ssh_key` | Entra por SSH con la clave de Vagrant y la reemplaza por una clave ED25519 propia. |
| 4 | `terraform_data.docker` | Instala Docker Engine y Docker Compose. |
| 5 | `terraform_data.ghcr_login` | Solo si hay token: hace `docker login ghcr.io` en la VM. |
| 6 | `terraform_data.monitoring` | Copia `monitoring/` a `~/monitoring`, escribe el `.env` (imagen y contraseña de Grafana) y corre `docker compose pull` y `docker compose up -d`. |

Al final, la salida de `docker compose ps` lista los cinco contenedores en estado `running`.

## Acceder a los servicios y credenciales

| Servicio   | URL                             | Credenciales |
|------------|---------------------------------|--------------|
| Grafana    | <http://127.0.0.1:3000>         | usuario `admin`, contraseña generada por Terraform |
| Prometheus | <http://127.0.0.1:9090>         | sin login |
| App        | <http://127.0.0.1:8080/health>  | sin login |
| Métricas   | <http://127.0.0.1:8080/metrics> | sin login |

Los puertos escuchan solo en `127.0.0.1`: se accede desde esta PC, no desde otras de la red.

### Contraseña de Grafana

Terraform la genera al azar y queda solo en su estado (que no se sube al repo). Para verla:

```powershell
cd infra\terraform
terraform output -raw grafana_admin_password
```

### Entrar a la VM por SSH

```powershell
cd infra\terraform
terraform output -raw ssh_command
```

Copiá y ejecutá el comando que devuelve. Si Windows responde `UNPROTECTED PRIVATE KEY FILE`, corré una vez:

```powershell
icacls .cache\id_ed25519 /inheritance:r /grant:r "$($env:USERNAME):(R)"
```

Dentro de la VM:

```bash
cd ~/monitoring
sudo docker compose ps          # estado de los contenedores
sudo docker compose logs api    # logs de la app (o prometheus, grafana...)
```

## Qué muestra el dashboard

En Grafana: **Dashboards > Grupo3 PIN > Grupo3 PIN - Monitoreo**. Se carga solo al arrancar (no hay que importarlo), se refresca cada 10 segundos y muestra los últimos 30 minutos.

<!-- Reemplazar por la captura real: guardarla en docs/img/dashboard.png -->
![Dashboard de Grafana](docs/img/dashboard.png)

### Fila 1: Aplicación (pin-api)

Datos que la app expone en `/metrics`, con la librería `prometheus-net`.

| Panel | Qué muestra |
|-------|-------------|
| App arriba | `1` si Prometheus pudo leer `/metrics` en el último intento, `0` si no. |
| Requests por segundo | Total de pedidos HTTP por segundo que recibe la app. |
| Errores 5xx (5 min) | Cantidad de respuestas con error del servidor en los últimos 5 minutos. Lo esperable es 0. |
| Cotizaciones (1 h) | Cantidad de llamadas a `POST /quotes` en la última hora. |
| Requests por segundo por endpoint y código | Una línea por combinación de endpoint y código HTTP, por ejemplo `/quotes 200` o `/quotes 400`. |
| Latencia p95 por endpoint | El 95 % de los pedidos tardó menos que este valor. |
| Cotizaciones por resultado (por minuto) | Métrica propia `pin_quotes_total`: `ok` es una cotización calculada y `invalid` son datos rechazados (peso o distancia fuera de rango). |

### Fila 2: VM (node-exporter)

| Panel | Qué muestra |
|-------|-------------|
| CPU de la VM | Porcentaje de CPU en uso. |
| Memoria usada | Porcentaje de RAM en uso. |
| Disco usado (/) | Porcentaje ocupado del disco principal. |

### Fila 3: Contenedores (cAdvisor)

| Panel | Qué muestra |
|-------|-------------|
| CPU por contenedor | Núcleos de CPU que usa cada contenedor (1 = un núcleo completo). |
| Memoria por contenedor | Memoria que usa cada contenedor. |

## Generar tráfico para ver datos

Sin pedidos, los paneles de la app quedan en cero. Este script de PowerShell manda pedidos durante 5 minutos (cortalo antes con Ctrl+C). Uno de cada cuatro tiene datos inválidos, para que se vean las dos líneas `ok` e `invalid`:

```powershell
$base = "http://127.0.0.1:8080"
$fin  = (Get-Date).AddMinutes(5)
$i = 0
while ((Get-Date) -lt $fin) {
    $i++
    if ((Get-Random -Maximum 4) -eq 0) {
        $body = @{ weightKg = -5; distanceKm = 99999 } | ConvertTo-Json
    } else {
        $body = @{ weightKg = (Get-Random -Minimum 1 -Maximum 500); distanceKm = (Get-Random -Minimum 1 -Maximum 3000) } | ConvertTo-Json
    }
    try {
        Invoke-WebRequest "$base/health" -UseBasicParsing | Out-Null
        $r = Invoke-WebRequest "$base/quotes" -Method Post -Body $body -ContentType "application/json" -UseBasicParsing
        $estado = $r.StatusCode
    } catch {
        # Los inválidos devuelven 400 y PowerShell lo trata como error: se muestra y sigue.
        $estado = $_.Exception.Response.StatusCode.value__
    }
    Write-Host "$i -> POST /quotes $estado"
    Start-Sleep -Milliseconds (Get-Random -Minimum 100 -Maximum 600)
}
```

Los paneles empiezan a moverse unos 30 segundos después. Para comprobarlo en Prometheus, buscá `rate(pin_quotes_total[1m])` en <http://127.0.0.1:9090>.

## Actualizar el despliegue

`terraform apply` vuelve a desplegar el stack si cambia:

- cualquier archivo de `monitoring/` (por ejemplo `prometheus.yml` o el dashboard), o
- el valor de `app_image`.

Por ejemplo, para desplegar una versión nueva de la app: poné el SHA nuevo de `main` en `terraform.tfvars` y corré `terraform apply`. Los datos de Prometheus y Grafana se conservan, porque están en volúmenes de Docker.

## Problemas comunes

| Síntoma | Causa probable | Solución |
|---------|----------------|----------|
| En Prometheus (**Status > Targets**) `pin-api` aparece **DOWN** con error 404, y "App arriba" muestra 0. | La imagen desplegada es anterior a `/metrics`. | Usá en `app_image` el SHA de un commit de `main` que ya incluya `/metrics` y corré `terraform apply`. |
| `docker compose pull` falla con `denied` o `unauthorized`. | El paquete de GHCR es privado y no hay login. | Hacé público el paquete o completá `ghcr_username` y `ghcr_token`. |
| `docker compose pull` falla con `manifest unknown` o `not found`. | El SHA no tiene imagen (es de otra rama, o el CI falló o no terminó). | Usá un SHA de `main` cuyo job "Publish to GHCR" esté en verde. |
| `terraform plan` dice que `app_image` no es válida. | Tiene mayúsculas o le falta el tag. | Formato: `ghcr.io/facundocoroneldev/grupo3-pin-api:<sha>`. |
| `terraform init` o `plan` piden el provider `random`. | Falta correr `init` después de actualizar el código. | `terraform init`. |
| `Ya existe una VM llamada 'grupo3-pin-monitoring'`. | Quedó una VM de un intento fallido. | En VirtualBox: botón derecho > Eliminar > Borrar todos los archivos. Después, `terraform apply`. |
| La descarga de la imagen de Ubuntu da 404. | Canonical borró esa compilación. | Elegí una carpeta más nueva en <https://cloud-images.ubuntu.com/jammy/> y actualizá `box_url` y `box_sha256`. |
| No abre `http://127.0.0.1:8080`. | Hay otro programa en el puerto, o la app no arrancó. | Frená lo que use el puerto y revisá `sudo docker compose logs api` dentro de la VM. |
| Grafana no acepta la contraseña. | Se usa otra contraseña. | `terraform output -raw grafana_admin_password`. |

## Borrar todo

```powershell
cd infra\terraform
terraform destroy
```

Apaga y borra la VM con sus discos, incluidos los datos de Prometheus y Grafana. La imagen de Ubuntu queda en `.cache/` para no descargarla de nuevo. Para liberar ese espacio, borrá también la carpeta `infra\terraform\.cache`.

## Archivos de esta parte

| Archivo | Para qué sirve |
|---------|----------------|
| `infra/terraform/main.tf` | Imagen base, VM, clave SSH e instalación de Docker. |
| `infra/terraform/monitoring.tf` | Login a GHCR (opcional), copia de `monitoring/` y `docker compose up`. |
| `infra/terraform/variables.tf` | Variables: VM, puertos, imagen de la app y credenciales de GHCR. |
| `infra/terraform/outputs.tf` | Comando SSH, URLs y contraseña de Grafana. |
| `infra/terraform/versions.tf` | Versión de Terraform y providers (`http`, `local`, `random`, `tls`). |
| `infra/terraform/terraform.tfvars.example` | Plantilla de `terraform.tfvars`. |
| `infra/terraform/scripts/` | Scripts de PowerShell (VBoxManage) y de instalación de Docker. |
| `monitoring/compose.yaml` | Los cinco servicios del stack. |
| `monitoring/prometheus/prometheus.yml` | Qué consulta Prometheus y cada cuánto. |
| `monitoring/grafana/provisioning/` | Conecta Grafana con Prometheus y carga el dashboard al arrancar. |
| `monitoring/grafana/dashboards/grupo3-pin.json` | El dashboard. |
| `src/Pin.Api/Program.cs`, `src/Pin.Api/AppMetrics.cs` | Endpoint `/metrics` y contador `pin_quotes_total` en la app. |
