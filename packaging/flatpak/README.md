# Doubletake Flatpak

This package builds [Doubletake v0.7.0](https://github.com/omarroth/doubletake/releases/tag/v0.7.0)
from source for x86_64 Linux. Use it from a terminal in a GNOME Wayland
session with PipeWire and the ScreenCast portal. The application ID
`io.github.omarroth.doubletake` is provisional.

The default is foreground, video-only mirroring at a target of
1280×720 and 30 FPS with a software H.264 encoder. Select a monitor
or window in the desktop dialog each time you start capture. The
package keeps pairing keys in its own config directory.

**Receiver compatibility requires testing.** The Crestron AM-101 with
firmware 2.8.0.32, Apple TV, and UxPlay still need the checks in the
[compatibility procedure](docs/compatibility.md). Upstream advises
against using Doubletake on a security-sensitive system. Read the
[threat model](docs/threat-model.md) before mirroring sensitive work.

## Install and run

Install Flatpak for your Linux distribution. Check the bundle against
the supplied checksums. The bundle points to Flathub for the supported
runtime. The codec extension is also available from that remote.

```sh
flatpak install --user ./doubletake.flatpak
flatpak run io.github.omarroth.doubletake -help
flatpak run io.github.omarroth.doubletake -version
flatpak info --show-permissions io.github.omarroth.doubletake
```

Run this command with the receiver IP. Add `-port PORT` if the receiver
uses a port other than 7000. Enter the pairing code in the prompt if the
receiver requests it. Press Ctrl+C to stop a session.

```sh
flatpak run io.github.omarroth.doubletake -target RECEIVER_IP -no-audio
```

Omit `-target` to select a receiver from multicast DNS discovery. Use
`-pair` when you need to pair again. The only default permission is
`--share=network`. This permission allows the application to contact
hosts other than the selected receiver. See [permissions](docs/permissions.md)
for the desktop portal, data paths, network limits, and GPU test options.

## Build from source

Use an isolated x86_64 Linux environment with Flatpak, flatpak-builder,
AppStream CLI, Python 3, and make. The commands use the task user's
permissions. See [development](docs/development.md) for tool versions
and the build, test, and update procedures.

```sh
make deps
make build
make test
make bundle
make install
```

Find the bundle, its SHA-256 digest, and the SPDX inventory in `dist/`.
The build downloads pinned sources before it begins offline compilation.
The [upstream assessment](docs/upstream-assessment.md) and
[security review](docs/security-review.md) describe the source and
the downstream changes.

## License

The packaging is available under LGPL-3.0-or-later. See [LICENSE](LICENSE)
and [COPYING.GPL](COPYING.GPL). The bundle includes upstream and vendored
Go license notices. The [distribution notes](docs/development.md#distribution)
describe the source and codec obligations before redistribution.
