# Doubletake Flatpak

This experimental x86_64 Linux package builds Doubletake v0.7.0 for
foreground, video-only mirroring on Wayland. It uses PipeWire and the
ScreenCast portal to ask for a monitor or window each session. The only
extra permission is network access for discovery and streaming.

## Build and install

Install Flatpak and flatpak-builder, then configure Flathub as a per-user
remote. Run these commands from the repository root.

```sh
flatpak install --user flathub org.freedesktop.Platform.codecs-extra//26.08-extra
flatpak-builder --user --install-deps-from=flathub --sandbox --install \
  --state-dir=artifacts/flatpak-state --force-clean artifacts/flatpak \
  packaging/flatpak/io.github.omarroth.doubletake.yml
```

The builder downloads the pinned source archive and Go dependencies, then
runs the build and sender tests offline with the Freedesktop 26.08 SDK.
The codec extension provides the default software H.264 encoder.

## Mirror a screen

```sh
flatpak run io.github.omarroth.doubletake -help
flatpak run io.github.omarroth.doubletake -target RECEIVER_IP
```

Omit `-target` to discover receivers. Enter the pairing code when prompted
and press Ctrl+C to stop. Pairing keys stay in the app's config directory.
Real receiver compatibility is unverified.
