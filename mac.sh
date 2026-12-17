#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=dist/VibeKeyMobile.app/Contents
mkdir -p "$app/MacOS" "$app/Resources" build/VibeKeyMobile.iconset
for n in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    sips -z "$((n*scale))" "$((n*scale))" artwork/mac.png --out "build/VibeKeyMobile.iconset/icon_${n}x${n}${suffix}.png" > /dev/null
  done
done
iconutil -c icns build/VibeKeyMobile.iconset -o "$app/Resources/VibeKeyMobile.icns"
cat > "$app/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>VibeKeyMobile.icns</string>
<key>CFBundleExecutable</key><string>VibeKeyMobile</string>
<key>CFBundleIdentifier</key><string>pad.voice.mac</string>
<key>CFBundleName</key><string>Vibe Key Mobile</string>
<key>CFBundleDisplayName</key><string>Vibe Key Mobile</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundleShortVersionString</key><string>0.5</string>
<key>LSUIElement</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>Receive text and shortcuts from your paired phone.</string>
</dict></plist>
PLIST
for locale in en zh-Hans zh-Hant ja ko es pt fr de ru; do
  mkdir -p "$app/Resources/$locale.lproj"
  cp "mac/Resources/$locale.lproj/"*.strings "$app/Resources/$locale.lproj/"
done
# WhisperKit 1.1.1. No model files are included in the application.
test -f build/argmax.tar.gz || curl -fLsS --retry 2 https://codeload.github.com/argmaxinc/argmax-oss-swift/tar.gz/1bbc57cb7fe6410248a685b1c5a3c6d56adc2ed4 -o build/argmax.tar.gz
echo '71bc84341a8e69ddb3954c64744c5294607db3db43f9d0b309e96a5d7b17b429  build/argmax.tar.gz' | shasum -a 256 -c -
mkdir -p build/argmax
tar -xf build/argmax.tar.gz --strip-components=1 -C build/argmax
swift build --scratch-path build/swift -c release -j 4
cp build/swift/release/VibeKeyMobile "$app/MacOS/VibeKeyMobile"
cp build/argmax/LICENSE "$app/Resources/WhisperKit-LICENSE.txt"
codesign --force --sign - dist/VibeKeyMobile.app
codesign --verify --strict dist/VibeKeyMobile.app
cp VibeKeyMobile-{WiFi,USB}.command dist/
ditto -c -k --keepParent dist/VibeKeyMobile.app dist/VibeKeyMobile-Mac.zip
