# Grupo3-PIN

## Ejecutar la API con Docker

Desde la raíz del repositorio, construí la imagen y publicá el puerto 8080 en la interfaz local.

```powershell
docker build -t grupo3-pin-api .
docker run --detach --rm --name grupo3-pin-api --publish 127.0.0.1:8080:8080 grupo3-pin-api
```

Comprobá que `GET /health` devuelva `200` y que `POST /cotizaciones` devuelva un total de 2500 ARS para un envío de 2,5 kg y 10 km.

```powershell
$baseUrl = 'http://127.0.0.1:8080'
(Invoke-WebRequest -Uri "$baseUrl/health").StatusCode
$body = @{ weightKg = 2.5; distanceKm = 10 } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$baseUrl/cotizaciones" -ContentType 'application/json' -Body $body
```

Detené el contenedor con `docker stop grupo3-pin-api`.

Con Docker Compose podés usar `docker compose up --build -d`, ejecutar las mismas comprobaciones HTTP y detener el servicio con `docker compose down`.
