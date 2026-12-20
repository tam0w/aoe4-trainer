#!/bin/bash
# Compress once per engine binary, independently of frequently changing game data.
set -euo pipefail
cd "$(dirname "$0")/.."
engine=dist/web/index.wasm
cache=".tools/brotli/$(sha256sum "$engine" | cut -d' ' -f1).br"
mkdir -p .tools/brotli
if [[ ! -f "$cache" ]] || ! brotli -dc "$cache" | cmp -s - "$engine"; then
    temp=$(mktemp .tools/brotli/build.XXXXXXXX)
    trap 'rm -f "$temp"' EXIT
    nice -n 10 brotli -q 11 -w 24 -c "$engine" > "$temp"
    brotli -dc "$temp" | cmp - "$engine"
    mv "$temp" "$cache"
fi
cp "$cache" "$1/index.wasm.br"
