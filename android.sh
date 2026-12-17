#!/bin/bash
set -eu
cd "$(dirname "$0")"
sdk=${ANDROID_HOME:-$HOME/Library/Android/sdk}
tools=$sdk/build-tools/35.0.0
lib=$sdk/platforms/android-35/android.jar
mkdir -p build/classes dist
test -f build/zxing.jar || curl -fsSL https://repo.maven.apache.org/maven2/com/google/zxing/core/3.5.3/core-3.5.3.jar -o build/zxing.jar
echo '8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82  build/zxing.jar' | shasum -a 256 -c -
bash offline.sh
javac --release 11 -encoding UTF-8 -cp "$lib:build/zxing.jar:build/jna.jar:build/vosk.jar" -d build/classes android/src/pad/voice/*.java
jar cf build/app.jar -C build/classes .
"$tools/d8" --min-api 28 --lib "$lib" --output build build/app.jar build/zxing.jar build/jna.jar build/vosk.jar
"$tools/aapt2" compile --dir android/res -o build/res.zip
"$tools/aapt2" link -A android/assets -I "$lib" --manifest android/AndroidManifest.xml -o build/base.apk build/res.zip
(cd build && zip -qr base.apk classes.dex lib && zip -q0 base.apk assets/cn.zip)
"$tools/zipalign" -f 4 build/base.apk build/aligned.apk
key=$HOME/.android/debug.keystore
if [ ! -f "$key" ]; then
 key=build/debug.keystore
 test -f "$key" || keytool -genkeypair -keystore "$key" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -validity 3650 -dname CN=AndroidDebug
fi
"$tools/apksigner" sign --ks "$key" --ks-pass pass:android --out dist/VibeKeyMobile.apk build/aligned.apk
"$tools/apksigner" verify dist/VibeKeyMobile.apk
