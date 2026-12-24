#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
project=$PWD
mkdir -p .work
work=$(mktemp -d "$project/.work/go-lock.XXXXXX")
trap 'rm -rf -- "$work"' EXIT

case "${1:-}" in
    '') check=false ;;
    --check) check=true ;;
    *) printf '%s\n' 'Usage: scripts/update-dependencies.sh [--check]' >&2; exit 2 ;;
esac

readarray -t source < <(python3 -c 'import json
app = json.load(open("modules/build-lock.json"))["application"]
print(app["commit"])
print(app["archive_sha256"])')
curl --fail --silent --show-error --location --retry 3 -o "$work/upstream.tar.gz" \
    "https://codeload.github.com/omarroth/doubletake/tar.gz/${source[0]}"
printf '%s  %s\n' "${source[1]}" "$work/upstream.tar.gz" | sha256sum --check --strict

mkdir "$work/src"
tar -xf "$work/upstream.tar.gz" --strip-components=1 -C "$work/src"
patch -d "$work/src" -p1 < patches/0003-go-security-updates.patch
(
    cd "$work/src"
    export GOENV=off GOFLAGS=-modcacherw GOTOOLCHAIN=local GOWORK=off
    export GOPRIVATE= GONOSUMDB=none GONOPROXY=none
    export GOPROXY=https://proxy.golang.org GOSUMDB=sum.golang.org
    export GOPATH="$work/gopath" GOMODCACHE="$work/mod-cache" GOCACHE="$work/go-cache"
    if ! go mod download -json > "$work/modules.json"; then
        python3 -c 'import re, sys
for line in sys.stdin:
    if re.match(r"\s*\"Error\"", line):
        print(line.strip())' < "$work/modules.json" >&2
        exit 1
    fi
    go mod verify
    go mod vendor
)
python3 scripts/write-dependency-lock.py "$work/src" "$work/modules.json" "$work/mod-cache" "$work"
if "$check"; then
    cmp modules/go-sources.json "$work/go-sources.json"
    cmp modules/sbom.spdx.json "$work/sbom.spdx.json"
else
    install -m 644 "$work/go-sources.json" modules/go-sources.json
    install -m 644 "$work/sbom.spdx.json" modules/sbom.spdx.json
fi
