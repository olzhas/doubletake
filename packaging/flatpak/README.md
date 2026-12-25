# Doubletake Flatpak

This experimental x86_64 Linux package builds the current Git commit for
foreground, video-only mirroring on Wayland and X11. By default it requests
only network access for discovery and streaming.

## Test a GitHub Actions build

Open the **Flatpak** workflow run for the commit you want to test. Download
`doubletake.flatpak` under **Artifacts** and run these commands in the
download directory. Flatpak can fetch the runtime from Flathub.

```sh
flatpak install --user ./doubletake.flatpak
flatpak run io.github.omarroth.doubletake -version
```

## X11

Grant X11 access for one run with `--socket=x11`. This gives the app access
to the X display without a desktop chooser. Doubletake tries to capture
the primary monitor. If it cannot determine the monitor geometry, it can
capture the entire X screen across multiple monitors.

The first command tests capture and encoding locally, then exits without
connecting to a receiver. The second starts mirroring.

```sh
flatpak run --socket=x11 io.github.omarroth.doubletake -check-capture
flatpak run --socket=x11 io.github.omarroth.doubletake -target RECEIVER_IP
```

## Wayland

Select a monitor or window in the ScreenCast portal dialog each session.
This requires PipeWire and a working portal backend.

```sh
flatpak run io.github.omarroth.doubletake -check-capture
flatpak run io.github.omarroth.doubletake -target RECEIVER_IP
```

On either desktop, omit `-target` to discover receivers. Enter the pairing
code when prompted and press Ctrl+C to stop. Pairing keys stay in the
app's config directory. Real receiver compatibility is unverified.

## Build from source

Install Flatpak and flatpak-builder, then configure Flathub as a per-user
remote. Run these commands from the repository root.

```sh
flatpak install --user flathub org.freedesktop.Platform.codecs-extra//26.08-extra
packaging/flatpak/build.sh --install-deps-from=flathub --install
```

The script stages the committed sources and manifest from `HEAD` under
`artifacts/`. Commit local changes before building. Flatpak Builder downloads
the pinned Go modules and runs the build and sender tests offline with the
Freedesktop 26.08 SDK. The `flatpak` build tag enables the video-only CLI.
The codec extension provides the default software H.264 encoder.
