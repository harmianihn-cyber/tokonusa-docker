# TokoNusa - Docker Container Case Study

Prototipe pembelajaran untuk studi kasus TokoNusa. Stack lokal terdiri dari:
- `web`: aplikasi marketplace Node.js/Express.
- `notification`: worker terpisah yang mengambil pesan dari Redis.
- `postgres`: PostgreSQL untuk katalog dan pesanan.
- `redis`: antrean sederhana menggunakan Redis List.

> Ini adalah prototipe akademik, bukan sistem pembayaran produksi. Tidak ada pemrosesan kartu, token pembayaran, atau data pelanggan nyata.

## 1. Prasyarat
- Docker Desktop dengan Docker Compose v2 aktif.
- Windows 10/11, macOS, atau Linux.
- Port `3000` tersedia.

## 2. Jalankan dari nol (Windows PowerShell)
Buka folder `tokonusa-docker` di VS Code, lalu jalankan:

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
# Buka .env dan ubah password demo sebelum membagikan kode.
docker compose config
docker compose up --build -d
docker compose ps
```

Buka browser: http://localhost:3000

Untuk melihat log:

```powershell
docker compose logs -f web notification postgres redis
```

Untuk menghentikan layanan tanpa menghapus data:

```powershell
docker compose down
```

Untuk menghapus semua container sekaligus volume database (DATA AKAN HILANG):

```powershell
docker compose down -v
```

## 3. Uji fungsional
1. Buka `http://localhost:3000`.
2. Pastikan katalog produk muncul.
3. Isi nama pembeli, pilih produk, dan jumlah.
4. Klik **Buat pesanan**.
5. Pastikan nomor pesanan muncul di halaman.
6. Periksa log worker:

```powershell
docker compose logs --tail 30 notification
```

Worker akan menampilkan event notifikasi pesanan. Pesan diproses dari antrean Redis; notifikasi pada prototipe ini berupa log, bukan email/SMS sungguhan.

Pemeriksaan endpoint:

```powershell
curl.exe http://localhost:3000/health
curl.exe http://localhost:3000/api/products
```

## 4. Struktur direktori

```text
 tokonusa-docker/
 ├── web/                  # aplikasi web inti
 │   ├── public/index.html
 │   ├── server.js
 │   ├── package.json
 │   ├── Dockerfile        # multi-stage, Alpine, non-root
 │   └── Dockerfile.baseline # single-stage pembanding kelas
 ├── notification/        # worker notifikasi
 │   ├── server.js
 │   ├── package.json
 │   └── Dockerfile
 ├── database/init/001_init.sql
 ├── k8s/                  # contoh rancangan Kubernetes
 ├── scripts/              # pengukuran dan pemindaian
 ├── results/              # tempat menyimpan hasil aktual pengujian
 ├── docker-compose.yml
 ├── .env.example
 └── README.md
```

## 5. Penjelasan konfigurasi
- `depends_on` dengan `condition: service_healthy` membuat web menunggu PostgreSQL dan Redis siap.
- PostgreSQL menggunakan named volume `postgres_data`, sehingga data tidak hilang ketika container dibuat ulang.
- Redis menggunakan named volume `redis_data` dan password dari `.env`.
- Database dan Redis tidak membuka port ke host. Hanya web yang membuka port lokal.
- Password tidak dimasukkan ke Dockerfile atau image. `.env` diabaikan oleh Git melalui `.gitignore`.
- Dockerfile menggunakan versi image yang dipatok, multi-stage build, dan user non-root.

## 6. Build pembanding sebelum/sesudah optimasi
Perintah berikut membandingkan Dockerfile baseline (single-stage, image Node penuh) dan Dockerfile optimized (multi-stage, Alpine). Jalankan dari folder proyek:

```powershell
docker build --no-cache -f web/Dockerfile.baseline -t tokonusa-web:baseline ./web
docker build --no-cache -f web/Dockerfile -t tokonusa-web:optimized ./web
docker image ls tokonusa-web
```

Catat hasil ukuran aktual dari kolom SIZE. Perbandingan dipengaruhi arsitektur CPU, cache, versi Docker, dan waktu penarikan base image. Dockerfile baseline hanya untuk eksperimen, bukan rekomendasi produksi.

## 7. Ukur dan pindai image
Jalankan PowerShell dari root proyek:

```powershell
./scripts/measure.ps1
./scripts/scan.ps1
```

`measure.ps1` membangun image baseline dan optimized, mencatat waktu build, ukuran image, dan waktu sampai layanan sehat ke `results/measurement.csv`. Simpan screenshot terminal sebagai lampiran laporan.

`scan.ps1` menjalankan Trivy jika tersedia. Instalasi Trivy: https://trivy.dev/latest/getting-started/installation/ . Simpan output scan sebagai bukti. Jangan menyalin jumlah CVE contoh dari internet; gunakan hasil pemindaian image yang benar-benar dibuat.

Alternatif Docker Scout:

```powershell
docker scout cves tokonusa-web:optimized
docker scout cves tokonusa-notification:1.0.0
```

## 8. Troubleshooting
- **Docker daemon tidak berjalan**: buka Docker Desktop, tunggu status Engine running, lalu coba ulang.
- **Port 3000 digunakan**: ubah `APP_PORT=3001` di `.env`, lalu `docker compose up -d`.
- **Container unhealthy**: jalankan `docker compose logs web postgres redis notification`.
- **Database tidak dapat login setelah password diubah**: untuk data demo, `docker compose down -v` lalu `docker compose up --build -d`. Perintah ini menghapus data lama.
- **Build gagal karena tidak ada internet**: proses build pertama membutuhkan akses untuk menarik image dan paket npm.

## 9. Batas prototipe
- Worker notifikasi hanya menulis log. Integrasi SMTP, WhatsApp, atau push notification belum dibuat.
- Redis List digunakan sebagai antrean demonstrasi, belum memakai dead-letter queue atau jaminan exactly-once.
- Tidak ada payment gateway sungguhan; pembayaran disimulasikan sebagai status pesanan biasa.
- Pada produksi gunakan database terkelola, secret manager, TLS, backup dan pemulihan teruji, WAF, observability, serta isolasi pembayaran yang lebih kuat.
