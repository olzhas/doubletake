#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../.."
commit=$(git rev-parse HEAD)
version=$(git describe --tags --exact-match --match 'v[0-9]*' "$commit" 2>/dev/null || echo devel)

# Keep the manifest and its local sources at the same revision. Only export
# tracked build inputs, excluding the Git database and previous build output.
mkdir -p artifacts
stage=$(mktemp -d artifacts/flatpak-src.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
git archive "$commit:packaging/flatpak" | tar -x -C "$stage"
git archive --prefix=source/ "$commit" cmd internal go.mod go.sum LICENSE COPYING.GPL |
    tar -x -C "$stage"
printf '%s %s\n' "$version" "$commit" > "$stage/source/source-version"

flatpak-builder --user --sandbox --state-dir=artifacts/flatpak-state \
    --force-clean "$@" artifacts/flatpak "$stage/io.github.omarroth.doubletake.yml"
