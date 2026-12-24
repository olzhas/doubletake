# Runtime and toolchain

The package targets the Freedesktop 26.08 branch on x86_64. On 2026-12-24, 26.08 was the newest stable branch with Platform, SDK, and Go extension refs on Flathub. Freedesktop maintains each stable branch for two years. The published Platform, SDK, and extra codec commits identify Freedesktop SDK release 26.08.6. [Support policy](https://docs.flatpak.org/en/latest/available-runtimes.html#freedesktop) · [SDK release](https://gitlab.com/freedesktop-sdk/freedesktop-sdk/-/tags/freedesktop-sdk-26.08.6)

| Flathub ref | Observed OSTree commit |
| --- | --- |
| `runtime/org.freedesktop.Platform/x86_64/26.08` | `55c0997eecae4eeeb6701b6f95c830388eee17280bb4d9e48f5e50368200188b` |
| `runtime/org.freedesktop.Sdk/x86_64/26.08` | `70c90e913d4355dc4295e354e5ea9e163317782fbbf9795ece52f96079637dce` |
| `runtime/org.freedesktop.Sdk.Extension.golang/x86_64/26.08` | `0ebfbd87edd4df75b5dde4830637eed2a5d860b136fc772579554256aa1fe547` |
| `runtime/org.freedesktop.Platform.codecs-extra/x86_64/26.08-extra` | `489bb3dc0967e14c50213a9b64724fa2ff16e41a592af1191e779979257e8db2` |
| `runtime/org.freedesktop.Platform.VAAPI.Intel/x86_64/26.08` | `14d1a915669f2e037946d60cf78968f7716da7e93d7b48a6a86905e8e42e1b8f` |
| `runtime/org.freedesktop.Platform.VAAPI.nvidia/x86_64/26.08` | `8752b380605568f4196f7bc5f9dd08196fb0a3264c69b276b2365be633544b34` |

Flatpak reported the Platform, SDK, Go and codec refs from the Flathub remote. Published commit and tree metadata confirmed the library paths below. These commits identify the inspected snapshot. Runtime update policy and build pins are documented separately. [Flathub remote](https://dl.flathub.org/repo/flathub.flatpakrepo)

| Component | Version and use |
| --- | --- |
| Go | The 26.08 SDK extension uses Go 1.27.5. It installs under `/usr/lib/sdk/golang`, which stays in the build environment. Its recipe at `b77926e9491ce4eb4b672c524c9fcc1a0fb3b4d7` pins the amd64 Go archive with SHA-256 `174b28eaedab04ef98bf14ee72d24122d14f66fcde618c76028b61d9f88fff91`. |
| GStreamer | The Platform carries 1.28.6 core and plugins. The SDK carries `gstreamer-1.0`, `gstreamer-app-1.0`, and `gstreamer-video-1.0` pkg-config metadata. The published runtime tree contains `libgstcoreelements.so`, `libgstapp.so`, `libgstvideoconvertscale.so`, `libgstvideorate.so`, `libgstvideoparsersbad.so`, and `libgstrtponvif.so`. |
| PipeWire | The runtime contains PipeWire 1.6.11 and `libgstpipewire.so` for `pipewiresrc`. The desktop portal supplies the PipeWire file descriptor from the host session. |
| XDG Desktop Portal | The SDK source uses xdg-desktop-portal 1.22.1. Capture uses the running host `org.freedesktop.portal.Desktop` service and its GNOME backend. The host portal and PipeWire versions depend on the distribution. |
| H.264 software encoder | The `26.08-extra` codec extension contains `libgstx264.so` and `libx264.so.165`. Its SDK recipe pins x264 source `b35605ace3ddf7c1a5d67a2eb553f034aef41d55`. The application depends on this extension for software H.264 encoding. |
| VA-API and NVIDIA | The Platform contains libva 2.24.1, `libgstva.so`, and `libgstnvcodec.so`. The published Intel extension is built from Intel media driver 26.3.5. The NVIDIA VA-API extension is built from nvidia-vaapi-driver 0.0.18. These establish component availability. Host hardware and driver interoperability require a separate test. |

The application uses the SDK headers at compile time and the Flatpak Platform libraries at runtime. Go still builds the GStreamer code with CGO. The FDK-AAC build tag is excluded. Desktop audio and hardware encode are separate test targets. [Go extension recipe](https://github.com/flathub/org.freedesktop.Sdk.Extension.golang/blob/b77926e9491ce4eb4b672c524c9fcc1a0fb3b4d7/org.freedesktop.Sdk.Extension.golang.yaml) · [Freedesktop SDK 26.08.6 recipes](https://gitlab.com/freedesktop-sdk/freedesktop-sdk/-/tree/c5c56bafc5ffd18a979e91622533d0b6bc1b9406/elements)

## Codec extension

The Platform metadata declares `org.freedesktop.Platform.codecs-extra` on branch `26.08-extra`. Flatpak ordinarily acquires the related extension during a Platform install from Flathub. The runtime adds its directories to the GStreamer plugin and dynamic library search paths. To install the matching extension explicitly, use the same per-user installation as the application.

```sh
flatpak install --user flathub org.freedesktop.Platform.codecs-extra//26.08-extra
```

Doubletake selects `x264enc` with H.264 and `-hwaccel none`. The package relies on the Flathub extension for x264 and keeps codec redistribution separate from the application bundle. Flathub distribution rules and applicable codec patent obligations still require review before publishing. [Platform extension definition](https://gitlab.com/freedesktop-sdk/freedesktop-sdk/-/blob/c5c56bafc5ffd18a979e91622533d0b6bc1b9406/elements/flatpak-images/platform.bst) · [x264 recipe](https://gitlab.com/freedesktop-sdk/freedesktop-sdk/-/blob/c5c56bafc5ffd18a979e91622533d0b6bc1b9406/elements/extensions/codecs-extra/gstreamer-plugins-ugly-x264.bst)

OpenH264 was an extension for earlier runtime branches. The 26.08 Platform metadata declares `codecs-extra`. Intel VA-API depends on the render node, a matching driver, and a working `vah264enc` element. NVIDIA NVENC is a separate GStreamer backend and needs compatible host drivers and device access. Flatpak 1.16.6 includes available NVIDIA control, UVM, and card nodes when it grants `--device=dri`. The initial profile uses software encoding and excludes GPU device access. [Freedesktop release history](https://gitlab.com/freedesktop-sdk/freedesktop-sdk/-/blob/c5c56bafc5ffd18a979e91622533d0b6bc1b9406/NEWS.yml) · [Flatpak device handling](https://github.com/flatpak/flatpak/blob/1.16.6/common/flatpak-run.c#L395-L429)

## Local tooling and CI

The Cloud task used user-owned extractions of signed Debian 13 packages for Flatpak 1.16.6, flatpak-builder 1.4.4, AppStream 1.0.5, and OSTree 2025.2. The native source-review compilation environment used Debian GStreamer 1.26.2 and the matching development headers. The build uses the separate Flatpak SDK libraries listed above. [Debian package repository](https://packages.debian.org/trixie/flatpak)

The published Flathub `freedesktop-26.08` CI image was available with OCI index digest `sha256:da1a416ff36581a49002a90a5c02450b0b402f3c7334a3810e359d845ae293dd` and resolved Linux amd64 digest `sha256:bcfa6dddef7139337aa3d6d80de292a656a28c66a37fcd0d6cb65b3e0aa1ac6e`. Flatpak build and test steps need a runner that permits bubblewrap user namespaces. Verify the manifest, deployment and portal on the target desktop independently. [Published CI image definitions](https://github.com/flathub-infra/actions-images/tree/36a5d347dc8b1e1632c2ef24919fcaae16c46b49)
