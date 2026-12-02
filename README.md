<p align="center"><img src="artwork/mac-app-icon.png" width="120" alt="Porta icon showing a Mac mini connected to a tablet"></p>

# Porta

**Your display. Anywhere.**

A Keyreative Studio product · v0.3.1

Use an Android tablet as the screen for an Apple silicon Mac over USB or paired Wi-Fi. At your desk, mirror the main screen or give the tablet its own 1920 × 1200 desktop. On the road, unplug the monitor and the tablet becomes the Mac's primary desktop. Your keyboard and mouse stay paired with the Mac.

On the tested M4 Mac mini and Lenovo Tab 6, the desktop appeared after blind FileVault authentication, including a cold boot where the USB cable was plugged in **after login**. Everyday use works offline. The first picture you can expect is the **logged-in desktop**. Keep a monitor available for initial setup and permission prompts. [Hardware and test results](docs/TESTING.md)

## Download

[Version history](CHANGELOG.md)

| Download | Contents |
|---|---|
| **[Porta Setup for Mac](https://github.com/keyreativestudio/Porta/releases/download/v0.3.1/Porta-Setup.zip)** | Start here. Includes both apps, pairing, login setup, uninstaller and guides. |
| [Porta Display APK](https://github.com/keyreativestudio/Porta/releases/download/v0.3.1/Porta-Display.apk) | Android receiver for manual sideloading. |
| [Porta Host for macOS](https://github.com/keyreativestudio/Porta/releases/download/v0.3.1/Porta-Host-macOS.zip) | Standalone Apple silicon app bundle. Use the setup archive for first-time pairing. |
| [SHA-256 checksums](https://github.com/keyreativestudio/Porta/releases/download/v0.3.1/SHA256SUMS) | Run `shasum -a 256 Porta-Setup.zip` and compare the result to its entry. |

## Wireless setup

On Android 11 or later, enable **Developer options → Wireless debugging**. Connect both devices to the same trusted Wi-Fi. Choose **Pair device with pairing code** and use the address and pairing port shown on the tablet:

```sh
adb pair ADDRESS:PAIRING_PORT
adb devices -l
./Install.command --wifi YOUR_ADB_TLS_SERVICE_ID
```

Enter the pairing code at the adb prompt. Select the connected service ID ending in `._adb-tls-connect._tcp`. Porta uses ADB's TLS discovery and requires working mDNS. Keep Wireless debugging enabled during use. The same Porta Display app supports Mirror and Extend. Rerun Install.command with USB attached to return to wired setup. [Android wireless debugging](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi)

**Wallpaper credit.** Ember Ridge is original vector artwork for Porta by Keyreative Studio, distributed under the repository MIT license. It appears when the paired Mac confirms a locked session. [Wallpaper source](android/res/drawable/ember_ridge.xml)

Select **Quit Porta Host** in the Mac menu bar to stop streaming for the current session. Open Porta Host in Applications to resume, or it starts again at the next login.

## What you need

| Component | Requirement |
|---|---|
| Mac | Apple silicon, macOS 14 or later, a user account with permission to record its screen, and **adb** from Android SDK Platform-Tools on the internal drive. |
| Tablet | Android 11 or later, USB debugging, and a hardware HEVC or H.264 decoder capable of the stream resolution. The app opens in landscape. |
| Desk setup | A USB **data** cable, a keyboard and mouse connected to the Mac, and a regular monitor for the first installation. |

The version minimums are build targets. The hardware report lists the combination tested. Headless mode uses Apple's undocumented `CGVirtualDisplay` interface, so verify your setup again after a macOS upgrade. Running the downloadable apps requires neither a JDK nor Xcode.

## First installation

1. **Prepare the Mac.** Keep the monitor connected and sign in. In Terminal run `adb version`. If the command is missing, install Google's Platform-Tools and add its directory to your PATH. With Homebrew you can run `brew install --cask android-platform-tools`. [Google downloads](https://developer.android.com/tools/releases/platform-tools) · [Homebrew package](https://formulae.brew.sh/cask/android-platform-tools)
2. **Authorize the tablet.** Enable Developer options by tapping **Build number** seven times, then enable **USB debugging**. Connect the unlocked tablet by USB. Run `adb devices -l` on the Mac and accept the debugging prompt on the tablet for this computer. The device should show `device`. [Android device setup](https://developer.android.com/studio/run/device)
3. **Install and pair.** Download and extract **Porta-Setup.zip** on the Mac. Open the extracted **Porta-Setup** folder and run **Install.command**. It installs Porta Display on the tablet, enrolls its key, installs Porta Host in your user Applications folder and registers it to start at login. No sudo is needed. To choose among several USB devices, run the following from the extracted folder, replacing `YOUR_USB_SERIAL` with the entry from step 2.

   ```sh
   ./Install.command YOUR_USB_SERIAL
   ```

4. **Allow screen capture.** In **System Settings → Privacy & Security → Screen & System Audio Recording** (or **Screen Recording**), enable **Porta Host**. If necessary, use **+** and select `~/Applications/Porta Host.app`. If prompted to restart the app, allow it. The download uses an ad-hoc Mac signature and has no Apple notarization. If Gatekeeper blocks a copy you have verified and trust, review its **Open Anyway** option in Privacy & Security. You can also build from source. [Apple's guide to opening downloaded apps](https://support.apple.com/en-us/102445) · [Build instructions](docs/BUILD.md)
5. **Check the picture.** Open **Porta Display** on the unlocked tablet and leave it in the foreground. Move the Mac pointer and type in a text field. In the Mac menu bar, the display icon shows the connection state, active mode and resolution. Keep the monitor nearby through the first restart to handle any outstanding permissions.

### Sideload just the APK

The setup installer handles this automatically. To install the APK separately, run these commands from its download directory, substituting the tablet's USB serial.

```sh
adb devices -l
adb -s YOUR_USB_SERIAL install -r Porta-Display.apk
```

You can also download the APK directly on Android, open it in Downloads, and allow **Install unknown apps** for that browser or file manager if prompted. Open **Porta Display**, then run the Mac setup once to pair it. Pairing uses a key generated by the tablet.

## Using the tablet as a second display

1. Connect the Mac to its monitor and open **Porta Display** on the USB tablet.
2. Click the **Porta Host** display icon in the Mac menu bar. Under **Tablet Mode**, select **Extend**. The receiver reconnects to a separate 1920 × 1200 desktop. The physical monitor stays primary.
3. In **System Settings → Displays → Arrange**, position **Porta Display** where the tablet sits on your desk. Drag a window across that edge to move it to the tablet.
4. Select **Mirror** to see a copy of your main screen again. Mirror is the initial setting. Porta saves your choice for the next session. When the last physical monitor disconnects, both settings use **Travel** mode automatically.

## When you lock the Mac

With both v0.2.0 apps, the tablet can show **Mac is locked** after the paired host confirms the lock. Porta ends desktop capture, reconnects to the host once and waits on USB. Unlock on the Mac with Touch ID or your normal password. The host checks for an available session every two seconds and restarts the selected display mode. A sleeping Mac or disconnected cable can still leave the tablet waiting for a connection.

The tablet displays a status message during lock. Touch ID, password entry, the macOS authentication screen and FileVault preboot stay on the Mac. Both apps must be upgraded for the new lock message.

## Using Porta away from your desk

1. Connect the tablet and open Porta Display. You can also attach it after the Mac has started.
2. Power on the Mac. Authenticate with its paired keyboard using the login sequence you rehearsed with a monitor. FileVault and the system login window precede the user agent. If you are unsure which screen has focus, reconnect the monitor before entering your password.
3. After login, the host starts, restores the USB tunnel and streams automatically. The owner observed about **30–60 seconds from password entry** on the tested setup. Use the Mac keyboard and mouse as usual. The tablet carries video and the visible pointer. Audio and touchscreen input are outside this release.
4. When the USB cable is reseated, leave the tablet app open while it retries. **Reconnect** restarts the attempt immediately. Reconnect a physical monitor to return to your saved Mirror or Extend mode.

## Uninstall

With the paired tablet connected and unlocked, open **Uninstall.command** in the extracted Porta-Setup folder, or run the following there.

```sh
./Uninstall.command
```

From a source checkout the equivalent is `bash scripts/uninstall.sh`. This stops the user agent, releases the virtual display, removes the login item and installed app, and removes Porta's matching USB tunnel, Android app and pairing file. If the tablet is away, the Mac host is removed immediately. Reconnect it and rerun the command to finish tablet cleanup.

To remove only the tablet app, run `adb -s YOUR_USB_SERIAL uninstall com.keyreative.porta.display`. A reinstall generates a fresh pairing key. Run setup again afterward. Diagnostic logs stay in `~/Library/Logs/Porta`. You can delete that folder and remove Porta Host's Screen Recording entry in System Settings. Platform-Tools is a shared dependency and stays installed.

## Troubleshooting and development

- **Black screen, lost USB, or permission prompts?** Connect a monitor to the Mac and use the recovery guide to check pairing, permissions and both logs. [Recovery guide](docs/RECOVERY.md)
- **Evaluating hardware for travel?** See the tested Mac and tablet, observed startup sequence, measured frame rates and outstanding trials. [Test report](docs/TESTING.md)
- **Building or contributing?** See the pinned tools, source layout, signing and packaging instructions. For a hardware report, include Mac model and macOS version, tablet model and Android version, cable type, monitor state, and what appeared after login. Omit device serials and private logs. [Build guide](docs/BUILD.md) · [GitHub issues](https://github.com/keyreativestudio/Porta/issues)

## Developer and credits

Developed by **Keyreative Studio** and published by Ozair Ahmed. [Keyreative Studio](https://keyreative.com/) · [Studio on GitHub](https://github.com/keyreativestudio)

Porta adapts screen capture, virtual display, video encoding and Android decoding code from **Use That Screen** by **Yahya Efe Kuruçay**. Its MIT notice ships in both apps. The source review identifies each retained file and the other projects evaluated during development. [Upstream revision](https://github.com/efekurucay/usethatscreen/tree/bf13c8a4469a1da479edbbffb0dfc8b557d1b4bc) · [Upstream license](licenses/UseThatScreen-MIT.txt) · [Source review](docs/SOURCE-REVIEW.md)

Porta's source is available under the MIT License. The APK includes the Kotlin runtime and its applicable notices. [Porta license](LICENSE)
