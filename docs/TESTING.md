# Tested hardware and behavior

The commissioning tests took place on 2 December 2026. The host and receiver used during these trials were the development builds of Porta. The v0.1.9 release packages that display pipeline with installer-selected pairing, a Mac status menu, the Porta application identifiers and the public artwork. The cold-boot count below applies to the development builds. A second machine and a fresh install of the published pair have yet to go through this sequence.

## Test setup

| Component | Observed configuration |
|---|---|
| Host | Mac mini, Apple M4, Mac16,10, 16 GB, macOS 27.0.1 (26A434), FileVault on, SIP enabled |
| Tablet | Lenovo Tab 6 A101LV, Android 11 / API 30, 1920 × 1200 landscape, 60 Hz |
| USB and codecs | USB data connection through a hub negotiated at 480 Mb/s. Apple VideoToolbox hardware HEVC encoder and Qualcomm hardware HEVC decoder in use. H.264 fallback implemented. |
| Desktop monitor | HP 24f, 1920 × 1080 at 75 Hz |
| Input | Apple Magic Keyboard and Magic Mouse paired directly to the Mac via Bluetooth |

## Results

| Trial | Evidence |
|---|---|
| APK install, pairing and full-screen video | ADB installed the APK, the tablet signed a challenge and its decoder reported presenting a 1920 × 1080 frame. The owner read the desktop, used the pointer and saw typed text. |
| Headless desktop during a logged-in session | After HP disconnection the owner used the Lenovo as the only monitor. macOS reported a 1920 × 1200, 60 Hz primary virtual display. The tablet presented the same resolution. |
| USB cable removed and reconnected | The host restored its USB mapping and sent a fresh frame about 1.1 seconds after restoration. The owner confirmed the picture returned. |
| Receiver restarted and host terminated | A fresh Android process presented video. In a separate trial, launchd restarted the terminated Mac host, retained screen capture access and sent a fresh frame. |
| Fully offline startup of a stream | Both Wi-Fi radios were disabled, the tablet had no SIM, and the Mac had no default IPv4 or IPv6 route. After restarting the receiver, native headless frames continued to present. |
| Headless cold boot with tablet attached | Owner reported success across two power cycles without the HP. On one captured startup, the listener became ready about 7 seconds before the first native encoded frame. The owner estimated 30–60 seconds from password entry to picture. |
| Headless cold boot with USB attached late | Owner confirmed a third success after logging in before connecting USB. The host listened at 20:46:12 local time, waited for USB at 20:46:13, restored the tunnel at 20:46:24 and sent a 1920 × 1200 frame at 20:46:25. The cable insertion and password entry were not timestamped. |
| Physical monitor restored | Reconnecting the HP returned it to primary at 1920 × 1080 and 75 Hz. The tablet reported a 1920 × 1080 presentation. |

The first permission-assisted startup required the HP and is excluded from the three successes. Two of the three have native headless startup traces. A third trace first showed a 1080p frame, then 1200p, so the physical setup for that run relies on the owner's observation. Use a normal macOS shutdown when repeating cold-boot tests.

### Measurements

| Source | Sample | Reading |
|---|---|---|
| HP desktop at 1920 × 1080 | 3,000 decoder frames over 59.378 s | 50.52 frames/s |
| HP desktop at 1920 × 1080 | 126 Android SurfaceFlinger presentation timestamps | 54.74 presented frames/s, 16.67 ms median interval |
| Headless desktop at 1920 × 1200 | 126 presentation timestamps over 3.18 s | 39.27 presented frames/s, 16.69 ms median interval |
| HP desktop, HEVC decode | 26 sampled decoder queue-to-output readings | 8.13 ms median |

Presentation depends on desktop activity. Decoder timing covers one part of the pipeline. End-to-end input-to-photon latency has not been measured.

### Outstanding trials

- Two more headless cold boots to reach the planned five.
- One uninterrupted 60-minute stream with sustained tablet presentation.
- Screen lock/unlock, sleep/wake, and a full logout/login recovery run.
- The same cold-boot sequence with the downloadable Porta v0.1.9 pair installed from scratch.

## v0.1.9 release checks

The extracted Porta Host bundle passed strict macOS code-signature verification and contained the arm64 executable and the supplied Mac icon. The inspected APK reported **Porta Display**, version **0.1.9**, minimum API **30**, five launcher icon densities and a valid v3 signature. Its largest launcher resource decoded to the same pixels as the corresponding Android artwork.

An isolated installer rehearsal exercised automatic USB selection, reinstall with an explicit serial, public-key enrollment, the installed executable path, removal and a second uninstall. This rehearsal used a temporary installation directory and simulated ADB and login-agent commands. The release ZIP, standalone Mac archive and APK each have a published SHA-256 checksum.

The published v0.1.9 setup was subsequently installed on this Mac mini and Lenovo. Both installed apps matched the checksummed GitHub build. With the HP primary, the host encoded a 1920 × 1080 HEVC image and the Lenovo released more than 1,300 frames. The owner observed the tablet retrying while the Mac was locked until local authentication.

## v0.2.0 checks

The automated tests exercise the initial Mirror setting, saved Extend preference, both headless selections, lock and inactive-session detection, and cancellation during a lock wait. The Android parser reads status records generated by the Swift host, then accepts a video configuration on the same stream after simulated unlock. It also accepts the v0.1.9 video header and rejects incomplete or invalid records. Run `bash tests/run.sh` with the build tools configured.

In an isolated localhost test, a receiver authenticated to the production session handler with a test key and held one socket across seven lock-status heartbeats. With simulated OS lock state and a mock capture-permission check, the handler requested permission only after unlock. A client with an invalid signature received no status. Separate simulated display topologies exercised a remembered left-hand layout, a mirrored or unexpectedly primary tablet, and monitor removal during registration.

The Mac build passed strict signature verification. The APK reports version code 20 and uses the same signing certificate as v0.1.9.

### Hardware checks to repeat

- With the HP connected, select Extend. Confirm the HP stays primary and drag a window onto the Lenovo. Move the tablet to the left in Displays settings and check pointer travel. Switch to Mirror and verify that the extra desktop disappears.
- While Extend is selected, reconnect USB and restart the agent to verify preference retention. Disconnect and reconnect the HP to exercise Travel and the saved desk mode.
- Lock the awake Mac with the HP attached. Confirm that the tablet covers the desktop, displays **Mac is locked** and resumes after unlocking. Repeat in headless Travel mode. Test sleep separately, since suspension can interrupt USB.
- A native extended desktop and physical Touch ID/password unlock with the v0.2.0 pair still need an owner-observed hardware trial.

## Repeating the field test

Start with a monitor attached, approve capture and confirm that a typed character and the mouse pointer appear on the tablet. Disconnect the monitor while signed in, then confirm that Porta Host's menu reports **Travel · 1920 × 1200**. After a normal shutdown, try one boot with USB attached and another with USB connected only after authentication. Record whether the picture returned automatically, its resolution and how timing was measured. Keep a physical display within reach during commissioning. [Recovery guide](RECOVERY.md)
