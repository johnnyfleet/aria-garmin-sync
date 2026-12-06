# Base images are pinned by digest so Dependabot proposes (and CI tests) upstream rebuilds,
# including security-only rebuilds of the same tag.
FROM ghcr.io/astral-sh/uv:0.13.10@sha256:a3ea1357342c1a4bf9a0c53a3deb1b55379aefa037338d8113d5771efa01774f AS uv

FROM python:3.12-slim@sha256:5b5fe805d367f8f5a359ded6ab2652b7f9a206453ee6ee789c0045ba6ec15016

RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends tzdata \
    && rm -rf /var/lib/apt/lists/*
COPY --from=uv /uv /usr/local/bin/uv

WORKDIR /app
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PYTHON_DOWNLOADS=never
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project
COPY src ./src
RUN uv sync --frozen --no-dev

ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    ARIA_SYNC_DATA_DIR=/data \
    HOME=/tmp \
    TZ=Pacific/Auckland

# Starts as root so Unraid's Tailscale hook can install itself; aria-sync then
# drops to PUID:PGID (default 99:100, Unraid's nobody:users) before doing anything.
ENV PUID=99 PGID=100
VOLUME /data
EXPOSE 8080

# Unhealthy if no successful cycle in 3 poll intervals (default 3 hours).
HEALTHCHECK --interval=5m --start-period=2m \
    CMD python -c "import os,sys,time; i=int(os.environ.get('ARIA_SYNC_POLL_INTERVAL','3600')); sys.exit(time.time()-os.path.getmtime('/data/heartbeat') > 3*i)"

ENTRYPOINT ["aria-sync"]
CMD ["run"]
