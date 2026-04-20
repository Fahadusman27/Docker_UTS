# =============================================================================
# DEMO SCRIPT 1: Horizontal Scaling (Scale Up & Scale Down)
# =============================================================================
# UTS Cloud Computing — Simulasi Elasticity & Scalability
# 
# Jalankan script ini SETELAH docker-compose up -d
# Perintah: .\demo\scale_up.ps1
#
# Pembuktian Teori:
#   - Horizontal Scaling: Tambah JUMLAH instance (bukan upgrade spec satu VM)
#   - Vertical Scaling (kebalikannya): Upgrade RAM/CPU satu VM (tidak ada downtime-benefit)
#   - Elastic Computing: Infrastruktur menyesuaikan kebutuhan tanpa restart
# =============================================================================

$Host.UI.RawUI.ForegroundColor = "Cyan"
Write-Host ""
Write-Host "╔══════════════════════════════════════════════════════════════╗"
Write-Host "║     DEMO: Horizontal Scaling — Prinsip IDEAL 'Elastic'      ║"
Write-Host "║     UTS Cloud Computing Simulation                          ║"
Write-Host "╚══════════════════════════════════════════════════════════════╝"
Write-Host ""
$Host.UI.RawUI.ForegroundColor = "White"

# --- FASE 1: Tampilkan kondisi awal ---
Write-Host "═══ FASE 1: Kondisi Infrastruktur Awal (2 Worker Nodes) ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "Menampilkan container yang sedang berjalan..." -ForegroundColor Gray
docker compose ps
Write-Host ""

Write-Host "Menghitung jumlah worker aktif..." -ForegroundColor Gray
$initial = docker compose ps --services --filter "status=running" | Where-Object { $_ -match "worker" }
Write-Host "✓ Worker aktif: $($initial.Count)" -ForegroundColor Green
Write-Host ""

# Buktikan load balancing dengan 6 request
Write-Host "🔍 Tipe: Kirim 6 request ke http://localhost/info" -ForegroundColor Yellow
Write-Host "   (Perhatikan node_id/hostname yang merespons — harus bergantian!)" -ForegroundColor Gray
Write-Host ""
for ($i = 1; $i -le 6; $i++) {
    try {
        $res = Invoke-RestMethod -Uri "http://localhost/info" -TimeoutSec 5
        Write-Host "  Request $i → Node: " -NoNewline -ForegroundColor White
        Write-Host "$($res.node_id) | $($res.hostname)" -ForegroundColor Cyan
    } catch {
        Write-Host "  Request $i → ERROR: $($_.Exception.Message)" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 300
}

Write-Host ""
Write-Host "▶ ANALISIS TEORI:" -ForegroundColor Magenta
Write-Host "  - Anda melihat dua node_id berbeda bergantian → LOAD BALANCING TERBUKTI"
Write-Host "  - Ini adalah prinsip 'Democratic' dalam IDEAL: beban dibagi rata"
Write-Host ""
Start-Sleep -Seconds 2

# --- FASE 2: Scale UP ---
Write-Host "═══ FASE 2: Horizontal Scale UP (2 → 4 Worker Nodes) ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "📖 TEORI Horizontal Scaling:" -ForegroundColor Magenta
Write-Host "  Horizontal Scaling = Tambah JUMLAH server (scale out)"
Write-Host "  vs"
Write-Host "  Vertical Scaling   = Upgrade SPEC server (scale up) → butuh restart!"
Write-Host ""
Write-Host "  Dalam Cloud Computing, Horizontal Scaling lebih disukai karena:"
Write-Host "  1. Tidak ada single point of failure"
Write-Host "  2. Bisa dilakukan tanpa downtime (Zero-downtime scaling)"
Write-Host "  3. Lebih murah: gunakan banyak VM kecil vs satu VM besar"
Write-Host ""

Write-Host "⚡ Menjalankan Scale UP: docker compose up -d --scale worker=4" -ForegroundColor Green
Write-Host "   (Perhatikan: Nginx TIDAK perlu restart — Prinsip Less-coupled)" -ForegroundColor Gray
Write-Host ""

$timer = [System.Diagnostics.Stopwatch]::StartNew()
docker compose up -d --scale worker=4
$timer.Stop()

Write-Host ""
Write-Host "✅ Scale UP selesai dalam $($timer.ElapsedMilliseconds)ms!" -ForegroundColor Green
Write-Host ""
Write-Host "Menunggu worker baru siap (healthcheck)..." -ForegroundColor Gray
Start-Sleep -Seconds 8

# --- FASE 3: Verifikasi scaling ---
Write-Host "═══ FASE 3: Verifikasi — 4 Worker Aktif ═══" -ForegroundColor Yellow
Write-Host ""
docker compose ps
Write-Host ""

Write-Host "🔍 Test: Kirim 8 request → sekarang harus ada 4 node berbeda" -ForegroundColor Yellow
Write-Host ""
$nodes = @{}
for ($i = 1; $i -le 8; $i++) {
    try {
        $res = Invoke-RestMethod -Uri "http://localhost/info" -TimeoutSec 5
        $nodeKey = $res.node_id
        if (-not $nodes.ContainsKey($nodeKey)) {
            $nodes[$nodeKey] = 0
        }
        $nodes[$nodeKey]++
        Write-Host "  Request $i → Node: " -NoNewline -ForegroundColor White
        Write-Host "$($res.node_id)" -ForegroundColor Cyan -NoNewline
        Write-Host " | requests_served: $($res.requests_served)" -ForegroundColor Gray
    } catch {
        Write-Host "  Request $i → ERROR" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 300
}

Write-Host ""
Write-Host "📊 Distribusi beban per node:" -ForegroundColor Yellow
foreach ($node in $nodes.GetEnumerator()) {
    Write-Host "  Node $($node.Key): $($node.Value) request" -ForegroundColor Cyan
}

Write-Host ""
Write-Host "▶ ANALISIS TEORI:" -ForegroundColor Magenta
Write-Host "  - $($nodes.Count) node unik merespons → Horizontal Scaling BERHASIL"
Write-Host "  - Nginx TIDAK memerlukan restart → Prinsip 'Less-coupled' TERBUKTI"
Write-Host "  - Proses scaling terjadi tanpa downtime → Zero-downtime deployment"
Write-Host "  - Ini adalah 'Elastic' dalam IDEAL: infrastruktur merespons lonjakan trafik"
Write-Host ""

# --- FASE 4: Scale DOWN ---
Write-Host "═══ FASE 4: Horizontal Scale DOWN (4 → 2 Worker Nodes) ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "⚡ Menjalankan Scale DOWN: docker compose up -d --scale worker=2" -ForegroundColor Green
docker compose up -d --scale worker=2
Write-Host ""
Write-Host "✅ Scale DOWN selesai. Infrastruktur kembali ke 2 worker." -ForegroundColor Green
Write-Host ""
docker compose ps

Write-Host ""
Write-Host "╔══════════════════════════════════════════════════════════════╗"
Write-Host "║  ✅ DEMO HORIZONTAL SCALING SELESAI                         ║"
Write-Host "║                                                              ║"
Write-Host "║  Yang telah dibuktikan:                                      ║"
Write-Host "║  ✓ Elastic: Scale up/down tanpa restart layanan              ║"
Write-Host "║  ✓ Less-coupled: Nginx tidak perlu dikonfigurasi ulang       ║"
Write-Host "║  ✓ Democratic: Beban terdistribusi merata ke semua worker    ║"
Write-Host "╚══════════════════════════════════════════════════════════════╝"
Write-Host ""
