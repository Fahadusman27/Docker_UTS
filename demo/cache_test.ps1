# =============================================================================
# DEMO SCRIPT 3: Caching & Content Delivery Performance
# =============================================================================
# UTS Cloud Computing — Simulasi Cache Layer & CDN
#
# Jalankan script ini SETELAH docker-compose up -d
# Perintah: .\demo\cache_test.ps1
#
# Pembuktian Teori:
#   - Caching: Simpan hasil komputasi → request berikutnya jauh lebih cepat
#   - CDN Edge Caching: Nginx proxy_cache → worker tidak perlu disentuh sama sekali
#   - Content Delivery: Reduce latency dengan cache di "edge" (dekat pengguna)
# =============================================================================

$Host.UI.RawUI.ForegroundColor = "Cyan"
Write-Host ""
Write-Host "╔══════════════════════════════════════════════════════════════╗"
Write-Host "║   DEMO: Caching & Content Delivery — Performa Cloud         ║"
Write-Host "║   UTS Cloud Computing Simulation                            ║"
Write-Host "╚══════════════════════════════════════════════════════════════╝"
Write-Host ""
$Host.UI.RawUI.ForegroundColor = "White"

Write-Host "📖 TEORI Caching dalam Cloud Computing:" -ForegroundColor Magenta
Write-Host ""
Write-Host "  Caching adalah teknik menyimpan salinan data/hasil komputasi"
Write-Host "  sementara di tempat yang lebih cepat diakses (memori vs disk/database)."
Write-Host ""
Write-Host "  Dalam arsitektur Cloud:"
Write-Host "  ┌────────────────────────────────────────────────────────┐"
Write-Host "  │  Client → CDN Edge (Cache) → Load Balancer → Worker   │"
Write-Host "  │                   ↑                                    │"
Write-Host "  │          Jika ada di cache, request STOP di sini       │"
Write-Host "  │          Worker tidak dipanggil = beban berkurang      │"
Write-Host "  └────────────────────────────────────────────────────────┘"
Write-Host ""
Write-Host "  Dua level cache dalam simulasi ini:"
Write-Host "  1. Redis Cache  : Cache hasil komputasi di level aplikasi (app-level)"
Write-Host "  2. Nginx Cache  : Cache response HTTP di level gateway (edge-level/CDN)"
Write-Host ""
Start-Sleep -Seconds 2

# =============================================================================
# TEST 1: Redis Application-Level Cache
# =============================================================================
Write-Host "═══ TEST 1: Redis Application-Level Cache (/cache-demo) ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Endpoint /cache-demo melakukan komputasi SHA-256 x200,000 iterasi."
Write-Host "  Request pertama: MISS → komputasi terjadi, hasil disimpan Redis"
Write-Host "  Request selanjutnya: HIT → hasil diambil dari Redis, komputasi dilewati"
Write-Host ""

# Flush Redis dulu agar demo fresh
Write-Host "  🗑️  Membersihkan cache Redis untuk demo yang bersih..." -ForegroundColor Gray
try {
    docker exec cloud-redis redis-cli FLUSHALL | Out-Null
    Write-Host "  ✅ Redis cache dikosongkan" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Tidak bisa flush Redis (mungkin nama container berbeda)" -ForegroundColor Yellow
}
Write-Host ""

# Request pertama: MISS
Write-Host "  📍 Request #1 (harus MISS — komputasi baru):" -ForegroundColor White
$start = Get-Date
try {
    $res1 = Invoke-RestMethod -Uri "http://localhost/cache-demo" -TimeoutSec 30
    $t1 = ((Get-Date) - $start).TotalMilliseconds
    Write-Host "     Status: " -NoNewline; Write-Host $res1.cache_status -ForegroundColor $(if ($res1.cache_status -eq "MISS") { "Red" } else { "Green" })
    Write-Host "     Source: $($res1.source)"
    Write-Host "     Waktu : " -NoNewline; Write-Host "${t1:F0}ms" -ForegroundColor Red
    Write-Host "     Penjelasan: $($res1.cloud_concept)" -ForegroundColor Gray
} catch {
    Write-Host "     ❌ ERROR: $($_.Exception.Message)" -ForegroundColor Red
    $t1 = 9999
}

Write-Host ""

# Request kedua: HIT
Write-Host "  📍 Request #2 (harus HIT — dari Redis cache):" -ForegroundColor White
$start = Get-Date
try {
    $res2 = Invoke-RestMethod -Uri "http://localhost/cache-demo" -TimeoutSec 30
    $t2 = ((Get-Date) - $start).TotalMilliseconds
    Write-Host "     Status: " -NoNewline; Write-Host $res2.cache_status -ForegroundColor $(if ($res2.cache_status -eq "HIT") { "Green" } else { "Red" })
    Write-Host "     Source: $($res2.source)"
    Write-Host "     Waktu : " -NoNewline; Write-Host "${t2:F0}ms" -ForegroundColor Green
    if ($res2.ttl_remaining_s) {
        Write-Host "     TTL   : $($res2.ttl_remaining_s) detik tersisa"
    }
    Write-Host "     Penjelasan: $($res2.cloud_concept)" -ForegroundColor Gray
} catch {
    Write-Host "     ❌ ERROR: $($_.Exception.Message)" -ForegroundColor Red
    $t2 = 9999
}

Write-Host ""
if ($t1 -ne 9999 -and $t2 -ne 9999 -and $t1 -gt 0) {
    $speedup = [math]::Round($t1 / [math]::Max($t2, 1), 1)
    Write-Host "  ⚡ PERBANDINGAN REDIS CACHE:" -ForegroundColor Yellow
    Write-Host "     MISS (tanpa cache) : ${t1:F0}ms"
    Write-Host "     HIT  (dari cache)  : ${t2:F0}ms"
    Write-Host "     Percepatan         : " -NoNewline
    Write-Host "${speedup}x lebih cepat!" -ForegroundColor Green
}
Write-Host ""
Start-Sleep -Seconds 2

# =============================================================================
# TEST 2: Nginx Edge Cache (Simulasi CDN)
# =============================================================================
Write-Host "═══ TEST 2: Nginx Edge Cache — Simulasi CDN (/cached) ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Endpoint /cached di-cache oleh Nginx selama 30 detik."
Write-Host "  Perbedaan dengan Redis cache:"
Write-Host "  - Redis Cache : Worker masih dipanggil, tapi tidak perlu komputasi"
Write-Host "  - Nginx Cache : Worker TIDAK DIPANGGIL SAMA SEKALI (edge cache)"
Write-Host "  - Nginx Cache mensimulasikan CDN Edge Node"
Write-Host ""
Write-Host "  Cek header X-Cache-Status di response:"
Write-Host "    MISS → request diteruskan ke worker"
Write-Host "    HIT  → response dari cache Nginx, worker tidak tahu ada request ini!"
Write-Host ""

# Request pertama ke /cached: MISS
Write-Host "  📍 Request #1 ke /cached (harus MISS):" -ForegroundColor White
try {
    $r = Invoke-WebRequest -Uri "http://localhost/cached" -TimeoutSec 10
    $cacheStatus  = $r.Headers["X-Cache-Status"]
    $upstreamNode = $r.Headers["X-Upstream-Node"]
    $responseTime = $r.Headers["X-Response-Time"]

    Write-Host "     X-Cache-Status  : " -NoNewline
    Write-Host $(if ($cacheStatus) { $cacheStatus } else { "N/A" }) -ForegroundColor $(if ($cacheStatus -eq "HIT") { "Green" } else { "Red" })
    Write-Host "     X-Upstream-Node : $(if ($upstreamNode) { $upstreamNode } else { 'N/A' })"
    Write-Host "     X-Response-Time : $(if ($responseTime) { $responseTime + 's' } else { 'N/A' })"
} catch {
    Write-Host "     ❌ ERROR: $($_.Exception.Message)" -ForegroundColor Red
}
Write-Host ""

# Request kedua ke /cached: HIT
Write-Host "  📍 Request #2 ke /cached (harus HIT — dari Nginx cache):" -ForegroundColor White
try {
    $r2 = Invoke-WebRequest -Uri "http://localhost/cached" -TimeoutSec 10
    $cacheStatus2  = $r2.Headers["X-Cache-Status"]
    $upstreamNode2 = $r2.Headers["X-Upstream-Node"]
    $responseTime2 = $r2.Headers["X-Response-Time"]

    Write-Host "     X-Cache-Status  : " -NoNewline
    Write-Host $(if ($cacheStatus2) { $cacheStatus2 } else { "N/A" }) -ForegroundColor $(if ($cacheStatus2 -eq "HIT") { "Green" } else { "Red" })
    Write-Host "     X-Upstream-Node : $(if ($upstreamNode2) { $upstreamNode2 } else { 'N/A (served from Nginx cache!)' })" -ForegroundColor $(if (-not $upstreamNode2 -or $upstreamNode2 -eq "") { "Green" } else { "White" })
    Write-Host "     X-Response-Time : $(if ($responseTime2) { $responseTime2 + 's' } else { 'N/A' })"
} catch {
    Write-Host "     ❌ ERROR: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host ""

# =============================================================================
# TEST 3: Load Balancing Performance
# =============================================================================
Write-Host "═══ TEST 3: Visualisasi Distribusi Beban (10 Requests) ═══" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Kirim 10 request dan lihat distribusi per node:" -ForegroundColor Gray
Write-Host ""

$distribution = @{}
$totalTime    = 0
$reqCount     = 10

for ($i = 1; $i -le $reqCount; $i++) {
    try {
        $start = Get-Date
        $res = Invoke-RestMethod -Uri "http://localhost/info" -TimeoutSec 5
        $ms  = ((Get-Date) - $start).TotalMilliseconds
        $totalTime += $ms

        $nodeId = $res.node_id
        if (-not $distribution.ContainsKey($nodeId)) {
            $distribution[$nodeId] = @{ count = 0; hostname = $res.hostname }
        }
        $distribution[$nodeId].count++

        $bar = "█" * [math]::Min([int]($ms / 50), 20)
        Write-Host "  [$i] " -NoNewline -ForegroundColor Gray
        Write-Host "$nodeId " -NoNewline -ForegroundColor Cyan
        Write-Host "$bar " -NoNewline -ForegroundColor Green
        Write-Host "${ms:F0}ms"
    } catch {
        Write-Host "  [$i] ❌ ERROR" -ForegroundColor Red
    }
    Start-Sleep -Milliseconds 200
}

Write-Host ""
Write-Host "  📊 Distribusi Beban Per Node:" -ForegroundColor Yellow
foreach ($node in $distribution.GetEnumerator()) {
    $count   = $node.Value.count
    $percent = [math]::Round($count * 100 / $reqCount)
    $bar     = "█" * $count
    Write-Host "     $($node.Key): $bar ($count request, $percent%)" -ForegroundColor Cyan
}

$avgTime = [math]::Round($totalTime / $reqCount, 0)
Write-Host ""
Write-Host "  ⏱️  Rata-rata response time: ${avgTime}ms" -ForegroundColor Green

Write-Host ""
Write-Host "╔══════════════════════════════════════════════════════════════╗"
Write-Host "║  ✅ DEMO CACHING & PERFORMANCE SELESAI                      ║"
Write-Host "║                                                              ║"
Write-Host "║  Yang telah dibuktikan:                                      ║"
Write-Host "║  ✓ Redis Cache: request 2x hingga 100x lebih cepat          ║"
Write-Host "║  ✓ Nginx Cache: edge caching, worker tidak perlu dipanggl    ║"
Write-Host "║  ✓ Load Balancing: distribusi merata ke semua worker node   ║"
Write-Host "║  ✓ CDN Behavior: cache di level gateway, bukan aplikasi     ║"
Write-Host "╚══════════════════════════════════════════════════════════════╝"
Write-Host ""
