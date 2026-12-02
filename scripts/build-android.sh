#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export JAVA_HOME="${JAVA_HOME:-$(/usr/libexec/java_home -v 17)}"
export PATH="$JAVA_HOME/bin:$PATH"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
kotlin="${KOTLIN_HOME:?Set KOTLIN_HOME to the extracted Kotlin compiler directory. See docs/BUILD.md.}"
bt="$sdk/build-tools/35.0.0"
api="$sdk/platforms/android-35/android.jar"
build=$(mktemp -d); trap 'rm -rf "$build"' EXIT
mkdir -p dist "$build/dex" "$build/assets"
cp android/assets/* "$build/assets/"
cp LICENSE "$build/assets/Porta-MIT.txt"
cp "$kotlin/license/LICENSE.txt" "$build/assets/Kotlin-Apache-2.0.txt"
cp "$kotlin/license/NOTICE.txt" "$build/assets/Kotlin-NOTICE.txt"
for notice in gwt_license.txt guava_license.txt boost_LICENSE.txt; do
  cp "$kotlin/license/third_party/$notice" "$build/assets/"
done
"$kotlin/bin/kotlinc" android/src/*.kt -jvm-target 1.8 -classpath "$api" -d "$build/receiver.jar"
"$bt/d8" --release --min-api 30 --lib "$api" --output "$build/dex" "$build/receiver.jar" "$kotlin/lib/kotlin-stdlib.jar"
"$bt/aapt2" compile --dir android/res -o "$build/resources.zip"
"$bt/aapt2" link "$build/resources.zip" -I "$api" --manifest android/AndroidManifest.xml -A "$build/assets" -o "$build/base.apk"
(cd "$build/dex"; zip -q "$build/base.apk" classes*.dex)
"$bt/zipalign" -f 4 "$build/base.apk" "$build/aligned.apk"
keydir="${PORTA_KEY_DIR:-$HOME/Library/Application Support/Porta Signing}"
umask 077
mkdir -p "$keydir"
if [[ ! -f "$keydir/receiver.p12" ]]; then
  openssl rand -hex 32 > "$keydir/store.pass"
  keytool -genkeypair -noprompt -keystore "$keydir/receiver.p12" -storetype PKCS12 \
    -storepass:file "$keydir/store.pass" -alias porta -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=Porta Display"
fi
"$bt/apksigner" sign --ks "$keydir/receiver.p12" --ks-pass "file:$keydir/store.pass" --out "$build/Porta-Display.apk" "$build/aligned.apk"
"$bt/apksigner" verify --verbose "$build/Porta-Display.apk"
cp "$build/Porta-Display.apk" dist/
