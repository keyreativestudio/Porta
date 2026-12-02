# Recovering the desktop

If the tablet goes black and you cannot see which screen has focus, reconnect a physical monitor and wake the Mac with its keyboard. Confirm the selected monitor input and sign in normally. Open Porta Display on the unlocked tablet. The Mac menu bar's display icon reports the session state and offers shortcuts to screen capture settings and the host log.

| Symptom | What to check |
|---|---|
| USB disconnected or an empty device list | Try a known USB data cable and another port. Unlock the tablet, enable USB debugging and accept its authorization prompt. |
| Waiting for display service | Check that the Mac user has logged in, the app is in the foreground on the tablet, and the reverse mapping below exists. Tap **Reconnect**. |
| Screen Recording permission required | In the Mac's Privacy & Security settings, enable **Porta Host** for screen recording. After a rebuild, remove a stale entry and add `~/Applications/Porta Host.app` again. Restart the loaded agent using the command below. |
| Picture never returns after headless boot | Use the physical monitor for authentication or permission prompts. With that monitor connected, make it the main display in System Settings → Displays if needed. |
| Mac is locked | Unlock on the Mac with the paired keyboard or Touch ID. Leave the tablet app open to receive the resumed stream. Both apps need v0.2.0 for a confirmed lock status. |
| Tablet shows the same windows as the monitor | Select **Porta Host → Tablet Mode → Extend**. Check for **Porta Display** in macOS Displays settings and drag a window onto it. |
| New tablet, Android app reinstalled, or adb moved | Connect the intended tablet and rerun **Install.command** from the full setup ZIP. It enrolls the current device key and records the current adb path. |

## Inspect the connection

```sh
adb devices -l
adb -s YOUR_USB_SERIAL reverse --list
adb -s YOUR_USB_SERIAL logcat -d -t 400 -s Porta:I AndroidRuntime:E
launchctl print "gui/$(id -u)/com.keyreative.porta.host"
tail -60 "$HOME/Library/Logs/Porta/host.log"
```

Look for `tcp:43872 tcp:43872`, a host capture line and an Android first-frame presentation. Remove device identifiers before sharing diagnostic text.

## Stop, start or remove the host

To restart a loaded agent after approving capture, run

```sh
launchctl kickstart -k "gui/$(id -u)/com.keyreative.porta.host"
```

To stop the host and release its session-scoped virtual display, run

```sh
launchctl bootout "gui/$(id -u)/com.keyreative.porta.host"
```

To start a stopped agent again while signed in, run

```sh
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/com.keyreative.porta.host.plist"
```

To remove the matching reverse tunnel manually after stopping the agent, check the mapping above, then run `adb -s YOUR_USB_SERIAL reverse --remove tcp:43872`. For complete removal, use **Uninstall.command** from the setup archive. [Uninstall instructions](../README.md#uninstall)
