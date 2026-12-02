$ErrorActionPreference = 'Stop'
$base = 'http://localhost:3000'
Write-Host 'Health:'
Invoke-RestMethod "$base/health" | ConvertTo-Json
Write-Host 'Products:'
Invoke-RestMethod "$base/api/products" | ConvertTo-Json -Depth 5
Write-Host 'Buat pesanan uji:'
$body = @{customerName='Penguji Docker';productId=1;quantity=1} | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri "$base/api/orders" -ContentType 'application/json' -Body $body | ConvertTo-Json
Write-Host 'Latest orders:'
Invoke-RestMethod "$base/api/orders" | ConvertTo-Json -Depth 5
Start-Sleep -Seconds 2
Write-Host 'Worker log:'
docker compose logs --tail 10 notification
