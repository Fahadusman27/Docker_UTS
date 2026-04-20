# =============================================================================
# Worker Node Dockerfile
# =============================================================================
# Base image: Python 3.11 slim (ukuran kecil = provisioning lebih cepat)
# Prinsip IDEAL "Democratic": Image yang sama dipakai semua worker instance
# =============================================================================

FROM python:3.11-slim

# Metadata
LABEL maintainer="Cloud Architect UTS"
LABEL description="Mini-Cloud Worker Node — Simulasi IaaS Compute Instance"
LABEL version="1.0"

# Set working directory
WORKDIR /app

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements first (Docker layer caching optimization)
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY app.py .

# Expose port
EXPOSE 5000

# Health check (digunakan Docker dan Nginx untuk fault detection)
HEALTHCHECK --interval=10s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -qO- http://localhost:5000/health || exit 1

# Run dengan Gunicorn untuk production-like performance
# Prinsip Democratic: Semua instance jalankan command yang sama
CMD ["python", "-m", "gunicorn", \
     "--bind", "0.0.0.0:5000", \
     "--workers", "2", \
     "--threads", "4", \
     "--timeout", "60", \
     "--access-logfile", "-", \
     "--error-logfile", "-", \
     "app:app"]
