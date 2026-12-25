FROM ghcr.io/openclaw/openclaw:2026.12.20@sha256:d6eae95692e01023b55f08c3e2ef50f3cb57162428fa0bb013a310a98e026284

LABEL org.opencontainers.image.title="openclaw" \
      org.opencontainers.image.description="Hardened autonomous web browsing and agent execution stack" \
      org.opencontainers.image.source="https://github.com/bumuellp/bum-in-a-box" \
      org.opencontainers.image.upstream="https://github.com/openclaw/openclaw" \
      org.opencontainers.image.licenses="MIT"

# Switch to root for system package management and hardening
USER 0:0

# Install system dependencies and clean up package manager caches
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
    cargo \
    curl \
    lsof \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Retain upstream license for compliance
RUN mkdir -p /usr/local/share/licenses/openclaw \
    && curl -fsSL https://raw.githubusercontent.com/openclaw/openclaw/main/LICENSE -o /usr/local/share/licenses/openclaw/LICENSE

# Execute supply-chain CVE remediation and toolchain upgrades
COPY patch-cves.sh /tmp/patch-cves.sh
RUN chmod +x /tmp/patch-cves.sh \
    && /tmp/patch-cves.sh \
    && rm -f /tmp/patch-cves.sh

# Not in /home/node/.cache like upstream: a volume mounted there would hide the browser,
# and OpenClaw does not start when root owns that directory
ENV PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright

# Install Playwright browser dependencies and clean up apt lists
RUN (npx --yes playwright install --with-deps chromium || (sleep 2 && npx --yes playwright install chromium)) \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Switch back to unprivileged OpenClaw user
USER 1000:1000
