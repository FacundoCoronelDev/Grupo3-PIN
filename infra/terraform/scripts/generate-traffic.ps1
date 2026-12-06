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
        $estado = $_.Exception.Response.StatusCode.value__
    }
    Write-Host "$i -> POST /quotes $estado"
    Start-Sleep -Milliseconds (Get-Random -Minimum 100 -Maximum 600)
}