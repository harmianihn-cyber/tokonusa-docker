$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path './results' | Out-Null
$rows = @()
function Build-And-Measure($label, $dockerfile, $tag) {
  Write-Host "`n=== Build $label ===" -ForegroundColor Cyan
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  docker build --no-cache -f $dockerfile -t $tag ./web
  if ($LASTEXITCODE -ne 0) { throw "Build failed: $label" }
  $sw.Stop()
  $size = docker image inspect $tag --format '{{.Size}}'
  $mb = [math]::Round(([double]$size / 1MB), 2)
  return [pscustomobject]@{Name=$label;Tag=$tag;BuildNoCacheSeconds=[math]::Round($sw.Elapsed.TotalSeconds,2);ImageSizeMB=$mb;BuildDate=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')}
}
$rows += Build-And-Measure 'baseline-single-stage' './web/Dockerfile.baseline' 'tokonusa-web:baseline'
$rows += Build-And-Measure 'optimized-multistage-alpine' './web/Dockerfile' 'tokonusa-web:optimized'
Write-Host "`n=== Build optimized WITH CACHE ===" -ForegroundColor Cyan
$sw = [System.Diagnostics.Stopwatch]::StartNew()
docker build -f ./web/Dockerfile -t tokonusa-web:optimized-cache ./web
if ($LASTEXITCODE -ne 0) { throw 'Cached build failed' }
$sw.Stop()
$rows += [pscustomobject]@{Name='optimized-with-cache';Tag='tokonusa-web:optimized-cache';BuildNoCacheSeconds=[math]::Round($sw.Elapsed.TotalSeconds,2);ImageSizeMB=[math]::Round(([double](docker image inspect tokonusa-web:optimized-cache --format '{{.Size}}')/1MB),2);BuildDate=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')}
Write-Host "`n=== Start stack & measure until web healthy ===" -ForegroundColor Cyan
docker compose pull postgres redis
if ($LASTEXITCODE -ne 0) { throw 'docker compose pull failed' }
docker compose build
if ($LASTEXITCODE -ne 0) { throw 'docker compose build failed' }
$start = Get-Date
docker compose up -d
if ($LASTEXITCODE -ne 0) { throw 'docker compose up failed' }
$limit = (Get-Date).AddMinutes(3)
$healthy = $false
while ((Get-Date) -lt $limit) {
  $state = docker inspect tokonusa-web --format '{{.State.Health.Status}}' 2>$null
  if ($state -eq 'healthy') { $healthy=$true; break }
  Start-Sleep -Seconds 2
}
$startup = [math]::Round(((Get-Date)-$start).TotalSeconds,2)
$rows += [pscustomobject]@{Name='startup-to-healthy';Tag='compose stack';BuildNoCacheSeconds=$startup;ImageSizeMB='';BuildDate=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')}
$rows | Export-Csv './results/measurement.csv' -NoTypeInformation -Encoding UTF8
if (-not $healthy) { Write-Warning 'Web belum healthy dalam 3 menit. Periksa docker compose logs.' }
else { Write-Host "Web healthy after $startup seconds" -ForegroundColor Green }
docker compose ps
Write-Host 'Hasil build tersimpan di results/measurement.csv. Catat juga screenshot hasil dan versi Docker.'
