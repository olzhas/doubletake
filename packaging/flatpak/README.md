# Doubletake Flatpak

This experimental x86_64 Linux package builds the current Git commit for
foreground, video-only mirroring on Wayland. It uses PipeWire and the
ScreenCast portal to ask for a monitor or window each session. The only
extra permission is network access for discovery and streaming.

## Test a GitHub Actions build

Open the **Flatpak** workflow run for the commit you want to test. Download
`doubletake.flatpak` under **Artifacts** and run these commands in the
download directory. Flatpak can fetch the runtime from Flathub.

```sh
flatpak install --user ./doubletake.flatpak
flatpak run io.github.omarroth.doubletake -version
```

You can check the version and help from X11. Use a Wayland session with
PipeWire and a ScreenCast portal for mirroring.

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

## Mirror a screen

```sh
flatpak run io.github.omarroth.doubletake -help
flatpak run io.github.omarroth.doubletake -target RECEIVER_IP
```

Omit `-target` to discover receivers. Enter the pairing code when prompted
and press Ctrl+C to stop. Pairing keys stay in the app's config directory.
Real receiver compatibility is unverified.
