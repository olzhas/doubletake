# Threat model

Doubletake sends a user-selected screen source to an AirPlay receiver. The package is intended for a Wayland workstation that also contains private source code and workstation credentials.

## Assets

- Files in the host home directory, including private repositories, SSH and GPG files, browser profiles, and cloud credentials.
- Host authentication services, including the SSH agent, Secret Service, and container management sockets.
- Desktop pixels and audio. Screen contents can contain passwords, notifications, and private code even when the app has no direct access to their files.
- Receiver pairing identities and the user's choice of capture source and receiver.
- The source archive, dependency locks, build tools, and package artifacts.

## Trust boundaries

| Boundary | Control | Remaining exposure |
| --- | --- | --- |
| Host and app | Flatpak filesystem, device, and D-Bus policies. The app has private XDG storage. | The host user can read the app's private storage and change its permissions. The app can read and change its own stored pairing data. Files explicitly made available to the process are in scope for any code in the process. |
| Host session and app | XDG ScreenCast portal and a PipeWire descriptor for the selected stream. | The desktop portal and compositor are trusted. An approved stream can include private windows or notifications. A monitor stream can include windows opened after approval. |
| Workstation network and app | AirPlay control and media are sent to the selected receiver. Flatpak grants network sharing for this feature. | Network sharing gives the process general network access, including host loopback services. It also makes host abstract Unix-domain sockets in the shared network namespace reachable, subject to their own access controls. The app ID, target option, and capture chooser do not constrain packet destinations. |
| Receiver and user | The user identifies the receiver. Doubletake can verify a saved receiver identity on supported pairing paths. | A new discovered name or address is not proof of identity. Some receiver modes do not establish a saved receiver identity. The receiver and people who can see it can observe, record, or forward the approved stream. |
| Build inputs and app | Pin upstream source and dependencies. Verify hashes. Compile without network access in the SDK. | A pin preserves selected bytes, including any harmful code in those bytes. The runtime, SDK, native plugins, portal implementation, and upstream project are separate sources of risk. |

The packaged permissions are listed in [Permissions](permissions.md). See the external definitions of [Flatpak sandbox permissions](https://docs.flatpak.org/en/latest/sandbox-permissions.html) and the [ScreenCast portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.ScreenCast.html).

## Threat scenarios

| Scenario | Limiting controls and user actions |
| --- | --- |
| A compromised dependency tries to read host credentials or control the host. | Keep filesystem and D-Bus permissions narrow. Keep agent and container sockets outside the sandbox. Run the package with the default permissions and check for local overrides. |
| The launch environment includes exported credentials. | Use a clean launch environment for the host `flatpak run` command if this risk applies. Flatpak inherits environment variables that it does not filter. The package launcher clears variables for the sender and its children after Flatpak starts the initial command. |
| The sender captures again after the user previously approved a source. | Require a new ScreenCast session without a saved restore token. Check the GNOME capture indicator and verify that cancellation prevents video on the receiver. |
| A wrong or untrusted receiver advertises an expected name. | Confirm the IP and the display before approving the source. Prefer a receiver on a trusted network. Use the known device ID with a previously verified pairing when available. |
| The app or a native plugin sends traffic to another host. | Use an authorized network policy or isolated network when receiver-only access is required. A direct IP avoids discovery for normal mirroring. |
| A failing or misbehaving sender leaves a stream or local control service active. | Use the foreground CLI. Verify that stopping it closes the portal session and check for processes left behind. The package avoids automatic service startup. |
| Pairing data or private pixels appear in diagnostics. | Keep sensitive debug output off. Keep pairing data in the app storage. Use a test receiver and dummy credentials for log and storage checks. |
| An upstream archive, module, runtime, or CI runner supplies altered build inputs. | Check digests and runtime references. Review changes to the lock, permissions, and build scripts before distributing a new bundle. |

## Assurance limits

The host OS, compositor, portal, Flatpak, and distribution tooling form part of the security boundary. Tests can detect changed permissions and observed traffic. They cannot prove that future builds, runtime updates, native plugins, or receivers are safe. Use the receiver tests in [Compatibility](compatibility.md) and the findings in [Security review](security-review.md) when deciding whether to use the package for a particular screen session.
