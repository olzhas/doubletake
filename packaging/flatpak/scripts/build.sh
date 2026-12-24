#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
app=io.github.omarroth.doubletake
manifest=$app.yml
lock=modules/build-lock.json
arch=x86_64
work=$PWD/.work

lock_value() {
    python3 -c 'import json, sys
value = json.load(open(sys.argv[1]))
for key in sys.argv[2:]:
    value = value[key]
print(value)' "$lock" "$@"
}

export FLATPAK_USER_DIR=${DOUBLETAKE_BUILD_FLATPAK_DIR:-$work/flatpak}
refs=$(python3 -c 'import json, sys
for ref, commit in json.load(open(sys.argv[1]))["flathub"]["refs"].items():
    print(ref, commit)' "$lock")

verify_ref() {
    local ref=$1 pinned=$2 installed
    installed=$(flatpak info --user --show-commit "$ref" 2>/dev/null || true)
    if [[ "$installed" != "$pinned" ]]; then
        printf '%s\n' "Expected $ref at $pinned. Run make deps." >&2
        return 1
    fi
}

case "${1:-build}" in
    deps)
        flatpak remote-add --user --if-not-exists flathub "$(lock_value flathub remote)"
        while read -r ref pinned; do
            installed=$(flatpak info --user --show-commit "$ref" 2>/dev/null || true)
            if [[ -z "$installed" ]]; then
                flatpak install --user --noninteractive --assumeyes --no-related flathub "$ref"
                installed=$(flatpak info --user --show-commit "$ref")
            fi
            if [[ "$installed" != "$pinned" ]]; then
                flatpak update --user --noninteractive --assumeyes --no-related --commit="$pinned" "$ref"
            fi
            verify_ref "$ref" "$pinned"
        done <<< "$refs"
        ;;
    audit)
        scripts/audit-permissions.sh manifest
        appstreamcli validate --no-net "$app.metainfo.xml"
        ;;
    build)
        if [[ $(flatpak --default-arch) != "$arch" ]]; then
            printf '%s\n' "This package supports x86_64." >&2
            exit 1
        fi
        while read -r ref pinned; do
            verify_ref "$ref" "$pinned"
        done <<< "$refs"
        "$0" audit
        mkdir -p "$work"
        common=(--arch="$arch" --user --force-clean --sandbox --disable-rofiles-fuse
                --disable-updates --state-dir="$work/builder")
        flatpak-builder "${common[@]}" --download-only "$work/app" "$manifest"
        epoch=$(lock_value application source_date_epoch)
        flatpak-builder "${common[@]}" --disable-download \
            --default-branch=stable --override-source-date-epoch="$epoch" \
            "$work/app" "$manifest"
        scripts/audit-permissions.sh built

        # A fresh repository has no prior commit to change the new commit ID.
        timestamp=$(date -u -d "@$epoch" +%Y-%m-%dT%H:%M:%SZ)
        export_dir=$(mktemp -d "$work/export.XXXXXXXX")
        if ! flatpak build-export --arch="$arch" --update-appstream --timestamp="$timestamp" \
            "$export_dir" "$work/app" stable; then
            rm -rf -- "$export_dir"
            exit 1
        fi
        ln -s "$(basename "$export_dir")" "$export_dir/next"
        mv -Tf -- "$export_dir/next" "$work/repo"
        ;;
    bundle)
        mkdir -p dist
        flatpak build-bundle --arch="$arch" --runtime-repo="$(lock_value flathub remote)" \
            "$work/repo" dist/doubletake.flatpak "$app" stable
        install -m 644 modules/sbom.spdx.json dist/sbom.spdx.json
        (cd dist && sha256sum doubletake.flatpak sbom.spdx.json > SHA256SUMS)
        ;;
    test)
        flatpak remote-add --user --if-not-exists --no-gpg-verify doubletake-test "$work/repo"
        dbus-run-session -- flatpak install --user --noninteractive --assumeyes \
            --reinstall --no-deps --no-related doubletake-test "$app"
        scripts/audit-permissions.sh installed
        dbus-run-session -- tests/sandbox.sh
        ;;
    *)
        printf '%s\n' 'Usage: scripts/build.sh [deps|audit|build|bundle|test]' >&2
        exit 2
        ;;
esac
