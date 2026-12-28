FROM node:26-slim@sha256:a74d637856659a6f5bb7e8e815a0c9c0be1901711ae0d0279c1e8a53e8d0c27e

RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
  python3 \
  python3-pip \
  python3-venv \
  git \
  curl \
  libexpat1 \
  libzstd1 \
  && apt-get clean \
  && rm -rf /var/lib/apt/lists/*

# Upgrade global npm and patch npm's internal dependencies (tar, brace-expansion, ip-address, undici).
# Stay within the major versions npm is built for: with tar 8, npm and npx fail ("this.dest.on is not a function").
RUN npm install -g --force npm@latest brace-expansion@5 ip-address@10 tar@7 undici@6 \
  && for pkg in brace-expansion ip-address tar undici; do \
       if [ -d "/usr/local/lib/node_modules/$pkg" ]; then \
         cp -rf "/usr/local/lib/node_modules/$pkg" /usr/local/lib/node_modules/npm/node_modules/ \
           && rm -rf "/usr/local/lib/node_modules/$pkg"; \
       fi; \
     done

# Install uv, mcpo gateway, and pinned dependencies
RUN pip3 install --no-cache-dir --break-system-packages \
  uv==0.13.5 \
  mcp==1.30.0 \
  mcpo==0.0.23 \
  certifi==2026.10.19 \
  setuptools==84.2.1

LABEL org.opencontainers.image.title="mcpo" \
      org.opencontainers.image.description="Model Context Protocol gateway & uvx runner bridge" \
      org.opencontainers.image.source="https://github.com/bumuellp/bum-in-a-box" \
      org.opencontainers.image.upstream="https://github.com/open-webui/mcpo" \
      org.opencontainers.image.licenses="MIT"

# Retain upstream license for compliance
RUN mkdir -p /usr/local/share/licenses/mcpo \
  && curl -fsSL https://raw.githubusercontent.com/open-webui/mcpo/main/LICENSE -o /usr/local/share/licenses/mcpo/LICENSE

# Verify CLI binaries execute cleanly
RUN mcpo --help >/dev/null && uv --version >/dev/null

ENV PATH="/usr/local/bin:$PATH"
WORKDIR /app

USER 1000:1000

# Use mcpo from PATH since pip3 install puts it in /usr/local/bin
ENTRYPOINT ["mcpo"]
CMD ["--config", "/app/config.json", "--port", "9000"]
