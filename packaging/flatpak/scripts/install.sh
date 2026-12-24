#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
(cd dist && sha256sum --check --strict SHA256SUMS)
exec flatpak install --user ./dist/doubletake.flatpak
