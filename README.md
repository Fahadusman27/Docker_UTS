# =============================================================================
# Mini-Cloud Environment — UTS Cloud Computing
# Simulasi Arsitektur IDEAL & Elastic Computing menggunakan Docker
# =============================================================================

# README — Panduan Lengkap Simulasi

---

## 🏗️ Arsitektur Sistem

```
                    ┌──────────────────────────────┐
                    │     CLIENT (Browser/curl)     │
                    └──────────────┬───────────────┘
                                   │ HTTP :80
                    ┌──────────────▼───────────────┐
                    │   NGINX — Load Balancer       │  ← Simulasi CDN/Gateway
                    │   Round-Robin Distribution    │    Port 80
                    │   Edge Cache (proxy_cache)    │
                    └──┬───────────────────────┬───┘
                       │                       │
          ┌────────────▼──┐         ┌──────────▼────────┐
          │  WORKER NODE  │         │   WORKER NODE     │  ← Simulasi VM/IaaS
          │  (Flask App)  │   ...   │   (Flask App)     │    (scalable 1-N)
          │  Port: 5000   │         │   Port: 5000      │
          └────────────┬──┘         └──────────┬────────┘
                       │                       │
                    ┌──▼───────────────────────▼──┐
                    │      REDIS — Cache Layer     │  ← Simulasi ElastiCache
                    │      In-Memory Storage       │    Port 6379
                    └──────────────────────────────┘
```

**Network:** `mini-cloud-network` (172.20.0.0/16) — Isolated Virtual Network

---

## 📐 Pembuktian Prinsip IDEAL

| Prinsip | Implementasi dalam Simulasi |
|---|---|
| **I**solated | Semua container berjalan dalam `mini-cloud-network` yang terisolasi. Port hanya dibuka yang perlu. |
| **D**emocratic | Setiap worker dibatasi `128MB RAM` dan `0.5 CPU` — resource setara, tidak ada node "istimewa". |
| **E**lastic | `docker compose up -d --scale worker=N` tambah/kurang instance tanpa restart Nginx. |
| **A**daptive | Nginx health check deteksi node down, otomatis bypass. Redis TTL adaptasi expiry data. |
| **L**ess-coupled | Worker tidak tahu tentang Nginx, Nginx tidak perlu restart saat worker berubah. |

---

## 📦 Struktur Proyek

```
teori/
├── docker-compose.yml      ← Orkestrasi semua service
├── nginx/
│   └── nginx.conf          ← Load balancer + proxy cache config
├── worker/
│   ├── app.py              ← Flask application (worker node)
│   ├── Dockerfile          ← Build image worker
│   └── requirements.txt    ← Python dependencies
├── demo/
│   ├── scale_up.ps1        ← Demo horizontal scaling (Elastic)
│   ├── fault_tolerance.ps1 ← Demo fault tolerance (Adaptive)
│   └── cache_test.ps1      ← Demo caching performance (CDN)
└── README.md               ← Ini
```

---

## 🚀 Cara Menjalankan

### Prasyarat
- Docker Desktop for Windows (berjalan)
- PowerShell 5.1+

### Langkah 1: Jalankan Infrastruktur

```powershell
# Masuk ke direktori proyek
cd "d:\semester 6\cc\teori"

# Build dan jalankan semua service
docker compose up -d --build

# Verifikasi semua container berjalan
docker compose ps
```

### Langkah 2: Buka Dashboard

| URL | Deskripsi |
|---|---|
| http://localhost | Dashboard worker node (auto-refresh 10s) |
| http://localhost/info | JSON identity node — refresh untuk lihat LB |
| http://localhost/cached | Endpoint dengan Nginx cache (lihat X-Cache-Status) |
| http://localhost/cache-demo | Demo Redis cache hit vs miss |
| http://localhost/heavy | Simulasi heavy computation |
| http://localhost/nginx-status | Status Nginx connections |
| http://localhost:8081 | Redis Commander (visualisasi cache) |

### Langkah 3: Jalankan Demo Script (untuk Video)

```powershell
# Demo 1: Horizontal Scaling
.\demo\scale_up.ps1

# Demo 2: Fault Tolerance
.\demo\fault_tolerance.ps1

# Demo 3: Caching Performance
.\demo\cache_test.ps1
```

---

## 🎬 Panduan Rekaman Video

### Urutan yang Disarankan untuk Video

**BAGIAN 1 — Penjelasan Arsitektur (2-3 menit)**
1. Buka diagram arsitektur di README ini
2. Jelaskan setiap komponen dan perannya dalam teori Cloud
3. Jelaskan prinsip IDEAL satu per satu

**BAGIAN 2 — Resource Provisioning IaaS (2 menit)**
```powershell
# Tunjukkan proses "pengadaan" resource
docker compose up -d --build
docker compose ps
docker stats --no-stream   # lihat resource usage setiap node
```
- Jelaskan: "Ini seperti menyewa VM di AWS EC2 — dalam detik, infrastruktur siap"

**BAGIAN 3 — Load Balancing (2 menit)**
1. Buka browser ke http://localhost
2. Refresh beberapa kali → perhatikan hostname berubah
3. Atau jalankan di terminal:
```powershell
for ($i=1; $i -le 10; $i++) {
    $r = Invoke-RestMethod http://localhost/info
    Write-Host "Request $i → Node: $($r.node_id)"
}
```
- Jelaskan: "Nginx mendistribusikan request secara round-robin — prinsip Democratic"

**BAGIAN 4 — Fault Tolerance (3 menit)**
```powershell
.\demo\fault_tolerance.ps1
```
- Saat worker dimatikan, jelaskan: "Nginx mendeteksi kegagalan via health check"
- Tunjukkan request masih berhasil → "Prinsip Adaptive: sistem beradaptasi terhadap failure"

**BAGIAN 5 — Horizontal Scaling (3 menit)**
```powershell
.\demo\scale_up.ps1
```
- Jelaskan perbedaan horizontal vs vertical scaling:
  - `Horizontal`: Tambah jumlah instance → Scale OUT
  - `Vertical`: Upgrade spec satu VM → Scale UP (butuh restart, ada downtime)
- Tunjukkan node baru muncul di `docker compose ps`

**BAGIAN 6 — Caching & CDN (3 menit)**
```powershell
.\demo\cache_test.ps1
```
- Tunjukkan perbedaan waktu MISS vs HIT
- Jelaskan dua level cache: Redis (app-level) vs Nginx (edge-level/CDN)
- Buka http://localhost:8081 (Redis Commander) untuk visualisasi

---

## 💡 Poin Kunci untuk Narasi Video

### Tentang Docker sebagai Platform IaaS
> "Docker container adalah unit komputasi yang bisa di-provision dalam hitungan detik.
> Ini setara dengan launching EC2 instance di AWS atau VM di Google Cloud.
> Perbedaannya: Docker lebih ringan (tidak perlu full OS), tapi konsep IaaS-nya sama."

### Tentang Nginx sebagai Load Balancer
> "Nginx di sini berperan seperti AWS Elastic Load Balancer atau Azure Application Gateway.
> Ia menerima semua request dari pengguna dan mendistribusikannya ke worker yang aktif.
> Round-robin memastikan tidak ada satu node yang overloaded — prinsip Democratic."

### Tentang Redis sebagai Cache Layer
> "Redis adalah in-memory cache yang setara dengan AWS ElastiCache.
> Caching mengurangi beban komputasi server dan mempercepat response pengguna.
> Ini adalah prinsip Content Delivery: data yang sering diakses disimpan lebih dekat ke pengguna."

### Tentang Fault Tolerance
> "Dalam Cloud Computing, prinsip 'Design for Failure' menyatakan bahwa kita harus
> merancang sistem dengan asumsi komponen AKAN gagal. Load balancer dengan health check
> adalah implementasi nyata dari prinsip ini — failure otomatis sepenuhnya ter-handle."

### Tentang Elastic Computing
> "Elastic Computing berarti infrastruktur bisa menyesuaikan kapasitasnya secara dinamis.
> Scale up saat trafik tinggi, scale down saat sepi — tanpa downtime, tanpa rekonfigurasi manual.
> Di AWS, ini disebut Auto Scaling Group. Kita simulasikan dengan docker compose --scale."

---

## 🔧 Perintah Berguna

```powershell
# Melihat semua container
docker compose ps

# Melihat log realtime
docker compose logs -f

# Melihat log nginx (lihat upstream node yang merespons)
docker compose logs nginx

# Melihat resource usage realtime
docker stats

# Scale workers
docker compose up -d --scale worker=3   # 3 workers
docker compose up -d --scale worker=1   # kembali ke 1

# Masuk ke container worker
docker compose exec worker sh

# Cek Redis cache
docker exec cloud-redis redis-cli KEYS "*"
docker exec cloud-redis redis-cli INFO stats

# Berhentikan semua
docker compose down

# Berhentikan dan hapus semua data
docker compose down -v
```

---

## 📊 Mapping Teori ke Implementasi

| Konsep Cloud | Implementasi Docker | Contoh Nyata (AWS/GCP) |
|---|---|---|
| IaaS Provisioning | `docker compose up` | AWS EC2, GCP Compute Engine |
| Virtual Machine | Docker Container | EC2 Instance |
| Auto Scaling | `docker compose --scale` | AWS Auto Scaling Group |
| Load Balancer | Nginx round-robin | AWS ALB, GCP Load Balancer |
| API Gateway | Nginx reverse proxy | AWS API Gateway |
| VPC / Private Network | Docker bridge network | AWS VPC |
| CDN Edge Cache | Nginx proxy_cache | AWS CloudFront |
| In-Memory Cache | Redis | AWS ElastiCache, Azure Cache |
| Health Check | Docker healthcheck | AWS Target Group Health Check |
| Fault Tolerance | Nginx fail timeout + multi-node | AWS Multi-AZ |
| Resource Limits | mem_limit / cpus | EC2 Instance Type limits |
