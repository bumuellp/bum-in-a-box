#!/usr/bin/env bash
# ==============================================================================
# Container Image Smoke Test Runner
# Verifies non-root UID execution, binary presence, basic --version / --help,
# and that the mcpo and openclaw servers really start
# ==============================================================================
set -euo pipefail

IMAGE_NAME="${1:-}"
IMAGE_TAG="${2:-latest}"

if [ -z "$IMAGE_NAME" ]; then
    echo "Usage: $0 <image-name> [image-tag]" >&2
    echo "Available images: lint-tools, llama-proxy, mcpo, openclaw, vibe-trading" >&2
    exit 1
fi

FULL_IMAGE="${IMAGE_TAG}"
# If image tag doesn't contain a colon or slash, format standard GHCR reference
if [[ "$IMAGE_TAG" != *":"* ]]; then
    FULL_IMAGE="ghcr.io/bumuellp/${IMAGE_NAME}:${IMAGE_TAG}"
elif [[ "$IMAGE_TAG" != *"/"* ]]; then
    FULL_IMAGE="ghcr.io/bumuellp/${IMAGE_TAG}"
fi

echo "=== Running Smoke Tests on: ${FULL_IMAGE} (${IMAGE_NAME}) ==="

check_non_root() {
    local img="$1"
    local uid
    uid="$(docker run --rm --entrypoint id "$img" -u)"
    if [ "$uid" -eq 0 ]; then
        echo "❌ SECURITY FAILURE: Image $img runs as root (UID 0)!" >&2
        exit 1
    fi
    echo "✓ Non-root UID verified: UID $uid"
}

run_command_preview() {
    local output
    if ! output="$("$@" 2>&1)"; then
        printf '%s\n' "$output" >&2
        return 1
    fi
    printf '%s\n' "$output" | awk 'NR<=5'
}

# --help also works in images whose server crashes at startup (mcpo and openclaw v1.4.2),
# so start the server and wait for an HTTP answer. Arguments: <url> <docker run arguments...>
check_http() {
    local url="$1" container
    shift
    container="$(docker run -d "$@")"
    for _ in $(seq 1 60); do
        if docker exec "$container" curl -fsS -m 3 -o /dev/null "$url" 2>/dev/null; then
            docker rm -f "$container" >/dev/null
            echo "✓ $url answers"
            return 0
        fi
        [ "$(docker inspect -f '{{.State.Running}}' "$container")" = "true" ] || break
        sleep 2
    done
    echo "❌ $url did not answer. Container log:" >&2
    docker logs --tail 40 "$container" >&2
    docker rm -f "$container" >/dev/null
    return 1
}

case "$IMAGE_NAME" in
lint-tools)
    check_non_root "$FULL_IMAGE"
    echo "Verifying lint-tools toolchain..."
    docker run --rm "$FULL_IMAGE" shfmt --version
    docker run --rm "$FULL_IMAGE" shellcheck --version
    docker run --rm "$FULL_IMAGE" kubeconform -v
    docker run --rm "$FULL_IMAGE" kube-score version
    docker run --rm "$FULL_IMAGE" kustomize version
    docker run --rm "$FULL_IMAGE" trivy --version
    docker run --rm "$FULL_IMAGE" trufflehog --version
    docker run --rm "$FULL_IMAGE" hadolint --version
    docker run --rm "$FULL_IMAGE" yamllint --version
    docker run --rm "$FULL_IMAGE" uv --version
    docker run --rm "$FULL_IMAGE" pre-commit --version
    docker run --rm "$FULL_IMAGE" pytest --version
    docker run --rm "$FULL_IMAGE" cargo --version
    docker run --rm "$FULL_IMAGE" rustc --version
    docker run --rm "$FULL_IMAGE" rustfmt --version
    docker run --rm "$FULL_IMAGE" cargo clippy --version
    echo "✓ All lint-tools binaries verified successfully."
    ;;

llama-proxy)
    check_non_root "$FULL_IMAGE"
    echo "Verifying default llama-swap entrypoint..."
    run_command_preview docker run --rm "$FULL_IMAGE" -h
    echo "Verifying /usr/local/bin/llama-server symlink and PATH resolution..."
    docker run --rm -w /tmp --entrypoint sh "$FULL_IMAGE" -c 'test -L /usr/local/bin/llama-server && [ "$(readlink -f /usr/local/bin/llama-server)" = "/app/llama-server" ] && command -v llama-server'
    run_command_preview docker run --rm -w /tmp -e PATH=/usr/local/bin:/usr/bin:/bin -e GGML_VK_VISIBLE_DEVICES="" --entrypoint /usr/local/bin/llama-server "$FULL_IMAGE" --version
    echo "✓ llama-proxy and llama-server entrypoints verified."
    ;;

mcpo)
    check_non_root "$FULL_IMAGE"
    echo "Verifying mcpo and uv..."
    run_command_preview docker run --rm --entrypoint mcpo "$FULL_IMAGE" --help
    docker run --rm --entrypoint uv "$FULL_IMAGE" --version
    echo "Verifying that mcpo starts a tool server with npx and serves it..."
    check_http http://127.0.0.1:9000/openapi.json "$FULL_IMAGE" --port 9000 -- \
        npx -y @modelcontextprotocol/server-sequential-thinking
    echo "✓ mcpo runtime verified."
    ;;

openclaw)
    check_non_root "$FULL_IMAGE"
    echo "Verifying openclaw CLI..."
    run_command_preview docker run --rm "$FULL_IMAGE" node openclaw.mjs --help
    echo "Verifying that the openclaw gateway starts..."
    check_http http://127.0.0.1:18789/healthz -e OPENCLAW_GATEWAY_TOKEN=smoke-test "$FULL_IMAGE" \
        node openclaw.mjs gateway --allow-unconfigured --port 18789
    echo "Verifying that Chromium starts, also with a volume on the cache directory..."
    docker run --rm --tmpfs /home/node/.cache:mode=1777 --entrypoint sh "$FULL_IMAGE" -c \
        '"$PLAYWRIGHT_BROWSERS_PATH"/chromium-*/chrome-linux64/chrome --headless --no-sandbox --disable-gpu \
        --dump-dom "data:text/html,<p>smoke-test</p>" 2>/dev/null | grep -F "<p>smoke-test</p>"'
    echo "✓ openclaw container verified."
    ;;

vibe-trading)
    check_non_root "$FULL_IMAGE"
    echo "Verifying vibe-trading CLI..."
    run_command_preview docker run --rm "$FULL_IMAGE" vibe-trading --help
    echo "✓ vibe-trading CLI verified."
    ;;

*)
    echo "❌ Error: Unknown image name '$IMAGE_NAME'." >&2
    echo "Known images: lint-tools, llama-proxy, mcpo, openclaw, vibe-trading" >&2
    exit 1
    ;;
esac

echo "🎉 All smoke tests passed for $IMAGE_NAME ($FULL_IMAGE)!"
