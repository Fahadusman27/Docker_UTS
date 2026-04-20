"""
=============================================================================
WORKER APPLICATION — Simulasi Compute Node (IaaS)
=============================================================================
Aplikasi Flask yang mensimulasikan sebuah "Virtual Machine" dalam Cloud.

Konsep yang diimplementasikan:
  - Setiap instance memiliki identity unik (hostname = container ID)
  - Menghitung berapa request yang sudah ditangani (request counter)
  - Integrasi Redis sebagai shared cache layer
  - Endpoint /heavy untuk simulasi CPU-intensive workload
  - Endpoint /cached untuk demonstrasi cache hit vs miss
  - Endpoint /info untuk membuktikan load balancing (hostname berbeda)

Prinsip IDEAL yang dibuktikan:
  I = Isolated    → App tidak tahu tentang app lain, hanya tahu Redis
  D = Democratic  → Semua instance kode yang sama, resource limit sama
  E = Elastic     → Bisa di-replicate tanpa perubahan kode
  A = Adaptive    → Health check memungkinkan LB adaptasi ke node hidup
  L = Less-coupled→ App tidak bergantung langsung ke nginx/LB
=============================================================================
"""

import os
import time
import hashlib
import socket
import platform
import threading
from datetime import datetime
from functools import lru_cache

import redis
from flask import Flask, jsonify, request, render_template_string

# =============================================================================
# INISIALISASI APLIKASI
# =============================================================================
app = Flask(__name__)

# Identity node: hostname = container ID (diringkas 12 karakter pertama)
HOSTNAME = socket.gethostname()
NODE_ID  = HOSTNAME[:12]
START_TIME = datetime.now()

# Thread-safe request counter
_lock = threading.Lock()
request_count = 0

# =============================================================================
# KONEKSI REDIS
# Prinsip Less-coupled: App mencoba konek Redis, tapi tetap jalan jika gagal
# =============================================================================
REDIS_HOST = os.environ.get("REDIS_HOST", "localhost")
REDIS_PORT = int(os.environ.get("REDIS_PORT", 6379))

try:
    cache = redis.Redis(
        host=REDIS_HOST,
        port=REDIS_PORT,
        decode_responses=True,
        socket_connect_timeout=2,
        socket_timeout=2
    )
    cache.ping()
    REDIS_AVAILABLE = True
except Exception:
    cache = None
    REDIS_AVAILABLE = False


def increment_counter():
    """Thread-safe request counter increment."""
    global request_count
    with _lock:
        request_count += 1
        return request_count


def get_node_info():
    """Informasi dasar node untuk diinject ke setiap response."""
    return {
        "node_id":      NODE_ID,
        "hostname":     HOSTNAME,
        "uptime":       str(datetime.now() - START_TIME).split(".")[0],
        "requests_served": request_count,
        "redis_connected": REDIS_AVAILABLE,
        "timestamp":    datetime.now().isoformat(),
    }


# =============================================================================
# HTML TEMPLATE — Dashboard Node
# =============================================================================
DASHBOARD_HTML = """
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="description" content="Mini-Cloud Worker Node Dashboard - UTS Cloud Computing">
<title>☁️ Mini-Cloud Node Dashboard</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap" rel="stylesheet">
<style>
  :root {
    --bg:        #0d1117;
    --surface:   #161b22;
    --border:    #30363d;
    --accent:    #2ea043;
    --blue:      #58a6ff;
    --purple:    #bc8cff;
    --orange:    #f0883e;
    --red:       #f85149;
    --text:      #e6edf3;
    --muted:     #8b949e;
    --radius:    12px;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    font-family: 'Inter', sans-serif;
    background: var(--bg);
    color: var(--text);
    min-height: 100vh;
    padding: 24px;
  }
  .header {
    text-align: center;
    margin-bottom: 32px;
    padding: 32px;
    background: linear-gradient(135deg, #1a1f2e 0%, #161b22 100%);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    position: relative;
    overflow: hidden;
  }
  .header::before {
    content: '';
    position: absolute;
    top: -50%;
    left: -50%;
    width: 200%;
    height: 200%;
    background: radial-gradient(circle at 50% 50%, rgba(46,160,67,0.08) 0%, transparent 60%);
  }
  .header h1 {
    font-size: 2rem;
    font-weight: 800;
    background: linear-gradient(90deg, #58a6ff, #2ea043, #bc8cff);
    -webkit-background-clip: text;
    -webkit-text-fill-color: transparent;
    background-clip: text;
    margin-bottom: 8px;
  }
  .header .subtitle { color: var(--muted); font-size: 0.9rem; }
  .node-badge {
    display: inline-flex;
    align-items: center;
    gap: 8px;
    background: rgba(46,160,67,0.15);
    border: 1px solid var(--accent);
    border-radius: 20px;
    padding: 6px 16px;
    margin-top: 16px;
    font-family: 'JetBrains Mono', monospace;
    font-size: 0.85rem;
    color: var(--accent);
  }
  .pulse {
    width: 8px; height: 8px;
    background: var(--accent);
    border-radius: 50%;
    animation: pulse 2s infinite;
  }
  @keyframes pulse {
    0%, 100% { opacity: 1; transform: scale(1); }
    50%       { opacity: 0.5; transform: scale(1.3); }
  }
  .grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
    gap: 16px;
    margin-bottom: 24px;
  }
  .card {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 20px;
    transition: border-color 0.2s, transform 0.2s;
  }
  .card:hover { border-color: var(--blue); transform: translateY(-2px); }
  .card-title {
    font-size: 0.75rem;
    font-weight: 600;
    text-transform: uppercase;
    letter-spacing: 0.08em;
    color: var(--muted);
    margin-bottom: 12px;
  }
  .card-value {
    font-family: 'JetBrains Mono', monospace;
    font-size: 1.4rem;
    font-weight: 600;
    color: var(--blue);
  }
  .card-desc { font-size: 0.8rem; color: var(--muted); margin-top: 4px; }
  .endpoints {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 24px;
    margin-bottom: 24px;
  }
  .endpoints h2 {
    font-size: 1rem;
    font-weight: 600;
    margin-bottom: 16px;
    color: var(--purple);
  }
  .endpoint-list { display: flex; flex-direction: column; gap: 10px; }
  .endpoint {
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 12px 16px;
    background: var(--bg);
    border-radius: 8px;
    border: 1px solid var(--border);
    text-decoration: none;
    transition: background 0.2s;
  }
  .endpoint:hover { background: rgba(88,166,255,0.05); border-color: var(--blue); }
  .method {
    font-family: 'JetBrains Mono', monospace;
    font-size: 0.7rem;
    font-weight: 600;
    padding: 2px 8px;
    border-radius: 4px;
    background: rgba(46,160,67,0.2);
    color: var(--accent);
    flex-shrink: 0;
  }
  .path {
    font-family: 'JetBrains Mono', monospace;
    font-size: 0.85rem;
    color: var(--blue);
    flex-shrink: 0;
  }
  .desc { font-size: 0.8rem; color: var(--muted); }
  .ideal-section {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius);
    padding: 24px;
  }
  .ideal-section h2 {
    font-size: 1rem;
    font-weight: 600;
    color: var(--orange);
    margin-bottom: 16px;
  }
  .ideal-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
    gap: 12px;
  }
  .ideal-item {
    padding: 12px;
    border-radius: 8px;
    border: 1px solid var(--border);
  }
  .ideal-letter {
    font-size: 1.5rem;
    font-weight: 800;
    color: var(--orange);
  }
  .ideal-word { font-size: 0.8rem; font-weight: 600; color: var(--text); }
  .ideal-desc { font-size: 0.72rem; color: var(--muted); margin-top: 4px; }
  .footer { text-align: center; margin-top: 24px; color: var(--muted); font-size: 0.8rem; }
</style>
</head>
<body>
<div class="header">
  <h1>☁️ Mini-Cloud Node Dashboard</h1>
  <div class="subtitle">UTS Cloud Computing — Simulasi Mini-Cloud Environment</div>
  <div class="node-badge">
    <div class="pulse"></div>
    Node: {{ node_id }} &nbsp;|&nbsp; {{ hostname }}
  </div>
</div>

<div class="grid">
  <div class="card">
    <div class="card-title">🖥️ Node Identity</div>
    <div class="card-value">{{ node_id }}</div>
    <div class="card-desc">Container Hostname: {{ hostname }}</div>
  </div>
  <div class="card">
    <div class="card-title">📊 Requests Handled</div>
    <div class="card-value">{{ request_count }}</div>
    <div class="card-desc">Oleh node ini sejak startup</div>
  </div>
  <div class="card">
    <div class="card-title">⏱️ Node Uptime</div>
    <div class="card-value">{{ uptime }}</div>
    <div class="card-desc">Sejak container start</div>
  </div>
  <div class="card">
    <div class="card-title">🗄️ Redis Cache</div>
    <div class="card-value" style="color: {{ '#2ea043' if redis_ok else '#f85149' }}">
      {{ 'CONNECTED' if redis_ok else 'OFFLINE' }}
    </div>
    <div class="card-desc">Status koneksi cache layer</div>
  </div>
</div>

<div class="endpoints">
  <h2>🔗 Available Endpoints (akses via http://localhost/...)</h2>
  <div class="endpoint-list">
    <a class="endpoint" href="/info"    target="_blank">
      <span class="method">GET</span>
      <span class="path">/info</span>
      <span class="desc">JSON identity node — buktikan load balancing (hostname berubah setiap refresh)</span>
    </a>
    <a class="endpoint" href="/cached"  target="_blank">
      <span class="method">GET</span>
      <span class="path">/cached</span>
      <span class="desc">Endpoint di-cache Nginx 30 detik — X-Cache-Status: HIT/MISS</span>
    </a>
    <a class="endpoint" href="/heavy"   target="_blank">
      <span class="method">GET</span>
      <span class="path">/heavy</span>
      <span class="desc">Simulasi CPU-intensive task — untuk demo load balancing & caching</span>
    </a>
    <a class="endpoint" href="/cache-demo" target="_blank">
      <span class="method">GET</span>
      <span class="path">/cache-demo</span>
      <span class="desc">Demo Redis cache hit vs miss (TTL 15 detik) + response time</span>
    </a>
    <a class="endpoint" href="/health"  target="_blank">
      <span class="method">GET</span>
      <span class="path">/health</span>
      <span class="desc">Health check — digunakan Nginx untuk fault tolerance detection</span>
    </a>
    <a class="endpoint" href="/nginx-status" target="_blank">
      <span class="method">GET</span>
      <span class="path">/nginx-status</span>
      <span class="desc">Status Nginx: active connections, total requests</span>
    </a>
  </div>
</div>

<div class="ideal-section">
  <h2>📐 Pembuktian Prinsip IDEAL dalam Simulasi Ini</h2>
  <div class="ideal-grid">
    <div class="ideal-item">
      <div class="ideal-letter">I</div>
      <div class="ideal-word">Isolated</div>
      <div class="ideal-desc">Node berjalan dalam network "mini-cloud-network" yang terisolasi dari host</div>
    </div>
    <div class="ideal-item">
      <div class="ideal-letter">D</div>
      <div class="ideal-word">Democratic</div>
      <div class="ideal-desc">Semua worker dibatasi 128MB RAM & 0.5 CPU — resource setara</div>
    </div>
    <div class="ideal-item">
      <div class="ideal-letter">E</div>
      <div class="ideal-word">Elastic</div>
      <div class="ideal-desc">Scale: docker compose up -d --scale worker=N tanpa restart Nginx</div>
    </div>
    <div class="ideal-item">
      <div class="ideal-letter">A</div>
      <div class="ideal-word">Adaptive</div>
      <div class="ideal-desc">Nginx health check deteksi node failure & bypass node mati otomatis</div>
    </div>
    <div class="ideal-item">
      <div class="ideal-letter">L</div>
      <div class="ideal-word">Less-coupled</div>
      <div class="ideal-desc">Worker tidak tahu tentang Nginx. Nginx tidak perlu restart saat worker diganti</div>
    </div>
  </div>
</div>

<div class="footer">
  Mini-Cloud Environment © 2025 — UTS Cloud Computing &nbsp;|&nbsp; Refreshed: {{ timestamp }}
</div>

<script>
  // Auto-refresh setiap 10 detik untuk membuktikan load balancing di video
  setTimeout(() => location.reload(), 10000);
</script>
</body>
</html>
"""


# =============================================================================
# ENDPOINTS
# =============================================================================

@app.route("/")
def index():
    """Dashboard utama node — refresh untuk melihat hostname berganti (LB proof)."""
    cnt = increment_counter()
    return render_template_string(
        DASHBOARD_HTML,
        node_id      = NODE_ID,
        hostname     = HOSTNAME,
        uptime       = str(datetime.now() - START_TIME).split(".")[0],
        request_count= cnt,
        redis_ok     = REDIS_AVAILABLE,
        timestamp    = datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    )


@app.route("/info")
def info():
    """
    JSON endpoint untuk membuktikan load balancing.
    Akses berulang via curl: setiap response akan menunjukkan node_id yang berbeda.
    """
    increment_counter()
    return jsonify({
        "status":  "ok",
        "message": "Node ini merespons request Anda",
        **get_node_info(),
        "cloud_concept": "Load Balancing: Nginx mendistribusikan request ke node ini via Round-Robin"
    })


@app.route("/health")
def health():
    """
    Health check endpoint.
    Digunakan Nginx untuk mendeteksi apakah node ini masih hidup.
    Jika endpoint ini tidak merespons, Nginx akan bypass node ini (Fault Tolerance).
    """
    redis_status = "connected" if REDIS_AVAILABLE else "disconnected"
    try:
        if cache:
            cache.ping()
    except Exception:
        redis_status = "error"

    return jsonify({
        "status":      "healthy",
        "node_id":     NODE_ID,
        "hostname":    HOSTNAME,
        "redis":       redis_status,
        "uptime":      str(datetime.now() - START_TIME).split(".")[0],
        "cloud_concept": "Health Check: Nginx menggunakan endpoint ini untuk Adaptive fault detection"
    })


@app.route("/heavy")
def heavy():
    """
    Simulasi CPU-intensive task (misal: image processing, ML inference).
    
    Tanpa cache: setiap request trigger komputasi berat → worker terbebani.
    Dengan cache: hasil disimpan Redis, worker tidak perlu komputasi ulang.
    
    Demonstrasikan: akses /heavy berkali-kali, lalu /cache-demo untuk lihat perbedaan.
    """
    increment_counter()
    start = time.time()

    # Simulasi heavy computation: hashing iteratif
    result = "cloud-computing-uts"
    for i in range(200_000):
        result = hashlib.sha256(f"{result}{i}".encode()).hexdigest()

    elapsed = round(time.time() - start, 4)

    return jsonify({
        "status":       "completed",
        "node_id":      NODE_ID,
        "hostname":     HOSTNAME,
        "computation":  "SHA-256 x200,000 iterations",
        "result_hash":  result[:32] + "...",
        "time_taken_s": elapsed,
        "timestamp":    datetime.now().isoformat(),
        "cloud_concept": (
            "Tanpa caching, setiap request melakukan komputasi ulang. "
            f"Waktu: {elapsed}s. Coba /cache-demo untuk lihat efek caching!"
        )
    })


@app.route("/cached")
def cached_endpoint():
    """
    Endpoint yang di-cache di level Nginx (proxy_cache, TTL 30 detik).
    
    Cek header X-Cache-Status di response:
      MISS  = request diteruskan ke worker (komputasi terjadi)
      HIT   = response diambil dari cache Nginx (worker tidak disentuh!)
    
    Ini mensimulasikan CDN caching: edge node cache konten, backend bebas.
    """
    increment_counter()
    return jsonify({
        "status":     "ok",
        "node_id":    NODE_ID,
        "hostname":   HOSTNAME,
        "message":    "Response ini di-cache Nginx selama 30 detik",
        "generated":  datetime.now().isoformat(),
        "cloud_concept": (
            "CDN/Edge Caching: Response pertama = MISS (dari worker). "
            "Response selanjutnya = HIT (dari cache Nginx). "
            "Perhatikan header X-Cache-Status dan X-Upstream-Node!"
        )
    })


@app.route("/cache-demo")
def cache_demo():
    """
    Demo Redis caching dengan perbandingan waktu eksekusi.
    
    Request 1: Cache MISS → komputasi terjadi di worker → Redis simpan hasilnya
    Request 2: Cache HIT  → ambil dari Redis → tidak perlu komputasi ulang
    
    Pembuktian visual: response time MISS vs HIT berbeda signifikan.
    """
    increment_counter()
    cache_key = "heavy_computation_result"
    cache_ttl = 15  # detik

    start = time.time()

    if REDIS_AVAILABLE:
        cached_result = cache.get(cache_key)
        if cached_result:
            # CACHE HIT — tidak perlu komputasi
            elapsed = round(time.time() - start, 6)
            return jsonify({
                "cache_status":   "HIT",
                "source":         "Redis Cache",
                "node_id":        NODE_ID,
                "result":         cached_result[:32] + "...",
                "time_taken_s":   elapsed,
                "ttl_remaining_s": cache.ttl(cache_key),
                "cloud_concept": (
                    f"CACHE HIT! Redis mengembalikan hasil dalam {elapsed:.6f}s. "
                    "Worker tidak perlu melakukan komputasi. "
                    "Ini adalah prinsip dasar Caching Layer dalam Cloud Architecture."
                )
            })

    # CACHE MISS — lakukan komputasi
    result = "cloud-computing-uts"
    for i in range(200_000):
        result = hashlib.sha256(f"{result}{i}".encode()).hexdigest()

    elapsed = round(time.time() - start, 4)

    # Simpan ke Redis
    if REDIS_AVAILABLE:
        cache.setex(cache_key, cache_ttl, result)

    return jsonify({
        "cache_status":  "MISS",
        "source":        "Worker Computation",
        "node_id":       NODE_ID,
        "result":        result[:32] + "...",
        "time_taken_s":  elapsed,
        "cached_for_s":  cache_ttl,
        "cloud_concept": (
            f"CACHE MISS! Komputasi selesai dalam {elapsed:.4f}s. "
            f"Hasil disimpan ke Redis selama {cache_ttl} detik. "
            "Request berikutnya akan di-serve dari cache (jauh lebih cepat)."
        )
    })


@app.route("/stats")
def stats():
    """Statistik node ini untuk monitoring."""
    increment_counter()
    redis_info = {}
    if REDIS_AVAILABLE:
        try:
            info = cache.info("stats")
            redis_info = {
                "keyspace_hits":   info.get("keyspace_hits", 0),
                "keyspace_misses": info.get("keyspace_misses", 0),
                "total_commands":  info.get("total_commands_processed", 0),
            }
        except Exception:
            pass

    return jsonify({
        "node":        get_node_info(),
        "redis_stats": redis_info,
        "cloud_concept": "Monitoring: Visibilitas penuh terhadap setiap node adalah kunci Cloud Management."
    })


# =============================================================================
# ENTRY POINT
# =============================================================================
if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=5000,
        debug=False,
        threaded=True   # Handle concurrent requests (simulasi multi-user)
    )
