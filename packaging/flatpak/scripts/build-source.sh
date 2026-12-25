#!/usr/bin/env bash
set -euo pipefail

version=v0.7.0
commit=3c768321b21e56b6a2581a498f1be56a98670e4d

check_modules() {
    sha256sum --check --strict <<'SUMS'
2ea375df964a1226003524cbc83272149d37076fd105a7cd87d6ad22a640f4b8  go.mod
991e586036b7416bfea7ca044ab94239a1e02b79627b73ac8e90c7746f176fe9  go.sum
SUMS
}

check_modules

# Only the digest-checked local proxy is available to module resolution.
export GOMODCACHE="$PWD/.go-module-cache"
export GOCACHE="$PWD/.go-build-cache"
proxy="file://$PWD/go-proxy"
GOPROXY="$proxy" GOFLAGS=-modcacherw go mod download
GOPROXY="$proxy" GOFLAGS= go mod verify
GOPROXY="$proxy" GOFLAGS= go mod vendor
check_modules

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
