# Flatpak permissions

The manifest grants one extra permission. The checks in
`scripts/audit-permissions.sh` compare the manifest and the exported
or installed app permissions with this policy.

| Permission | Required feature | Effect when disabled | Risk | User control |
| --- | --- | --- | --- | --- |
| `--share=network` | AirPlay receiver control, timing, and media. Multicast DNS is also used when you omit `-target`. | Discovery and LAN streaming fail. The CLI still provides help and version. | The app shares the host network namespace. It can reach other hosts, listen on local ports, and reach services listening on Linux abstract Unix sockets. | Use `flatpak run --unshare=network io.github.omarroth.doubletake -help` for a one-time invocation with network sharing disabled. |

## Capture and D-Bus

The default filtered session bus permits the desktop portal API. There
is no unrestricted bus socket or explicit bus-name grant. The app opens
a ScreenCast session and asks for one available monitor or window.
Flatpak can also start its filtered accessibility bus. The sender
does not use accessibility APIs.
The portal asks the user to select the source. Only a successful
response allows the app to open the portal's PipeWire remote. The app
uses the returned file descriptor and node ID for GStreamer. Subsequent
starts request a fresh selection. The app does not store a capture grant.

The portal-only capture path can run without direct Wayland or X11
access. The sandbox mounts neither display socket. It also has no PulseAudio
socket or broad PipeWire socket mount. Audio is disabled in the packaged
CLI. The app uses built-in multicast DNS over UDP. It needs no Avahi
D-Bus exception. A direct video connection to an IP does not use discovery.

## Files, credentials, and environment

The app uses the standard writable Flatpak directories under
`~/.var/app/io.github.omarroth.doubletake/`. This path holds the
`config/doubletake/credentials.json` file with receiver pairing data.
Upstream stores the client pairing seed and the receiver identity in
private JSON. It creates the directory with mode 0700 and the file with
mode 0600. Treat the file as sensitive data.

The manifest has no host, home, Downloads, system-directory, or host
runtime-directory mounts. It grants no SSH or GPG agent, container
socket, raw device, IPC, keyring-service, or host-command access. Flatpak
still exposes app storage, parts of a synthetic system view, a filtered
session bus, and its normal portal capabilities. An intentionally
granted portal file or user override adds access.

The launcher passes selected environment variables for the terminal,
application storage, filtered D-Bus, and runtime library and codec
paths. It clears other inherited variables before it starts Doubletake.
An alternate entry point chosen with `flatpak run --command=...` can
inherit the caller's environment. Flatpak does not isolate arbitrary
host environment variables by itself.

## Optional GPU testing

The default package has no DRI grant. Software H.264 uses the signed
Freedesktop codec extension. A one-time GPU test can use the narrower
`--device=dri` override. Removing the override restores the default
device policy. Use an authorized test system and verify the encoder
name and fallback behavior before relying on GPU acceleration.

```sh
flatpak run --device=dri io.github.omarroth.doubletake \
  -target RECEIVER_IP -resolution 1920x1080 -fps 30 -hwaccel vaapi
```

The grant exposes GPU device nodes and the driver interface. Flatpak can
also expose applicable NVIDIA nodes through this grant. Drivers, encoder
plugins, DMA-BUF negotiation, and software fallback depend on the host.
See the [hardware test procedure](compatibility.md).

## Audio investigation

Upstream can copy the default output monitor or create a selectable
PulseAudio output for specific applications. A dedicated output
offers the narrower capture scope. Both upstream PulseAudio paths
need a sound-server connection. Flatpak's PulseAudio socket exposes
the user's PulseAudio or PipeWire-Pulse server, which may also offer
microphone sources. This package does not grant that socket or the
host PipeWire socket.

Doubletake can build without the FDK-AAC tag. For a future audio
profile, test the receiver's ALAC or AAC support, the selected output
route, and cleanup of any virtual output. Review the codec licence and
redistribution terms before including a codec. This build does not
enable audio through a permission override.

## Limit network access

A direct IP avoids discovery traffic. It does not enforce a destination
policy. For a stricter boundary, use a disposable VM or a separate
network segment that permits traffic only between the test sender and
the intended receiver. If your administrator controls the test network,
first measure the control, media, and timing ports for that receiver.
An explicit gateway policy can then allow the necessary directions and
ports. Timing and media can use negotiated ports. The package does
not change firewall or receiver settings.

Run `flatpak info --show-permissions io.github.omarroth.doubletake`
and inspect user and system overrides before use. The
[threat model](threat-model.md) describes the remaining risks.
