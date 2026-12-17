#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

mode=${1:-debug}
case "$mode" in
  debug) output=dist/VibeKeyMobile-debug.apk ;;
  release)
    output=dist/VibeKeyMobile.apk
    signing_dir=${VIBE_SIGNING_DIR:-$HOME/.local/share/vibe-key-mobile/android}
    password_file=${VIBE_SIGNING_PASSWORD_FILE:-$HOME/.config/vibe-key-mobile/android-release.pass}
    for file in "$signing_dir/release.p12" "$signing_dir/release.lineage" "$password_file"; do
      if [[ ! -s "$file" || ! -r "$file" ]]; then
        echo "Missing release signing file: $file" >&2
        exit 1
      fi
    done
    # The lineage grants the website's 0.7 signer only the installed-data capability.
    lineage_sha256=2ef8f9a5205693d8c941478159ab0a0de0f34b41d31f19c5ab2c0d210307ab98
    if [[ $(shasum -a 256 < "$signing_dir/release.lineage") != "$lineage_sha256 "* ]]; then
      echo "Unexpected Android signing lineage" >&2
      exit 1
    fi
    ;;
  *) echo "Usage: bash android.sh [debug|release]" >&2; exit 2 ;;
esac

sdk=${ANDROID_HOME:-$HOME/Library/Android/sdk}
tools=$sdk/build-tools/${ANDROID_BUILD_TOOLS:-35.0.0}
lib=$sdk/platforms/android-${ANDROID_PLATFORM:-35}/android.jar
tool_path() { printf '%s\n' "$1"; }
aapt="$tools/aapt2"
align="$tools/zipalign"
dex=("$tools/d8")
signer=("$tools/apksigner")
classpath="$lib:build/zxing.jar:build/jna.jar:build/vosk.jar"
# In WSL the Windows SDK and JDK expect Windows paths and classpath separators.
if [[ -x "$tools/aapt2.exe" ]] && command -v wslpath >/dev/null; then
  tool_path() { wslpath -w "$1"; }
  aapt="$tools/aapt2.exe"
  align="$tools/zipalign.exe"
  dex=(java.exe -cp "$(tool_path "$tools/lib/d8.jar")" com.android.tools.r8.D8)
  signer=(java.exe -jar "$(tool_path "$tools/lib/apksigner.jar")")
  lib=$(tool_path "$lib")
  classpath="$lib;build/zxing.jar;build/jna.jar;build/vosk.jar"
  javac() { javac.exe "$@"; }
  jar() { jar.exe "$@"; }
  keytool() { keytool.exe "$@"; }
fi

mkdir -p build dist
work=$(mktemp -d build/android.XXXXXXXX)
trap 'rm -r -- "$work"' EXIT
mkdir "$work/classes"
test -f build/zxing.jar || curl -fsSL https://repo.maven.apache.org/maven2/com/google/zxing/core/3.5.3/core-3.5.3.jar -o build/zxing.jar
echo '8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82  build/zxing.jar' | shasum -a 256 -c -
bash offline.sh
javac --release 11 -encoding UTF-8 -cp "$classpath" -d "$work/classes" android/src/pad/voice/*.java
jar cf "$work/app.jar" -C "$work/classes" .
"${dex[@]}" --min-api 28 --lib "$lib" --output "$work" "$work/app.jar" build/zxing.jar build/jna.jar build/vosk.jar
"$aapt" compile --dir android/res -o "$work/res.zip"
"$aapt" link -A android/assets -I "$lib" --manifest android/AndroidManifest.xml -o "$work/base.apk" "$work/res.zip"
(cd "$work" && zip -q base.apk classes.dex)
(
  cd build
  zip -qr "${work#build/}/base.apk" lib
  zip -q0 "${work#build/}/base.apk" assets/cn.zip
)
"$align" -f 4 "$work/base.apk" "$work/aligned.apk"

if [[ $mode == release ]]; then
  # API 28 is our minimum. Keep the 0.7 upgrade path without signing with the old key.
  signing=(--ks "$(tool_path "$signing_dir/release.p12")" --ks-key-alias vibe-key-mobile
    --ks-pass "file:$(tool_path "$password_file")" --debuggable-apk-permitted false
    --lineage "$(tool_path "$signing_dir/release.lineage")" --rotation-min-sdk-version 28
    --v1-signing-enabled false --v2-signing-enabled false --v3-signing-enabled true)
else
  key=$HOME/.android/debug.keystore
  if [[ ! -f "$key" ]]; then
    key="$PWD/build/debug.keystore"
    test -f "$key" || keytool -genkeypair -keystore "$(tool_path "$key")" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -validity 3650 -dname CN=AndroidDebug
  fi
  signing=(--ks "$(tool_path "$key")" --ks-pass pass:android)
fi
"${signer[@]}" sign "${signing[@]}" --v4-signing-enabled false --out "$work/signed.apk" "$work/aligned.apk"
report=$("${signer[@]}" verify --verbose --print-certs "$work/signed.apk")
if [[ $mode == release ]]; then
  expected=e2e66fb98572cdbd54d84d072fbe5b7dfbd3db88efa69be476e210de078926cb
  if [[ $report != *"Signer #1 certificate SHA-256 digest: $expected"* ]]; then
    echo "Unexpected release certificate" >&2
    exit 1
  fi
fi
# Older builds produced a separate v4 signature that no longer matches this APK.
if [[ -f "$output.idsig" ]]; then mv "$output.idsig" "$work/previous.idsig"; fi
mv "$work/signed.apk" "$output"
echo "Verified $output"
