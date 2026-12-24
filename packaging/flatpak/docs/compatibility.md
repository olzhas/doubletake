# Compatibility validation

Receiver interoperability is separate from the Flatpak build and sandbox
tests. This packaging run used no receiver or interactive GNOME Wayland
session. The tables identify results that still need a lab test.

## Receivers

| Receiver | Priority | Discovery | Pairing | Video and reconnect | Audio |
| --- | --- | --- | --- | --- | --- |
| Crestron AirMedia AM-101, firmware 2.8.0.32, WM8750A | Primary | Unverified | Unverified | Unverified | Disabled in this package |
| Apple TV, model and tvOS to be recorded | Reference | Unverified | Unverified | Unverified | Disabled in this package |
| UxPlay, version to be recorded, on a separate Linux machine | Secondary | Unverified | Unverified | Unverified | Disabled in this package |

For all three receivers, resolution, measured frame rate and latency,
sender CPU and memory use, and receiver-specific limitations are unverified.
The initial target is 1280 × 720 at 30 FPS. Negotiation, capture content,
encoder rate control, and network conditions can change the actual result.
The AirPlay label alone does not establish support for the mirroring and
pairing modes in this version of Doubletake.

## Prepare the lab

1. Use an x86_64 machine with Ubuntu 22.04 LTS or later and a GNOME Wayland
   session. Use a disposable account and test LAN. Display only synthetic
   data, such as a clock or a counter. Close applications that show private
   content before you select a screen.
2. Record the OS, GNOME, Flatpak, portal, PipeWire, graphics driver, and GPU
   versions. Check that `XDG_SESSION_TYPE` is `wayland` and that the
   ScreenCast portal and PipeWire are available.
3. Install the bundle per user and check the effective configuration. Run
   the automated sandbox test with the package's default permissions.

   ```sh
   flatpak info --user --show-permissions io.github.omarroth.doubletake
   tests/sandbox.sh
   ```

4. Get the receiver address, port, and device ID from the lab administrator
   or the receiver's existing display. Record its current firmware or
   software version. Use the existing receiver configuration.

## Check discovery and pairing

Connect to one receiver at a time. Set `RECEIVER_IP` and `RECEIVER_PORT`
to its lab values. For direct use, the default upstream port is 7000.
The hostname form can send DNS queries. A numeric IP avoids this lookup.

```sh
flatpak run --user io.github.omarroth.doubletake \
    -target "$RECEIVER_IP" -port "$RECEIVER_PORT" -no-audio
```

- Record connection status and the receiver name. If the receiver requires
  a PIN or password, enter it only at the terminal prompt. Check that the
  terminal hides the input. Record the pairing result and error category
  without recording the credential.
- If the receiver and lab allow persistent pairing, check that the file
  appears under the application's private configuration directory. Check
  its ownership and mode without reading the file. The expected mode for a
  new file is `0600`.

  ```sh
  stat -c '%U %a %n' \
      "$HOME/.var/app/io.github.omarroth.doubletake/config/doubletake/credentials.json"
  ```

- Restart and record whether the sender can reuse the pairing. Some
  receivers use transient pairing and do not create a credential file.
  If you have a trusted device ID, pass `-device-id "$RECEIVER_DEVICE_ID"`
  on reconnect.
- Check discovery on the same LAN. Start the app without `-target` and
  record whether the receiver appears and whether the indicated address and
  port match the direct test. Select only the receiver assigned to the
  test. Exit the picker if it is absent.

## Check portal consent and video

| Check | Pass condition | Status |
| --- | --- | --- |
| Initial consent | The desktop chooser appears before any desktop frame reaches the receiver. | Unverified |
| Cancel | Selecting Cancel ends the request. The receiver gets no desktop frames and the capture indicator stays off. | Unverified |
| Allow a window | The receiver shows the chosen synthetic window. Other windows are outside the capture. Record if the installed backend has no window option. | Unverified |
| Allow a monitor | The receiver shows the selected monitor. Record the actual encoded resolution and frame rate. | Unverified |
| Repeat consent | A new process prompts again after a successful stream and after reconnecting with saved pairing. | Unverified |
| Stop | Ctrl+C ends the stream, removes the capture indicator, and leaves no Doubletake instance in `flatpak ps`. Check this during capture and while the chooser is open. | Unverified |
| Audio | The sender has no active audio capture stream and the receiver reports no audio stream. | Unverified on a receiver |
| Credential logs | The terminal hides input and ordinary sender logs contain no pairing code or credential. Use only lab credentials. Keep only a redacted result. | Unverified with real pairing |
| Network | Observed peers and traffic match the direct or discovery mode used. | Unverified |

Pairing and receiver negotiation can occur before the portal prompt. Judge
the Cancel check by the absence of desktop frames and active capture.
Repeat the successful monitor and window checks from a fresh process.
Use the default software path for these checks. If the chooser is absent
or the PipeWire stream fails, record the portal backend, reported error,
and GPU driver. Keep the default Flatpak permissions during diagnosis.

For the network check, use an approved lab observer or a process socket
monitor such as `ss -tupan` for your own user. Record only endpoints,
ports, protocols, and direction. Sample from before launch through
termination. For numeric IP use, expect the selected receiver and the
negotiated connections. For discovery, also expect local mDNS multicast
and discovery replies. A spot check can miss short connections. If you
cannot observe the full run, leave the result unverified.

## Measure the sender

Run the software test at least three times with the same synthetic screen
and receiver. Let the stream stabilize for 15 seconds. Sample for at
least 30 seconds. Use `flatpak ps` to identify the Doubletake process.
For example, use `pidstat -h -ru -p "$PID" 1 30` for CPU and resident
memory. A receiver diagnostic display or a recording of a visible counter
can estimate frame rate. To measure latency, film the sender counter and
receiver display in the same external recording and compare their
readings. Report the median and range. Record whether the link is wired
or wireless.

Check reconnect by stopping the sender, waiting for the receiver to release
the stream, and starting again with the same address and pairing state.
Record the first frame time, whether a PIN is needed again, and whether
the portal asks for a fresh selection. Record any visible frame loss
or aspect ratio change.

### Optional hardware encode

Start with the working software result. In the lab, repeat at 1920 × 1080
and 30 FPS using a per-launch render device grant where available.

```sh
flatpak run --user --device=dri io.github.omarroth.doubletake \
    -target "$RECEIVER_IP" -port "$RECEIVER_PORT" \
    -resolution 1920x1080 -fps 30 -video-codec h264 -hwaccel vaapi -no-audio
```

Record which GStreamer encoder the sender selected. For Intel, check
`vah264enc` and measure encode engine activity with `intel_gpu_top` if
the lab account can access it. For NVIDIA, try `-hwaccel nvenc` with
compatible host and runtime drivers. Use `nvidia-smi dmon` or another
lab tool for encode activity. The `dri` grant may be insufficient for
NVENC. Record the missing capability if it fails and return to
`-hwaccel none` without the device grant. Both hardware profiles and the
1080p performance target remain unverified.

## Record one row per run

| Date and sender versions | Receiver model and firmware | Direct or discovery | Pairing and reconnect | Portal result | Encoder | Resolution and FPS | CPU, GPU, RSS | Latency | Limits or errors |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pending | AM-101 2.8.0.32 | Unverified | Unverified | Unverified | Unverified | Unverified | Unverified | Unverified | Pending lab access |

See [runtime and toolchain](runtime.md) for codec availability and
[upstream assessment](upstream-assessment.md) for protocol evidence.
