#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=dist/VoicePad.app/Contents
mkdir -p "$app/MacOS" build
cat > "$app/Info.plist" <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>VoicePad</string>
<key>CFBundleIdentifier</key><string>pad.voice.mac</string>
<key>CFBundleName</key><string>VoicePad</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>LSUIElement</key><true/>
<key>NSLocalNetworkUsageDescription</key><string>接收已配对手机的文字与快捷键</string>
</dict></plist>
PLIST
swiftc -module-cache-path "$PWD/build/cache" -O mac/main.swift -o "$app/MacOS/VoicePad"
codesign --force --sign - dist/VoicePad.app
codesign --verify --strict dist/VoicePad.app
ditto -c -k --keepParent dist/VoicePad.app dist/VoicePad-Mac.zip
