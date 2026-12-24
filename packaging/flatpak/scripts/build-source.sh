#!/usr/bin/env bash
set -euo pipefail

lock_value() {
    python3 -c 'import json, sys
value = json.load(open("build-lock.json"))
for key in sys.argv[1:]:
    value = value[key]
print(value)' "$@"
}

version=$(lock_value application version)
commit=$(lock_value application commit)
expected_toolchain=$(lock_value go toolchain)
[[ $(go env GOVERSION) == "$expected_toolchain" ]]
printf '%s  %s\n' "$(lock_value go go.mod)" go.mod "$(lock_value go go.sum)" go.sum |
    sha256sum --check --strict

# Only the digest-checked local proxy is available to module resolution.
export GOMODCACHE="$PWD/.go-module-cache"
export GOCACHE="$PWD/.go-build-cache"
proxy="file://$PWD/go-proxy"
GOPROXY="$proxy" GOFLAGS=-modcacherw go mod download
GOPROXY="$proxy" GOFLAGS= go mod verify
GOPROXY="$proxy" GOFLAGS= go mod vendor
printf '%s  %s\n' "$(lock_value go go.mod)" go.mod "$(lock_value go go.sum)" go.sum |
    sha256sum --check --strict

go vet ./...
# Test the sender and its transport. The diagnostic receiver and daemon are
# outside this package. Their A/V integration tests depend on timed playback.
go test -timeout=5m -skip '^TestReceiverHeadlessPlaybackProfiles$' ./cmd/doubletake ./internal/airplay
go build -ldflags="-s -w -X doubletake/internal/version.Version=$version -X doubletake/internal/version.Commit=$commit" \
    -o doubletake-bin ./cmd/doubletake

install -Dm755 doubletake-bin /app/libexec/doubletake/doubletake
install -Dm755 doubletake /app/bin/doubletake
install -Dm644 io.github.omarroth.doubletake.metainfo.xml \
    /app/share/metainfo/io.github.omarroth.doubletake.metainfo.xml
install -Dm644 LICENSE /app/share/licenses/doubletake/LICENSE
install -Dm644 COPYING.GPL /app/share/licenses/doubletake/COPYING.GPL

# Include notices for statically linked Go components.
while IFS= read -r -d '' notice; do
    install -Dm644 "$notice" "/app/share/licenses/doubletake/${notice#vendor/}"
done < <(find vendor -type f \( -iname 'license*' -o -iname 'copying*' -o -name NOTICE -o -name PATENTS \) -print0)
