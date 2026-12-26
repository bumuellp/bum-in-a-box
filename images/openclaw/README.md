# `openclaw`

Hardened, autonomous web browsing and automation container built on `openclaw/openclaw` with pre-installed Playwright Chromium headless drivers, Rust Cargo toolchain, and upgraded npm dependency trees to maintain zero CVEs.

---

## 🛠 Features
- **Headless Browser Automation**: Pre-compiled Playwright with Chromium browser binaries and required OS dependencies.
- **Supply Chain Hardening**: Replaces Node packages with known vulnerabilities that the upstream image does not fix itself ([`patch-cves.sh`](patch-cves.sh)).
- **Unprivileged Runtime**: Runs strictly as UID `1000:1000`.

---

## 🚀 Usage

### Docker Run
```bash
docker run -d \
  --name openclaw \
  -p 127.0.0.1:18789:18789 \
  -e OPENCLAW_GATEWAY_TOKEN="<your token>" \
  -v openclaw_data:/home/node/.openclaw \
  ghcr.io/bumuellp/openclaw:latest \
  node openclaw.mjs gateway --allow-unconfigured
```

### Docker Compose
```yaml
services:
  openclaw:
    image: ghcr.io/bumuellp/openclaw:latest
    container_name: openclaw
    restart: unless-stopped
    command: node openclaw.mjs gateway --allow-unconfigured
    environment:
      OPENCLAW_GATEWAY_TOKEN: "<your token>"
    ports:
      - "127.0.0.1:18789:18789"
    volumes:
      - openclaw_data:/home/node/.openclaw

volumes:
  openclaw_data:
```

`--allow-unconfigured` starts the gateway without an `openclaw.json`. Leave it out once the file contains `gateway.mode`.

Newer OpenClaw versions migrate the data at the first start, and older versions cannot open it afterwards. Back up the volume before every update.

---

## ⚙️ Specifications
- **Exposed Port**: `18789`.
- **Data Directory**: `/home/node/.openclaw`.
- **Browser Path**: `/opt/ms-playwright` (`PLAYWRIGHT_BROWSERS_PATH`), so a volume on `/home/node/.cache` does not hide it.
- **Runtime User**: `1000:1000` (non-root).
- **Installed Engines**: Node.js, pnpm, Playwright + Chromium.
