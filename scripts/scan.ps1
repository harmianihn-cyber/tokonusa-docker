$ErrorActionPreference = 'Stop'
$images = @('tokonusa-web:1.0.0', 'tokonusa-notification:1.0.0')
if (-not (Get-Command trivy -ErrorAction SilentlyContinue)) {
  Write-Host 'Trivy tidak ditemukan. Instal terlebih dahulu: https://trivy.dev/latest/getting-started/installation/' -ForegroundColor Yellow
  exit 1
}
New-Item -ItemType Directory -Force -Path './results' | Out-Null
foreach ($image in $images) {
  $safe = $image.Replace(':','_').Replace('/','_')
  Write-Host "Scanning $image ..."
  trivy image --severity HIGH,CRITICAL --format table $image | Tee-Object -FilePath "./results/trivy-$safe.txt"
}
Write-Host 'Simpan hasil tersebut sebagai bukti scan dan bahas temuan aktual pada laporan.'
