#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.10.1
cache="$PWD/build/Sparkle-$version"
if [[ ! -x "$cache/bin/generate_appcast" ]]; then
    mkdir -p build
    stage=$(mktemp -d "$PWD/build/sparkle.XXXXXX")
    trap 'rm -rf "$stage"' EXIT
    curl -fsSL --retry 3 "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-$version.tar.xz" -o "$stage/archive"
    (cd "$stage" && echo '1a856d2a9edb8e628de88121d7be04cf0e2167f8641650b78fca00b14244cf27  archive' | shasum -a 256 -c - >&2)
    mkdir "$stage/sdk"
    tar -xf "$stage/archive" -C "$stage/sdk"
    mv "$stage/sdk" "$cache"
fi
echo "$cache"
