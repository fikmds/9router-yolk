# 9Router Yolk — Pterodactyl yolk image: 9Router + Cloudflare Tunnel + CLI
# Base: Node 24 LTS (pin persis), Debian bookworm slim.
FROM node:24.24.0-bookworm-slim@sha256:57701ab7c5e907b8a28c043c4ae5dad66156fc2016bc05602f07d688cf2c0202

ARG NINEROUTER_VERSION=0.6.3
ARG CLOUDFLARED_VERSION=2026.12.2
ARG TARGETARCH

LABEL org.opencontainers.image.title="9Router Yolk" \
      org.opencontainers.image.description="Pterodactyl yolk: 9Router + Cloudflare Tunnel + interactive CLI menu" \
      org.opencontainers.image.source="https://github.com/fikmds/9router-yolk" \
      org.opencontainers.image.licenses="MIT"

ENV DEBIAN_FRONTEND=noninteractive \
    USER=container \
    HOME=/home/container \
    NODE_ENV=production

# Runtime tools only. No build toolchain in the final image.
# util-linux: flock + setsid untuk install update runtime yang terkunci.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      bash ca-certificates curl tini procps tzdata util-linux \
 && rm -rf /var/lib/apt/lists/*

# 9Router baked into the image (pinned) = fallback/rollback. Runtime
# update (auto latest / pin / downgrade) installs atomically into the
# volume .local/9router-versions/<version> via the CLI; a new image is
# only needed to move the baked fallback itself.
RUN npm install -g --no-audit --no-fund "9router@${NINEROUTER_VERSION}" \
 && npm cache clean --force \
 && test -x /usr/local/bin/9router \
 && node -e "const v=require('/usr/local/lib/node_modules/9router/package.json').version; if(v!==process.env.NINEROUTER_VERSION && v!=='${NINEROUTER_VERSION}') process.exit(1); console.log('9router', v)"

# cloudflared baked in, pinned version + sha256 verified per arch.
RUN set -eu; \
    case "${TARGETARCH}" in \
      amd64) CF_SHA256=758796d8fdea3c095a6899865e50a7a80b99d12d63a6e0e881ac14dcb1da51c2 ;; \
      arm64) CF_SHA256=4dcab96c353485a9b7f3919c2762f2875560553469460c821a696b6f16e2d947 ;; \
      *) echo "unsupported arch: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -q --proto '=https' --tlsv1.2 -fsSL --retry 3 -o /usr/local/bin/cloudflared \
      "https://github.com/cloudflare/cloudflared/releases/download/${CLOUDFLARED_VERSION}/cloudflared-linux-${TARGETARCH}"; \
    echo "${CF_SHA256}  /usr/local/bin/cloudflared" | sha256sum -c -; \
    chmod 0755 /usr/local/bin/cloudflared; \
    /usr/local/bin/cloudflared --version | grep -q "version ${CLOUDFLARED_VERSION}"

COPY 9router-egg /usr/local/bin/9router-egg
COPY entrypoint.sh /entrypoint.sh
RUN chmod 0755 /usr/local/bin/9router-egg /entrypoint.sh \
 && groupadd -g 990 container && useradd -u 990 -g container -m -d /home/container -s /bin/bash container \
 && mkdir -p /home/container \
 && chown container:container /home/container

USER container
WORKDIR /home/container
STOPSIGNAL SIGINT

# tini as PID 1 (no -g: signals go to the entrypoint/CLI, which forwards
# SIGTERM to its children itself). Entrypoint follows the yolks pattern:
# expand {{VARIABLE}} placeholders from $STARTUP, then exec.
ENTRYPOINT ["/usr/bin/tini", "--", "/entrypoint.sh"]
