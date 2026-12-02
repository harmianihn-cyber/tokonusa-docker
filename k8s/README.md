# Rancangan Kubernetes (konseptual)

Manifes di folder ini adalah template referensi, bukan perintah siap produksi. Ganti nama image registry, domain, storage class, resource requests, probes, dan Secret sesuai lingkungan. PostgreSQL/Redis diasumsikan memakai layanan terkelola di luar cluster untuk mengurangi beban operasional tim kecil.

Urutan contoh: buat namespace dan secret dari secret manager, terapkan ConfigMap, Deployment/Service, Ingress, kemudian HPA. Pastikan Metrics Server dan Ingress Controller telah tersedia.

Rolling update: `maxUnavailable: 0`, `maxSurge: 1`, readiness probe, kemudian `kubectl rollout status`.
Rollback: `kubectl rollout undo deployment/tokonusa-web -n tokonusa`.
