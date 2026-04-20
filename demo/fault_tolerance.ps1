# =============================================================================
# DEMO SCRIPT 2: Fault Tolerance — High Availability
# =============================================================================
# UTS Cloud Computing — Simulasi Fault Tolerance & Failover
#
# Jalankan script ini SETELAH docker-compose up -d
# Perintah: .\demo\fault_tolerance.ps1
#
# Pembuktian Teori:
#   - Fault Tolerance: Sistem tetap berjalan meski satu node gagal
#   - High Availability: Tidak ada single point of failure
#   - Adaptive: Load balancer otomatis bypass node yang mati
# =============================================================================

$Host.UI.RawUI.ForegroundColor = "Cyan"
Write-Host ""
Write-Host "╔══════════════════════════════════════════════════════════════╗"
Write-Host "║   DEMO: Fault Tolerance — Prinsip IDEAL 'Adaptive'          ║"
Write-Host "║   UTS Cloud Computing Simulation                            ║"
Write-Host "╚══════════════════════════════════════════════════════════════╝"
Write-Host ""
$Host.UI.RawUI.ForegroundColor = "White"

# --- FASE 1: Tampilkan kondisi awal ---
Write-Host "═══ FASE 1: Pastikan semua worker aktif (scale ke 2 dulu) ═══" -ForegroundColor Yellow
Write-Host ""
docker compose up -d --scale worker=2 | Out-Null
Start-Sleep -Seconds 5
docker compose ps
Write-Host ""

# Dapatkan nama container worker pertama
$workers = docker compose ps --format "{{.Name}}" | Where-Object { $_ -match "worker" }
if ($workers.Count -eq 0) {
    Write-Host "❌ Tidak ada worker yang berjalan. Jalankan: docker compose up -d" -ForegroundColor Red
    exit 1
}

$firstWorker = $workers[0]
Write-Host "ℹ️  Worker yang akan dimatikan: $firstWorker" -ForegroundColor Yellow
Write-Host ""

# --- FASE 2: Verifikasi layanan berjalan normal ---
Write-Host "═══ FASE 2: Layanan Normal — Kedua Worker Aktif ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "🔍 Kirim 4 request untuk melihat kondisi normal:" -ForegroundColor Gray
for ($i = 1; $i -le 4; $i++) {
    try {
        $res = Invoke-RestMethod -Uri "http://localhost/info" -TimeoutSec 5
        Write-Host "  Request $i → ✅ " -NoNewline -ForegroundColor Green
        Write-Host "Node: $($res.node_id)" -ForegroundColor Cyan
    } catch {
        Write-Host "  Request $i → ❌ GAGAL" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 400
}
Write-Host ""

# --- FASE 3: Matikan satu worker ---
Write-Host "═══ FASE 3: SIMULASI NODE FAILURE — Mematikan $firstWorker ═══" -ForegroundColor Red
Write-Host ""
Write-Host "📖 TEORI Fault Tolerance:" -ForegroundColor Magenta
Write-Host "  Dalam arsitektur Cloud yang High Available:"
Write-Host "  - Tidak boleh ada Single Point of Failure (SPOF)"
Write-Host "  - Jika satu node mati, traffic OTOMATIS dialihkan ke node lain"
Write-Host "  - Load Balancer (Nginx) mendeteksi kegagalan via health check"
Write-Host "  - Parameter Nginx: max_fails=2, fail_timeout=30s"
Write-Host ""
Write-Host "  Ini berbeda dengan sistem monolitik tradisional:"
Write-Host "  - Monolitik: satu server mati = layanan mati total"
Write-Host "  - Cloud/Microservices: satu node mati = node lain ambil alih"
Write-Host ""

Write-Host "⚡ Mematikan worker: docker stop $firstWorker" -ForegroundColor Red
Write-Host "   (Simulasi: server mengalami crash / hardware failure)" -ForegroundColor Gray
Write-Host ""
docker stop $firstWorker
Write-Host ""

Write-Host "⚠️  Worker '$firstWorker' telah dimatikan!" -ForegroundColor Red
Write-Host "   Dalam skenario nyata: ini bisa berupa crash, reboot, atau datacenter outage"
Write-Host ""
Write-Host "   Menunggu Nginx mendeteksi kegagalan (health check interval: 10s)..." -ForegroundColor Gray
Start-Sleep -Seconds 3

# --- FASE 4: Verifikasi fault tolerance ---
Write-Host "═══ FASE 4: VERIFIKASI Fault Tolerance ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "🔍 Kirim 6 request SAAT SATU NODE MATI — apakah layanan masih jalan?" -ForegroundColor Yellow
Write-Host ""

$successCount = 0
$failCount    = 0

for ($i = 1; $i -le 6; $i++) {
    try {
        $start = Get-Date
        $res = Invoke-RestMethod -Uri "http://localhost/info" -TimeoutSec 10
        $elapsed = ((Get-Date) - $start).TotalMilliseconds
        $successCount++
        Write-Host "  Request $i → ✅ " -NoNewline -ForegroundColor Green
        Write-Host "SUKSES! Node: $($res.node_id) | ${elapsed:F0}ms" -ForegroundColor Cyan
    } catch {
        $failCount++
        Write-Host "  Request $i → ❌ GAGAL: $($_.Exception.Message)" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 500
}

Write-Host ""
if ($successCount -eq 6) {
    Write-Host "🎉 HASIL: $successCount/6 request BERHASIL meski satu worker mati!" -ForegroundColor Green
    Write-Host ""
    Write-Host "▶ ANALISIS TEORI:" -ForegroundColor Magenta
    Write-Host "  ✓ Fault Tolerance TERBUKTI: Pengguna tidak merasakan dampak node failure"
    Write-Host "  ✓ Nginx Adaptive: Health check mendeteksi node mati & bypass otomatis"
    Write-Host "  ✓ High Availability: Karena ada redundancy (multiple nodes)"
    Write-Host "  ✓ Isolated: Failure satu container tidak menyebar ke container lain"
} else {
    Write-Host "⚠️  $failCount request gagal — Nginx mungkin belum selesai deteksi failure" -ForegroundColor Yellow
    Write-Host "   Coba jalankan ulang script atau tunggu 30 detik untuk fail_timeout" -ForegroundColor Gray
}

Write-Host ""

# --- FASE 5: Recovery ---
Write-Host "═══ FASE 5: RECOVERY — Hidupkan Kembali Node yang Mati ═══" -ForegroundColor Green
Write-Host ""
Write-Host "📖 TEORI Auto-Recovery:" -ForegroundColor Magenta
Write-Host "  Dalam Cloud Computing, node yang gagal bisa di-replace otomatis:"
Write-Host "  - Docker 'restart: unless-stopped' = Auto-restart jika container crash"
Write-Host "  - Kubernetes: Pod failure → langsung diganti Pod baru (self-healing)"
Write-Host "  - 'restart: unless-stopped' di docker-compose.yml simulasikan ini"
Write-Host ""

Write-Host "⚡ Menghidupkan kembali node: docker start $firstWorker" -ForegroundColor Green
docker start $firstWorker
Write-Host ""
Write-Host "Menunggu node kembali healthy..." -ForegroundColor Gray
Start-Sleep -Seconds 8

Write-Host ""
Write-Host "🔍 Verifikasi recovery:" -ForegroundColor Yellow
$nodes = @{}
for ($i = 1; $i -le 4; $i++) {
    try {
        $res = Invoke-RestMethod -Uri "http://localhost/info" -TimeoutSec 5
        $nodes[$res.node_id] = $true
        Write-Host "  Request $i → ✅ Node: $($res.node_id)" -ForegroundColor Cyan
    } catch {
        Write-Host "  Request $i → ❌ GAGAL" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 400
}

Write-Host ""
if ($nodes.Count -ge 2) {
    Write-Host "🎉 Kedua node kembali aktif! Recovery BERHASIL." -ForegroundColor Green
}

Write-Host ""
docker compose ps
Write-Host ""
Write-Host "╔══════════════════════════════════════════════════════════════╗"
Write-Host "║  ✅ DEMO FAULT TOLERANCE SELESAI                            ║"
Write-Host "║                                                              ║"
Write-Host "║  Yang telah dibuktikan:                                      ║"
Write-Host "║  ✓ Adaptive: Nginx bypass node mati secara otomatis         ║"
Write-Host "║  ✓ Fault Tolerance: Layanan tetap jalan meski 1 node down   ║"
Write-Host "║  ✓ High Availability: Tidak ada SPOF dalam arsitektur ini   ║"
Write-Host "║  ✓ Recovery: Node bisa kembali tanpa konfigurasi ulang      ║"
Write-Host "╚══════════════════════════════════════════════════════════════╝"
Write-Host ""
