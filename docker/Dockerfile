# ============================================================================
# BUILD STAGE: install runtime deps into a venv
# ============================================================================
FROM python:3.11-slim AS builder

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Build tools only in builder
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential ca-certificates \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Use layer caching: requirements first
COPY requirements.txt .
RUN python -m venv /opt/venv \
 && /opt/venv/bin/pip install --no-cache-dir --upgrade pip \
 && /opt/venv/bin/pip install --no-cache-dir -r requirements.txt

# Copy source and do a quick syntax check
COPY app/ ./app/
RUN /opt/venv/bin/python -m py_compile app/main.py

# ============================================================================
# RUNTIME STAGE: minimal image with only the venv + app
# ============================================================================
FROM python:3.11-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

# Minimal OS bits
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# Non-root user
RUN groupadd -r appgroup && useradd -r -g appgroup -d /app -s /bin/bash appuser

# Bring in the venv and app code
COPY --from=builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:${PATH}"

WORKDIR /app
COPY --from=builder /app/app ./app/

# Writable dirs
RUN mkdir -p /app/data /app/logs && chown -R appuser:appgroup /app
USER appuser

# Runtime config (override at deploy/run)
ENV EXTRACT_ASSETS="bitcoin,ethereum" \
    EXTRACT_OUT="/app/data" \
    EXTRACT_VS="usd" \
    EXTRACT_DAYS="max"

# Labels
LABEL org.opencontainers.image.title="Crypto ETL Pipeline" \
      org.opencontainers.image.description="CoinGecko data extraction for BigQuery" \
      org.opencontainers.image.version="1.0.0" \
      org.opencontainers.image.vendor="Cloud-Native ETL Finance Pipeline"

# For batch/Jobs: run and exit. Use shell form to enable env var substitution.
CMD python -m app.main --assets "$EXTRACT_ASSETS" --out "$EXTRACT_OUT" --vs "$EXTRACT_VS" --days "$EXTRACT_DAYS"
