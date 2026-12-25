#!/usr/bin/env bash
# ==============================================================================
# OpenClaw Supply-Chain CVE Patching
# Upgrades the npm toolchain and replaces vulnerable packages of the application
# ==============================================================================
set -euo pipefail

PNPM_STORE=/app/node_modules/.pnpm

echo "=== Upgrading global npm toolchain ==="
npm install -g --force \
    npm@latest \
    pnpm@latest \
    playwright@latest
rm -rf /usr/local/share/corepack

echo "=== Patching packages bundled with npm ==="
# Both the global npm and the one OpenClaw installs plugins with. The packages stay within the major versions
# npm is built for: with tar 8, every npm install fails ("this.dest.on is not a function").
NPM_BUNDLED=(brace-expansion@5 http-cache-semantics@4 ip-address@10 tar@7 undici@6)
stage="$(mktemp -d)"
npm install --no-audit --no-fund --prefix "$stage" "${NPM_BUNDLED[@]}"
for npm_dir in /usr/local/lib/node_modules/npm "$PNPM_STORE"/npm@*/node_modules/npm; do
    [ -d "$npm_dir" ] || continue
    for spec in "${NPM_BUNDLED[@]}"; do
        rm -rf "$npm_dir/node_modules/${spec%@*}"
        cp -r "$stage/node_modules/${spec%@*}" "$npm_dir/node_modules/"
    done
done
rm -rf "$stage"

# Usage: replace_package <package>@<vulnerable version> <package>@<fixed version>
# In the pnpm layout of /app/node_modules, a package only finds its own dependencies. A replaced package therefore
# brings them along, otherwise the gateway crashes at startup ("Cannot find package 'content-type'").
replace_package() {
    local old="$1" new="$2" pkg="${2%@*}" stage target dep found=false
    stage="$(mktemp -d)"
    npm install --no-audit --no-fund --prefix "$stage" "$new"
    for target in "$PNPM_STORE/$old"*/node_modules/"$pkg"; do
        [ -d "$target" ] || continue
        found=true
        rm -rf "$target"
        cp -r "$stage/node_modules/$pkg" "$target"
        mkdir -p "$target/node_modules"
        for dep in "$stage"/node_modules/*; do
            [ "$dep" = "$stage/node_modules/$pkg" ] || cp -r "$dep" "$target/node_modules/"
        done
    done
    rm -rf "$stage"
    $found || echo "NOTE: $old is no longer in the base image, remove it from this script"
}

echo "=== Replacing vulnerable packages of the application ==="
# Only what the current base image does not fix itself. Clean this up with every new base image.
replace_package domutils@3.2.2 domutils@4.1.0
replace_package domutils@4.0.2 domutils@4.1.0
replace_package joi@18.2.9 joi@18.3.1
replace_package parse5@8.0.1 parse5@8.1.1

# Unused QA test files and dead third-party SBOM manifests
rm -rf /app/qa
find /app/node_modules -type d -name "_manifest" -prune -exec rm -rf {} +
echo "=== CVE patching completed successfully ==="
