# Build and maintain the package

## Requirements

Use an isolated x86_64 Linux workspace. Install Flatpak, flatpak-builder,
AppStream CLI with the Compose add-on, D-Bus tools, Bash, Python 3, curl, patch, and
make with the distribution package manager. The build uses unprivileged
user namespaces. The desktop requires GNOME Wayland, PipeWire, and a
working ScreenCast portal. The build was tested with Flatpak 1.16.6,
flatpak-builder 1.4.4, and AppStream CLI 1.0.5. Use a builder with
`--override-source-date-epoch` support. The SDK supplies Go and the
native build tools. See the [verified Freedesktop refs](runtime.md).

## Build sequence

| Command | Action |
| --- | --- |
| `make deps` | Set up the Flathub remote and install the pinned, signed Platform, SDK, Go, and codec refs in `.work/flatpak`. |
| `make audit` | Validate the normalized manifest, source lock, permission baseline, and offline AppStream metadata. |
| `make build` | Verify the runtime refs, acquire pinned sources, build and vet them in the offline SDK, run Go tests, and export the app to `.work/repo`. |
| `make test` | Install the app from the local test repo in the workspace Flatpak installation and run the synthetic sandbox tests. |
| `make bundle` | Create the local installable bundle, SPDX inventory, and SHA-256 file in `dist/`. |
| `make install` | Create the bundle, check the digests, and install into the user's normal Flatpak installation. |
| `make run` | Run the installed application's help command. |
| `make permissions` | Verify the installed permissions in the normal per-user installation. |
| `make uninstall` | Remove the application from the normal per-user installation. Flatpak can retain its app data. |
| `make clean` | Delete generated files under `.work/` and `dist/`. |

The local build and test use a separate per-user Flatpak installation.
Set `DOUBLETAKE_BUILD_FLATPAK_DIR` to an absolute workspace path to
reuse a dedicated build installation. Installed desktop users receive
updates for the Freedesktop runtime branch through their Flatpak remote.

The build runs `go vet ./...` and tests the sender and AirPlay transport
in the SDK. It excludes the diagnostic receiver and daemon suites, and
the AirPlay package's `TestReceiverHeadlessPlaybackProfiles`. Two
timing-sensitive tests outside the video-only sender scope failed in
the Cloud SDK runs. The Roku diagnostic receiver exceeded its A/V skew
limit, and the daemon's multiroom RAOP test exceeded its simulated
playout skew limit. The tests remain available in upstream source.

The mock consent test uses a private `dbus-daemon`. It tests fresh
source selection and a cancelled response with a dummy descriptor.
Run it on a test host with `dbus-daemon` when the SDK lacks that tool.
Use the [compatibility procedure](compatibility.md) to check the real
GNOME chooser and receiver.

## Source integrity and offline builds

The YAML manifest pins an upstream source archive by commit and SHA-256.
Flatpak-builder also verifies the SHA-256 of each `.zip` and `.mod`
file in the local Go proxy. The source list pins the Go version and
timestamp metadata in inline `.info` files. The build checks the reviewed
`go.mod` and `go.sum`, verifies module contents, and creates a vendor
directory. Go uses the SDK extension with `GOTOOLCHAIN=local`, and the
compiler uses vendor mode with the proxy off. The build does not use a
precompiled Doubletake binary or a remote installation script.

The build and the OSTree export use the upstream commit timestamp.
The export starts in an empty repository to avoid a previous commit
influencing its ID. The build uses
`-trimpath` and disables VCS stamping. Independent offline builds
produced the same OSTree application commit
`82a674e25b561630bcdec265c3b7f56eda0c976f88488a3905100dc0589fe9de`.
OSTree 2025.2 uses the current time in the static delta that wraps
the bundle, so the bundle checksum can change when its application
commit is identical. The SPDX inventory records the Go module graph
and exact runtime refs. Use the [runtime notes](runtime.md) and the
linked SDK recipes for native component versions. [OSTree static delta code](https://github.com/ostreedev/ostree/blob/v2025.2/src/libostree/ostree-repo-static-delta-compilation.c#L1482)

The [Flatpak Go modules guide](https://github.com/flatpak/flatpak-builder-tools/blob/9d86d336a39b9af38b86f114b6ce5820fe260f91/go-modules/README.md)
suggests generating a list of proxy ZIP archives to extract into a
vendor tree. The older generator uses GOPATH or maps module versions
to upstream Git tags. This package uses the Go tool's module cache
metadata instead. This preserves Go's module replacement and checksum
validation and then produces the vendor tree offline.

## Update dependencies

1. Verify the new upstream tag and commit. Review the source, licence,
   build files, status of the local patches, and any release signatures.
2. Fetch the immutable archive. Compare its tree with the corresponding
   Git checkout, then update its digest in the manifest and build lock.
3. Review the `go.mod` and `go.sum` changes. Update or drop the Go
   security patch and keep the lock's input digests current.
4. Run `scripts/update-dependencies.sh` with the reviewed Go toolchain.
   This step has network access to the source archive, Go proxy, and Go
   checksum database. It updates the Go acquisition manifest and SBOM.
   Run it with `--check` to compare freshly generated results.
5. Check the GStreamer plugins and Flathub signatures when changing
   runtime snapshots. Build from a fresh workspace and run the tests
   before accepting the update.

See the [security review](security-review.md) for scanner versions
and results. Check package advisories and build-tag reachability when
updating the lock.

## CI and provenance

The workflow pins its build image and Actions. The Flathub build image
runs on a disposable GitHub-hosted runner with the namespace support
used by the standard Flathub CI setup. The job has read access to
repository contents. The checkout discards its Git credentials.
Flatpak-builder separates source acquisition from compilation with
`--download-only`, then `--disable-download --sandbox`. The job checks
AppStream, permissions, module integrity, tests, and installation,
and it uploads a workflow artifact.

The bundle hashes detect corruption when you obtain the expected
digests over a trusted channel. To publish a release later, use a
controlled signing key with `flatpak build-export --gpg-sign` for the
OSTree repository. Sign the bundle digest and retain the build logs
and SPDX inventory. GitHub build provenance attestations require
additional token permissions and a separate release decision. This
workflow does not publish releases or attestations.

## Validation results

The local validation ran in a Debian 13 x86_64 Cloud workspace on
2026-12-24. The source archive agreed with the Git archive at the
pinned commit. The dependency lock regenerated without changes.

| Check | Result |
| --- | --- |
| Manifest, AppStream validation and composition | Passed. |
| SDK module verification, `go vet`, and sender and transport tests | Passed with network downloads disabled during compilation. |
| Mock portal consent and cancellation | Passed on a private D-Bus session with a dummy descriptor. |
| Per-user bundle installation, help, and version | Passed in the isolated Flatpak installation. |
| Installed permissions and synthetic host isolation tests | Passed against dummy files, socket paths, and environment canaries. |
| Runtime GStreamer elements | `pipewiresrc`, `x264enc`, `h264parse`, and `appsink` were available in the installed sandbox. |
| Hosted GitHub Actions run | Unverified. The workflow is available in this repository. |
| Real GNOME capture and receiver operation | Unverified. Use the [compatibility procedure](compatibility.md). |

## Distribution

The app ID is provisional. See the
[Flathub assessment](upstream-assessment.md) for requirements on IDs,
CLI eligibility, metadata, and automated contributions. The local
package ships console AppStream metadata. An icon, screenshots, and
an upstream-maintained identity are distribution questions.

Flatpak External Data Checker can propose changes for suitable
upstream sources through manifest checker metadata. The Go proxy
manifest and build lock must be regenerated together. A maintainer
must review each source or runtime change, repeat the advisory and
permissions checks, and exercise the supported receivers before
releasing an update. Track the Freedesktop branch's support period
and plan upgrades before it reaches end of life.
[Flatpak External Data Checker](https://github.com/flathub/flatpak-external-data-checker)

Keep the exact LGPL/GPL notices and the corresponding source and build
instructions with any binary redistribution. The Freedesktop x264
extension is distributed by Flathub separately. Check the applicable
codec licences and patent rules for your distribution and region before
shipping a codec or publishing this package. Flathub submission and
maintainer contact require a separate decision.
