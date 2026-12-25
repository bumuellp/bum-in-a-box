# Stage 1: Build llama-swap binary with the official Go toolchain
FROM debian:bookworm-slim@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc AS go-builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    ca-certificates \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

COPY --from=golang:1.27.5@sha256:3e9fdd830830e9c6005d172aefd8a14aa1fd193c9975c6cb244b7810173f6d1a /usr/local/go /usr/local/go

ENV PATH="/usr/local/go/bin:${PATH}"
ENV GOTOOLCHAIN=auto

WORKDIR /src
ARG LLAMA_SWAP_REPO=https://github.com/mostlygeek/llama-swap.git
ARG LLAMA_SWAP_REF=main
ARG CACHEBUST=20261225
# renovate: datasource=go depName=golang.org/x/net
ARG GOLANG_X_NET_VERSION=v0.65.0
# renovate: datasource=go depName=github.com/klauspost/compress
ARG COMPRESS_VERSION=v1.20.2
RUN /usr/local/go/bin/go version \
    && git clone --depth 1 ${LLAMA_SWAP_REPO} . && git checkout ${LLAMA_SWAP_REF} \
    && go get "golang.org/x/net@${GOLANG_X_NET_VERSION}" "github.com/klauspost/compress@${COMPRESS_VERSION}" \
    && go mod tidy \
    && mkdir -p /build/licenses/llama-swap \
    && cp LICENSE* /build/licenses/llama-swap/ 2>/dev/null || true \
    && CGO_ENABLED=0 go build -ldflags="-s -w" -o /build/llama-swap . \
    && /usr/local/go/bin/go version -m /build/llama-swap

# Stage 2: Official GGML Vulkan runtime (native glibc, OpenSSL 3.3, and Vulkan drivers)
FROM ghcr.io/ggml-org/llama.cpp:server-vulkan@sha256:b5f99c093094d54c51e5bb9d79a87f7da28ca7021a7995ce62f769d7e47cc4b9

LABEL org.opencontainers.image.title="llama-proxy" \
      org.opencontainers.image.description="llama-swap proxy with native Vulkan llama-server" \
      org.opencontainers.image.source="https://github.com/bumuellp/bum-in-a-box" \
      org.opencontainers.image.upstream="https://github.com/mostlygeek/llama-swap"

USER 0:0

# Upgrade system packages to patch upstream OpenSSL vulnerabilities (CVE-2026-84782)
RUN apt-get update && apt-get upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Remove unused pebble binary (Go stdlib CVEs), symlink llama-server, and register /app with ldconfig
RUN rm -f /usr/bin/pebble \
    && test -x /app/llama-server \
    && ln -sf /app/llama-server /usr/local/bin/llama-server \
    && echo "/app" > /etc/ld.so.conf.d/llama-server.conf \
    && ldconfig

# Copy static llama-swap binary and license from Go builder stage
COPY --from=go-builder /build/llama-swap /usr/local/bin/llama-swap
COPY --from=go-builder /build/licenses/ /usr/local/share/licenses/

ENV PATH="${PATH}:/app"

EXPOSE 5002
ENTRYPOINT ["/usr/local/bin/llama-swap"]

USER 1000:1000
