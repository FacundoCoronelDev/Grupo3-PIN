# Grupo3-PIN

## CI/CD y contenedores

Desarrollamos [`Pin.Api`](src/Pin.Api), una API ASP.NET Core que calcula cotizaciones de envío por peso y distancia. `POST /quotes` recibe `weightKg` y `distanceKm` y devuelve `total` y `currency` en ARS. Usamos `GET /health` para comprobar que la aplicación está funcionando.

### Pruebas locales

Para restaurar las dependencias, compilar y ejecutar las pruebas, usamos el SDK de .NET 10 desde la raíz del repositorio.

```powershell
dotnet restore Grupo3.Pin.slnx
dotnet build Grupo3.Pin.slnx --configuration Release --no-restore
dotnet test Grupo3.Pin.slnx --configuration Release --no-build
```

Con las 10 pruebas unitarias cubrimos el cálculo, el redondeo y las reglas de validación. Con las 4 pruebas de integración verificamos `/health`, una cotización válida y dos respuestas `400` por datos inválidos.

### Ejecutar la API con Docker

Desde la raíz del repositorio, construimos la imagen y publicamos el puerto 8080 en la interfaz local.

```powershell
docker build -t grupo3-pin-api .
docker run --detach --rm --name grupo3-pin-api --publish 127.0.0.1:8080:8080 grupo3-pin-api
```

Comprobamos que `GET /health` devuelva `200` y que `POST /quotes` devuelva un total de 2500 ARS para un envío de 2,5 kg y 10 km.

```powershell
$baseUrl = 'http://127.0.0.1:8080'
(Invoke-WebRequest -Uri "$baseUrl/health").StatusCode
$body = @{ weightKg = 2.5; distanceKm = 10 } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$baseUrl/quotes" -ContentType 'application/json' -Body $body
```

Detenemos el contenedor con `docker stop grupo3-pin-api`.

Con Docker Compose podemos usar `docker compose up --build -d`, ejecutar las mismas comprobaciones HTTP y detener el servicio con `docker compose down`.

### Validación y publicación en GitHub Actions

Con el [workflow de CI](.github/workflows/ci-cd.yml) automatizamos la restauración de dependencias, la compilación en Release, las pruebas unitarias, la construcción de la imagen y la comprobación de que `GET /health` responde `200` desde el contenedor. En el [`Dockerfile`](Dockerfile) fijamos las imágenes base por digest y configuramos la API para que se ejecute sin root en el puerto `8080`.

Los pull requests a `main` deben salir de una rama `feature/<nombre>`, `fix/<nombre>` o `hotfix/<nombre>`.

En los pushes a `main` que pasan la validación, exportamos la imagen probada a un `.tar`. Con el job `publish` cargamos esa imagen, la publicamos en GHCR con el SHA del commit como etiqueta y comprobamos que pueda descargarse por digest. Verificamos el flujo completo para el commit `8ad0e3b` en el [run #5 de `main`](https://github.com/FacundoCoronelDev/Grupo3-PIN/actions/runs/47556521549).

### Imagen para despliegue y entrega

Para descargar la imagen verificada, usamos su referencia por digest desde una cuenta con acceso al paquete.

```powershell
docker pull ghcr.io/facundocoroneldev/grupo3-pin-api@sha256:9736f8622b9385053350741f52cc3eb154b91467c07dbc25b03f31a03f89f271
```

Podemos distribuir o entregar la imagen como archivo usando `grupo3-pin-api.tar`, incluido en el ZIP de GitHub Actions. [Descargar el artefacto Docker](https://github.com/FacundoCoronelDev/Grupo3-PIN/actions/runs/47556521549/artifacts/15947594664)

Una vez que extraemos el `.tar`, lo cargamos con Docker.

```powershell
docker load -i .\grupo3-pin-api.tar
```

### Despliegue y seguridad pendientes

- Con infraestructura, prepararemos una máquina virtual local en VirtualBox con Docker y acordaremos cómo ejecutar el despliegue desde la red local. Después automatizaremos la descarga de la imagen de GHCR por digest, el arranque del contenedor y la comprobación de `GET /health` en la máquina virtual.
- Nos queda acordar con seguridad qué controles debe ejecutar el pipeline y cuáles deben bloquear el despliegue. Compartiremos el run de CI y el artefacto Docker como evidencia.
