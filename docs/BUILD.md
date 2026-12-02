# Build Porta v0.2.0

Run these commands on an Apple silicon Mac from the repository root. The Mac host uses AppKit, CoreGraphics, ScreenCaptureKit, VideoToolbox, Network, IOKit and CryptoKit. The Android receiver uses the Android framework, MediaCodec, Android Keystore and Kotlin's standard library. The two binaries communicate over a serial-scoped ADB reverse connection.

## Dependencies

| Tool | Tested version or package | Purpose |
|---|---|---|
| Apple Command Line Tools | Apple Swift 6.4 and the macOS SDK | Swift compiler, Apple frameworks, codesign and packaging |
| JDK | Eclipse Temurin 17 | Kotlin compiler, D8 and APK signing |
| Kotlin command-line compiler | 2.0.21, official distribution including the license directory | Kotlin classes and standard library |
| Android SDK | Platform API 35 and Build Tools 35.0.0 | android.jar, aapt2, D8, zipalign and apksigner |
| Android SDK Platform-Tools | ADB 37.0.1 used during commissioning | Installation, pairing and USB transport at runtime |

Install Apple's tools with `xcode-select --install`. Install a JDK 17 and extract JetBrains' Kotlin compiler distribution. Set `KOTLIN_HOME` to the directory containing `bin/kotlinc`. Install Google's SDK command-line tools, review its license, then use its SDK Manager. [Temurin JDK](https://adoptium.net/temurin/releases/?version=17) · [Kotlin compiler v2.0.21](https://github.com/JetBrains/kotlin/releases/tag/v2.0.21) · [Android command-line tools](https://developer.android.com/studio#command-tools) · [SDK license](https://developer.android.com/studio/terms)

```sh
export JAVA_HOME="$(/usr/libexec/java_home -v 17)"
export ANDROID_HOME="$HOME/Library/Android/sdk"
export KOTLIN_HOME="/absolute/path/to/kotlinc"
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$ANDROID_HOME" \
  "platforms;android-35" "build-tools;35.0.0" "platform-tools"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
```

## Compile and package

```sh
bash scripts/build-host.sh
bash scripts/build-android.sh
bash tests/run.sh
bash scripts/package.sh
cd dist
shasum -a 256 -c SHA256SUMS
```

The Swift build targets `arm64-apple-macos14.0`. It assembles **Porta Host.app**, embeds its icon and license notices, signs the app, verifies it and archives it from a temporary directory. The default signature is ad hoc. To supply a local signing identity, set `PORTA_SIGN_IDENTITY` before building. Notarization is a separate release process.

The Android build compiles Kotlin, packages resources and licenses, converts the classes and Kotlin runtime to DEX, aligns the APK, signs it and verifies the result. It targets API 34 and requires API 30 or later. The first build generates a local PKCS#12 signing key and password file in `~/Library/Application Support/Porta Signing`. Back these files up privately to sign compatible updates. To choose a different private directory set `PORTA_KEY_DIR`. Android requires the same signer to upgrade an installed app. Switching signers requires uninstalling the previous receiver and pairing the new installation.

The release files are **Porta-Setup.zip**, **Porta-Host-macOS.zip**, **Porta-Display.apk** and **SHA256SUMS**. Once the local tools are provisioned, compilation and packaging work offline. To regenerate the platform icon sizes from the supplied PNG sources, run `bash scripts/build-icons.sh` before compiling.

## Source and transport

| Path | Purpose |
|---|---|
| `host/` | Mac login agent, status menu, physical or virtual display selection, session authentication and frame delivery |
| `host/upstream/` | Adapted capture, encoder, virtual display and logging code |
| `android/src/` | Landscape receiver, reconnect UI, MediaCodec decoder and key enrollment |
| `artwork/`, `android/res/` | Mac and Android artwork and compiled icon assets |
| `scripts/` | Build, package, install, pair and remove Porta |

Porta Host listens on `127.0.0.1:43872`. Setup records one USB serial, the path to adb and the tablet's public verification key in a per-user plist. The host restores the matching reverse port for that tablet. The private key stays in Android Keystore and signs a fresh host challenge before capture starts. ADB debugging grants broader device access, so authorize only computers you trust. No Mac password is stored.

With a physical monitor attached, Mirror preserves the source aspect ratio and scales down to fit within 1920 × 1200. Extend creates a separate 1920 × 1200 display with its own stable identity and captures its display ID. Desktop arrangement is managed by macOS. With the monitor disconnected, the host requests a 1920 × 1200 virtual primary at 60 Hz for the current user session. The receiver tries hardware HEVC and falls back to H.264. The active session owns its virtual display. Changing desk mode or moving between a physical-monitor setup and travel mode ends the stream and lets the foreground receiver reconnect. After a lock, a paired receiver can receive five-byte status records in place of the initial video configuration. Status records use codec zero, width zero and a final field of 1 (locked) or 2 (inactive). The receiver acknowledges each record with control byte 3. The host sends the normal video configuration once the session becomes available. [Source review and licenses](SOURCE-REVIEW.md)
