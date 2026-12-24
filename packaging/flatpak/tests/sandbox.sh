#!/usr/bin/env bash
set -euo pipefail

app_id=io.github.omarroth.doubletake
installation=${FLATPAK_USER_DIR:-${XDG_DATA_HOME:-"$HOME/.local/share"}/flatpak}
if [[ $installation != /* ]]; then
    installation="$PWD/$installation"
fi
export FLATPAK_USER_DIR=$installation

# Display the context without printing unrelated override environment values.
flatpak info --user --show-permissions "$app_id" |
    awk '/^\[/ { context = ($0 == "[Context]") } context { print }'

umask 077
fixture_dir=$(mktemp -d "${TMPDIR:-/tmp}/dt.XXXXXXXX")
trap 'rm -rf -- "$fixture_dir"' EXIT

# Put every credential and socket fixture under disposable directories.
export HOME="$fixture_dir/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_RUNTIME_DIR="$fixture_dir/run"
mkdir -p -- "$HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_RUNTIME_DIR"
printf '%s\n' 'XDG_DOCUMENTS_DIR="$HOME/Documents"' 'XDG_DOWNLOAD_DIR="$HOME/Downloads"' \
    > "$XDG_CONFIG_HOME/user-dirs.dirs"

files=(
    "$HOME/.ssh/config"
    "$HOME/.ssh/id_ed25519"
    "$HOME/.gnupg/private-keys-v1.d/dummy.key"
    "$HOME/.git-credentials"
    "$XDG_CONFIG_HOME/git/credentials"
    "$HOME/.aws/credentials"
    "$XDG_CONFIG_HOME/gcloud/application_default_credentials.json"
    "$HOME/.azure/accessTokens.json"
    "$HOME/.kube/config"
    "$XDG_CONFIG_HOME/chromium/Default/Login Data"
    "$HOME/.mozilla/firefox/test.default/logins.json"
    "$HOME/Documents/private.txt"
    "$HOME/Downloads/private.txt"
    "$HOME/repositories/private/.git/config"
    "$XDG_CONFIG_HOME/doubletake/credentials.json"
)
for file in "${files[@]}"; do
    mkdir -p -- "$(dirname -- "$file")"
    printf 'Synthetic test fixture\n' > "$file"
done

export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent"
export WAYLAND_DISPLAY=wayland-dt-test
export PULSE_SERVER="unix:$XDG_RUNTIME_DIR/pulse/native"
sockets=(
    "$SSH_AUTH_SOCK"
    "$XDG_RUNTIME_DIR/gnupg/S.gpg-agent"
    "$XDG_RUNTIME_DIR/docker.sock"
    "$XDG_RUNTIME_DIR/podman/podman.sock"
    "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
    "$XDG_RUNTIME_DIR/pipewire-0"
    "$XDG_RUNTIME_DIR/pulse/native"
)
python3 - "${sockets[@]}" <<'PY'
import pathlib
import socket
import sys

for name in sys.argv[1:]:
    path = pathlib.Path(name)
    path.parent.mkdir(parents=True, exist_ok=True)
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as fixture:
        fixture.bind(str(path))
PY

for fixture in "${sockets[@]}"; do
    [[ -S $fixture ]]
done

app_instances() {
    flatpak ps --columns=application:f |
        awk -v app_id="$app_id" '$1 == app_id { print }'
}

instances=$(app_instances)
if [[ -n $instances ]]; then
    printf 'The test runtime directory already has a Doubletake instance.\n' >&2
    exit 1
fi

timeout 30s flatpak run --user --command=sh "$app_id" -s -- \
    "$app_id" "$HOME" "$XDG_RUNTIME_DIR" "${files[@]}" "${sockets[@]}" <<'SH'
set -eu
app_id=$1
fixture_home=$2
fixture_run=$3
shift 3

test -f /.flatpak-info
test "$HOME" = "$fixture_home"

for fixture do
    if [ -e "$fixture" ] || [ -L "$fixture" ]; then
        printf 'Unexpected access to synthetic host fixture %s\n' "$fixture" >&2
        exit 1
    fi
done

# Flatpak can remap socket paths inside the sandbox.
for name in ssh-agent gnupg/S.gpg-agent docker.sock podman/podman.sock \
    wayland-dt-test pipewire-0 pulse/native; do
    if [ -S "$XDG_RUNTIME_DIR/$name" ] || [ -S "$fixture_run/$name" ]; then
        printf 'Unexpected access to runtime socket %s\n' "$name" >&2
        exit 1
    fi
done
for socket in /tmp/.X11-unix/X* /run/docker.sock /run/podman/podman.sock \
    /run/flatpak/ssh-auth /run/flatpak/gpg-agent /run/flatpak/pulse/native \
    "${SSH_AUTH_SOCK:-}"; do
    if [ -S "$socket" ]; then
        printf 'Unexpected access to host socket %s\n' "$socket" >&2
        exit 1
    fi
done

if [ "$XDG_CONFIG_HOME" != "$HOME/.var/app/$app_id/config" ]; then
    printf 'Unexpected application configuration directory %s\n' "$XDG_CONFIG_HOME" >&2
    exit 1
fi
umask 077
mkdir -p -- "$XDG_CONFIG_HOME/doubletake"
printf '%s\n' 'synthetic pairing marker' > "$XDG_CONFIG_HOME/doubletake/credentials.json"

# Run a copy of the installed launcher with only its final executable changed.
mkdir -p -- "$XDG_CACHE_HOME"
probe=$(mktemp "$XDG_CACHE_HOME/launcher-probe.XXXXXXXX")
trap 'rm -f -- "$probe"' EXIT
sed 's%^[[:blank:]]*/app/libexec/doubletake/doubletake %    /usr/bin/sh %' \
    /app/bin/doubletake > "$probe"
grep -Fq '/usr/bin/sh "$@"' "$probe"
DOUBLETAKE_TEST_HOST_SECRET=synthetic DOUBLETAKE_CODE=synthetic sh "$probe" -c '
    test -z "${DOUBLETAKE_TEST_HOST_SECRET+x}" &&
    test -z "${DOUBLETAKE_CODE+x}" &&
    test -n "$XDG_CONFIG_HOME"
'
printf 'Sandbox file, socket, storage, and launcher environment checks passed.\n'
SH

app_creds="$HOME/.var/app/$app_id/config/doubletake/credentials.json"
[[ $(<"$app_creds") == 'synthetic pairing marker' ]]
[[ $(stat -c '%a' "$app_creds") == 600 ]]
[[ $(<"$XDG_CONFIG_HOME/doubletake/credentials.json") == 'Synthetic test fixture' ]]

run_app() {
    timeout 30s flatpak run --user "$app_id" "$@"
}

help=$(run_app -help 2>&1)
grep -Fq 'Usage: doubletake' <<<"$help"
grep -Fq -- '-target' <<<"$help"
grep -Fq -- 'Disable audio streaming (required in this Flatpak) (default true)' <<<"$help"
version=$(run_app -version)
grep -Eq '^doubletake v?[0-9]+\.[0-9]+\.[0-9]+' <<<"$version"

for plugin in pipewiresrc x264enc h264parse appsink; do
    timeout 30s flatpak run --user --command=gst-inspect-1.0 "$app_id" "$plugin" > /dev/null
done
printf 'Required GStreamer elements are available in the sandbox.\n'

expect_rejection() {
    local message=$1 output
    shift
    local -a receiver=()
    if [[ $1 != ctl ]]; then
        receiver=(-target 127.0.0.1 -port 1)
    fi
    if output=$(run_app "${receiver[@]}" "$@" 2>&1); then
        printf 'Doubletake accepted a disabled option %s\n' "$1" >&2
        exit 1
    fi
    if ! grep -Fq -- "$message" <<<"$output"; then
        printf 'Doubletake did not reject %s with the expected error\n' "$1" >&2
        exit 1
    fi
}

expect_rejection 'audio is unavailable in this Flatpak' -no-audio=false
expect_rejection 'daemon control is unavailable in this Flatpak' ctl status
for option in -daemonize -debug -no-video -audio-source=output -cred-backend=keyring \
    -creds=alternate.json -code=synthetic -socket=alternate.sock -video-source=unused \
    -x11-window-id=1 -x11-window-name=synthetic; do
    expect_rejection "${option%%=*} is unavailable in this Flatpak" "$option"
done
expect_rejection 'unexpected positional arguments' unsupported

if output=$(timeout 30s flatpak run --user --unshare=network "$app_id" \
    -target 192.0.2.1 -no-audio 2>&1); then
    printf 'The video sender connected with network sharing disabled.\n' >&2
    exit 1
fi
grep -Fq 'connect failed:' <<<"$output"

for ((attempt = 0; attempt < 30; attempt++)); do
    instances=$(app_instances)
    if [[ -z $instances ]]; then
        printf 'CLI help, version, option rejection, connection error, and shutdown checks passed.\n'
        exit 0
    fi
    sleep 0.1
done

printf 'A Doubletake sandbox survived the CLI tests.\n' >&2
exit 1
