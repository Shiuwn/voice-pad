#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=dist/VoicePad.app/Contents
mkdir -p "$app/MacOS" "$app/Resources" build/VoicePad.iconset
for n in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    sips -z "$((n*scale))" "$((n*scale))" artwork/mac.png --out "build/VoicePad.iconset/icon_${n}x${n}${suffix}.png" > /dev/null
  done
done
iconutil -c icns build/VoicePad.iconset -o "$app/Resources/VoicePad.icns"
cat > "$app/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>VoicePad.icns</string>
<key>CFBundleExecutable</key><string>VoicePad</string>
<key>CFBundleIdentifier</key><string>pad.voice.mac</string>
<key>CFBundleName</key><string>VoicePad</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundleShortVersionString</key><string>0.5</string>
<key>LSUIElement</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>接收已配对手机的文字与快捷键</string>
</dict></plist>
PLIST
# WhisperKit 1.1.1. No model files are included in the application.
test -f build/argmax.tar.gz || curl -fLsS --retry 2 https://codeload.github.com/argmaxinc/argmax-oss-swift/tar.gz/1bbc57cb7fe6410248a685b1c5a3c6d56adc2ed4 -o build/argmax.tar.gz
echo '71bc84341a8e69ddb3954c64744c5294607db3db43f9d0b309e96a5d7b17b429  build/argmax.tar.gz' | shasum -a 256 -c -
mkdir -p build/argmax
tar -xf build/argmax.tar.gz --strip-components=1 -C build/argmax
swift build --scratch-path build/swift -c release -j 4
cp build/swift/release/VoicePad "$app/MacOS/VoicePad"
cp build/argmax/LICENSE "$app/Resources/WhisperKit-LICENSE.txt"
codesign --force --sign - dist/VoicePad.app
codesign --verify --strict dist/VoicePad.app
cp VoicePad-WiFi.command dist/
ditto -c -k --keepParent dist/VoicePad.app dist/VoicePad-Mac.zip
