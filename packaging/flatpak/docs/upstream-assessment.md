# Upstream assessment

A foreground, video-only Flatpak is feasible from Doubletake v0.7.0. The Linux
sender already uses the ScreenCast portal and the PipeWire descriptor that the
portal returns. The upstream defaults enable desktop audio and request a
reusable capture grant. A package that asks for consent on each run must
change those defaults. End-to-end capture and receiver compatibility require
separate tests. The upstream author warns against using the project in
production or security-sensitive environments. See [security review](security-review.md).
[Upstream README](https://github.com/omarroth/doubletake/blob/v0.7.0/README.md#disclaimer-and-license)

## Source and licence

| Item | Value |
| --- | --- |
| Latest stable release checked on 2026-12-24 | `v0.7.0`, published 2026-11-27 |
| Annotated tag object | `c19cd8a2160faee36075ce4420687d0c832eff97` |
| Release commit | `3c768321b21e56b6a2581a498f1be56a98670e4d` |
| Default `main` head at review | Same as release commit |
| Project licence | `LGPL-3.0-or-later`, with incorporated GPLv3 terms |

The Git tag and commit are unsigned. The upstream release workflow publishes
`SHA256SUMS` for its binary archives. The package can pin a source archive
hash and retain the commit ID for review. These provide an integrity check
against the selected source. [Release](https://github.com/omarroth/doubletake/releases/tag/v0.7.0) ·
[Commit](https://github.com/omarroth/doubletake/commit/3c768321b21e56b6a2581a498f1be56a98670e4d) ·
[Release workflow](https://github.com/omarroth/doubletake/blob/v0.7.0/.github/workflows/ci.yml#L395-L496)

Keep `LICENSE`, `COPYING.GPL` and all applicable dependency notices with a
redistributed build. Provide the corresponding source, including downstream
changes and build instructions, through an applicable licence distribution
method. Check codec redistribution separately. Releases through v0.3.2 used
`GPL-3.0-or-later`. [Licence declaration](https://github.com/omarroth/doubletake/blob/v0.7.0/README.md#disclaimer-and-license) ·
[LGPL terms](https://github.com/omarroth/doubletake/blob/v0.7.0/LICENSE) ·
[GPL terms](https://github.com/omarroth/doubletake/blob/v0.7.0/COPYING.GPL)

## Build and media dependencies

| Component | Finding |
| --- | --- |
| Build entry point | `make doubletake` builds `./cmd/doubletake`. The version and commit can be set through the Go linker. `make test` tests the linked backend. `make test-go` disables CGO. |
| Go | `go.mod` requires Go 1.25.0 or later. It pins the dependencies with `go.sum` and replaces `github.com/grandcat/zeroconf` with the pinned `github.com/jclab-joseph/zeroconf` fork. |
| Native toolchain | Linux screen capture requires `CGO_ENABLED=1`, a C compiler, `pkg-config` and the SDK's `gstreamer-1.0`, `gstreamer-app-1.0` and `gstreamer-video-1.0` development libraries. Upstream documents GStreamer 1.16 as its minimum. |
| Build profiles | Upstream Linux release builds target x86-64 and arm64. `make doubletake-native` uses `no_gstreamer` for a native macOS and Windows sender or a Linux audio-only sender. The Linux screen-sharing package needs the linked build. |
| FDK-AAC | Linux `make` selects `fdk_aac` by default. `make BUILD_TAGS=` or a direct CGO build with no tags uses the stub. This keeps GStreamer and the built-in ALAC encoder. AAC-ELD requires the optional FDK-AAC headers at build time and the shared library at runtime. |
| Install | Upstream `make install-prebuilt` installs the sender, manual, Bash completion, licences and a systemd user unit. Installing only the selected files in `/app` permits a foreground package. |

[Go module](https://github.com/omarroth/doubletake/blob/v0.7.0/go.mod) ·
[Makefile](https://github.com/omarroth/doubletake/blob/v0.7.0/Makefile#L14-L72) ·
[CGO linkage](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture_pipeline_linked.go#L1-L12) ·
[Codec build notes](https://github.com/omarroth/doubletake/blob/v0.7.0/docs/development.md#audio-codecs)

Linux video builds the GStreamer graph in-process. A software H.264 desktop
graph needs `pipewiresrc`, video conversion, scaling, orientation and rate
elements, an H.264 encoder, `h264parse` and an application sink. `pipewiresrc`
must support the portal file descriptor and node ID. `-hwaccel none` selects
`x264enc` from the GStreamer Ugly plug-in set. `-hwaccel openh264`
selects `openh264enc` from GStreamer Bad when built with OpenH264. The optional
`rtph264pay`, `rtponviftimestamp` and `rtpstreampay` elements preserve capture
timestamps. Upstream can fall back to output-time timestamps for H.264.
The larger upstream installation list includes plug-ins for audio, X11,
hardware encoding and media playback.
[PipeWire source](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L961-L981) ·
[Pipeline](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L1089-L1118) ·
[In-process sink](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture_pipeline_linked.go#L330-L350) ·
[Encoder choices](https://github.com/omarroth/doubletake/blob/v0.7.0/docs/compatibility.md#encoders-and-resolution)

The system-memory path provides a software baseline. Intel acceleration uses
`vah264enc` and can use `vapostproc` for DMA-BUF import. A compositor that
supplies only DMA-BUF frames can need an import path even when encoding in
software. NVIDIA acceleration depends on `nvh264enc` or `vulkanh264enc` and
the matching driver. Only `-hwaccel auto` selects among available methods.
An explicit method needs its corresponding element. The receiver can cap
the requested resolution. [Wayland compatibility](https://github.com/omarroth/doubletake/blob/v0.7.0/docs/compatibility.md#wayland-capture) ·
[Capture paths](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L1143-L1235)

## Capture and consent

The Linux sender selects Wayland when `WAYLAND_DISPLAY` is present and
checks the compositor socket under `XDG_RUNTIME_DIR`. The socket is necessary
for this upstream source selection and probe. It uses the session portal
`org.freedesktop.portal.ScreenCast` to create a session, select a source, show
the system chooser and open a PipeWire remote. It gives `pipewiresrc` the
returned descriptor. Capture teardown stops the consumer and closes the portal
session. X11 has a separate `ximagesrc` path. [Source selection](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L200-L275) ·
[Portal implementation](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L2496-L2795) ·
[Descriptor handling](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture_portal_fd_linux.go) ·
[Capture teardown](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L2012-L2047)

The upstream portal request selects a single monitor (`types=1`). On portal
version 4 or later, it asks to persist the grant (`persist_mode=2`) and can
reuse a restore token. A window chooser requires selecting the window source
type when the portal backend supports it. For a fresh chooser on each capture,
send neither a restore token nor a request to persist the grant.
[Source options](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/capture.go#L2644-L2716) ·
[CLI restore-token handling](https://github.com/omarroth/doubletake/blob/v0.7.0/cmd/doubletake/main.go#L608-L624)

Upstream enables desktop audio by default. `-no-audio` disables it. Linux
monitor mode can use `pulsesrc` or a direct `pipewiresrc` audio connection.
Selectable output mode uses `pactl` to create a separate playback sink and
uses `pulsesrc` to capture its monitor. These paths are separate from the
portal's video descriptor. [CLI flags](https://github.com/omarroth/doubletake/blob/v0.7.0/cmd/doubletake/main.go#L120-L147) ·
[Linux audio selection](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/audio.go#L307-L336) ·
[Upstream audio notes](https://github.com/omarroth/doubletake/blob/v0.7.0/docs/compatibility.md#audio)

## Discovery, pairing and service

- Direct video sends use `-target` with an IP address or hostname and default
  to TCP port `7000`. Discovery uses the Go DNS-SD library to browse
  `_airplay._tcp` and `_raop._tcp` over mDNS. A direct video IP skips the
  browse. Upstream's separate audio-only path can still use discovery.
  Avahi access is unnecessary. [Target selection](https://github.com/omarroth/doubletake/blob/v0.7.0/cmd/doubletake/main.go#L271-L301) ·
  [DNS-SD implementation](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/discovery.go#L111-L164)
- Normal mirroring uses direct connections to the receiver for control, event
  messages, media and timing. Ports beyond the control port depend on the
  negotiated session. The sender can open local UDP timing sockets. An
  upstream `-video-source` URL invokes an optional HTTP(S) fetch path. Source
  review of the default direct-IP video path found receiver traffic and local
  capture, with no update or analytics endpoint. See
  [security review](security-review.md) for the limits of that review.
  [Control connection](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/client.go#L526-L548) ·
  [Mirror session](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/mirror.go) ·
  [Media sources](https://github.com/omarroth/doubletake/blob/v0.7.0/README.md#play-media)
- The CLI takes settings from flags. Its file credential backend writes
  `$XDG_CONFIG_HOME/doubletake/credentials.json` and falls back to `~/.config`
  when that variable is empty. A Flatpak maps the default to the app's own
  config directory. The JSON stores pairing key material and receiver
  identity. Upstream can also store a portal restore token there. New
  directories request mode `0700` and new credential files request `0600`.
  Upstream's optional keyring backend uses the host Secret Service. The file
  backend works without Secret Service access.
  [Credential storage](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/credentials.go) ·
  [Keyring backend](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/airplay/credentials_keyring.go)
- Upstream prompts when a receiver requires a code. It also accepts `-code`
  and `DOUBLETAKE_CODE`. `-pair` replaces an existing pairing. A receiver that
  needs no interactive code can use a transient session. Saved pairings
  verify the receiver identity on reconnect. `-device-id` associates a direct
  target with a known receiver identity. The terminal input function reads a
  line without suppressing echo. [Pairing flow](https://github.com/omarroth/doubletake/blob/v0.7.0/cmd/doubletake/main.go#L369-L558) ·
  [Prompt input](https://github.com/omarroth/doubletake/blob/v0.7.0/cmd/doubletake/main.go#L884-L894)
- `-daemonize` runs the daemon control loop. Its default local socket is
  `$XDG_RUNTIME_DIR/doubletake.sock`, with a temporary-directory fallback.
  `doubletake ctl` and the upstream KDE Plasma widget use that socket. The
  upstream systemd user unit runs `-daemonize` and requires a separate enable
  step for startup. [Daemon](https://github.com/omarroth/doubletake/blob/v0.7.0/internal/daemon/daemon.go#L203-L210) ·
  [Systemd unit](https://github.com/omarroth/doubletake/blob/v0.7.0/systemd/doubletake.service.in) ·
  [Plasma widget](https://github.com/omarroth/doubletake/tree/v0.7.0/plasmoid)

## Existing packaging and receiver evidence

The release tree and the public upstream issues and pull requests had no
Flatpak or Flathub references at review. The Flathub AppStream index had no
Doubletake entry, and its API returned `404` for the provisional application
ID `io.github.omarroth.doubletake`. The README lists AUR source, Git and
binary packages. These are host packages. A standalone manifest is the
starting point. [Upstream issues](https://github.com/omarroth/doubletake/issues) ·
[Upstream pull requests](https://github.com/omarroth/doubletake/pulls) ·
[Flathub index](https://flathub.org/api/v2/appstream) ·
[AUR packages](https://github.com/omarroth/doubletake/blob/v0.7.0/README.md#linux)

Upstream reports several Apple TV generations. Its history and its diagnostic
receiver include UxPlay interoperability work. The diagnostic profile can
test selected protocol behavior with synthetic frames. A physical receiver
still needs its own test. The Crestron AirMedia AM-101 on firmware 2.8.0.32 is
absent from the upstream compatibility list. Treat it as unverified.
[Upstream compatibility](https://github.com/omarroth/doubletake/blob/v0.7.0/docs/compatibility.md#receivers-tested) ·
[Diagnostic receiver](https://github.com/omarroth/doubletake/blob/v0.7.0/docs/development.md#build-and-test)

## Flathub eligibility

- Flathub uses reverse-DNS application IDs. `io.github.omarroth.doubletake`
  maps to the upstream GitHub repository and is suitable as a provisional
  local ID. GitHub verification requires the upstream repository owner.
  Confirm the maintainer's approval and participation before proposing it
  as an official package. [ID policy](https://docs.flathub.org/docs/for-app-authors/requirements#application-id) ·
  [Verification](https://docs.flathub.org/docs/for-app-authors/verification)
- Current submission rules exclude console applications except for possible
  Flatpak and Flathub tooling exceptions. They also prohibit AI-assisted
  submission manifests and require disclosure of material AI contributions
  to the application. Both rules affect this project. Local Flatpak
  installation is a separate distribution option.
  [Console software](https://docs.flathub.org/docs/for-app-authors/requirements#console-software) ·
  [Generative AI policy](https://docs.flathub.org/docs/for-app-authors/requirements#generative-ai-policy)
- The AppStream type for the CLI is `console-application`, with the binary
  declared in `provides`. Flathub expects metadata in the upstream source.
  Its graphical app rules require an installed desktop file, icon and
  screenshot. Its metadata guidelines also require an icon and screenshot
  for console apps that appear in website search.
  [Metadata](https://docs.flathub.org/docs/for-app-authors/metainfo-guidelines) ·
  [Required metadata](https://docs.flathub.org/docs/for-app-authors/requirements#required-metadata)
- Flathub requires a valid redistribution licence and installed licence
  files for bundled modules. x264 is available under the GPL or a commercial
  licence. Cisco's separate OpenH264 binary licence spells out conditions
  for its patent coverage. Review the actual codec source, distribution
  channel and corresponding source obligations before distributing a bundle.
  [Flathub licence rules](https://docs.flathub.org/docs/for-app-authors/requirements#license) ·
  [x264](https://www.videolan.org/developers/x264.html) ·
  [Cisco binary licence](https://www.openh264.org/BINARY_LICENSE.txt)
- Flathub's External Data Checker can propose source updates from
  `x-checker-data`. A maintainer must still review dependency changes, test
  incoming builds, respond to issues and track runtime support. These are
  ongoing requirements for a future submission.
  [Maintenance](https://docs.flathub.org/docs/for-app-authors/maintenance#requirements-and-expectations) ·
  [Update automation](https://docs.flathub.org/docs/for-app-authors/maintenance#automating-updates)
