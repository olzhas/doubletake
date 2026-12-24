#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
app=io.github.omarroth.doubletake
case "${1:-installed}" in
    manifest)
        flatpak-builder --show-manifest "$app.yml" | python3 tests/check-manifest.py
        ;;
    built)
        python3 tests/check-permissions.py < .work/app/metadata
        ;;
    installed)
        permissions=$(flatpak info --user --show-permissions "$app")
        printf '%s\n' "$permissions" | python3 tests/check-permissions.py
        printf '%s\n' "$permissions"
        ;;
    *)
        printf '%s\n' 'Usage: scripts/audit-permissions.sh [manifest|built|installed]' >&2
        exit 2
        ;;
esac
