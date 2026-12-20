# wnwd/google-ip — Docker image for alexliyu7352/google_ip (ip-reanchor)
# Upstream pinned at commit afd275bea1f83f8bef09a9659aa3478c8a04be62 (2026-11-10).
FROM python:3.12-slim-bookworm@sha256:632b142d1919e68b62ff253ce73cec78dc0ea7ae7809f096f50e36311ac3d0b2

ARG CURL_CFFI_VERSION=0.17.0
ARG UPSTREAM_COMMIT=afd275bea1f83f8bef09a9659aa3478c8a04be62

LABEL org.opencontainers.image.title="google-ip" \
      org.opencontainers.image.description="Google IP geo re-anchoring (ip-reanchor): feed a VPS IP local-resident traffic signals to pull its Google region judgement back from a wrong country." \
      org.opencontainers.image.source="https://github.com/alexliyu7352/google_ip" \
      org.opencontainers.image.revision="${UPSTREAM_COMMIT}" \
      org.opencontainers.image.licenses="AGPL-3.0-or-later"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    REANCHOR_HOME=/data \
    REANCHOR_INTERVAL=1200 \
    REANCHOR_START_DELAY=0

RUN apt-get update \
    && apt-get install -y --no-install-recommends gosu \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir "curl_cffi==${CURL_CFFI_VERSION}" \
    && groupadd -g 10001 reanchor \
    && useradd -u 10001 -g 10001 -d /data -s /usr/sbin/nologin reanchor \
    && mkdir -p /app /data \
    && chown reanchor:reanchor /data

WORKDIR /app
COPY app/reanchor.py app/regions.json /app/
COPY app/seed_keywords /app/seed_keywords
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
COPY NOTICE /app/NOTICE
RUN chmod 755 /usr/local/bin/entrypoint.sh \
    && chmod -R a+rX /app

# Entrypoint starts as root only to fix /data ownership, then drops to
# uid/gid 10001 (reanchor) for everything else.
VOLUME ["/data"]

# Loop mode touches /data/.heartbeat every round; one-shot commands exit
# before the first interval, so only treat a stale heartbeat as unhealthy
# when one exists.
HEALTHCHECK --interval=5m --timeout=10s --start-period=2m --retries=3 \
  CMD python3 -c "import os,time,sys; p='/data/.heartbeat'; sys.exit(0 if not os.path.exists(p) or time.time()-os.path.getmtime(p) < int(os.environ.get('REANCHOR_INTERVAL','1200'))*2+900 else 1)"

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["loop"]
