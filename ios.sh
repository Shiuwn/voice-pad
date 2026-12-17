#!/bin/bash
set -eu
cd "$(dirname "$0")"
sim=${SIMULATOR:-$(xcrun simctl list devices available -j | python3 -c 'import sys,json; d=[x for g in json.load(sys.stdin)["devices"].values() for x in g if x["name"].startswith("iPhone")];print(next((x for x in d if x["state"]=="Booted"),d[-1])["udid"])')}
xcrun simctl bootstatus "$sim" -b
mkdir -p dist
args=(-project ios/VibeKeyMobile.xcodeproj -scheme VibeKeyMobile -configuration Debug -destination "platform=iOS Simulator,id=$sim" -derivedDataPath "$PWD/build/ios")
if [[ "${1:-}" == test ]]; then
  dist/VibeKeyMobile.app/Contents/MacOS/VibeKeyMobile --simulate &
  pid=$!
  trap 'kill "$pid" 2>/dev/null || true' EXIT
  sleep 1
  kill -0 "$pid"
  xcodebuild "${args[@]}" -parallel-testing-enabled NO test
else
  xcodebuild "${args[@]}" build
  app=build/ios/Build/Products/Debug-iphonesimulator/VibeKeyMobile.app
  xcrun simctl install "$sim" "$app"
  xcrun simctl launch --terminate-running-process "$sim" pad.voice.ios
  ditto -c -k --keepParent "$app" dist/VibeKeyMobile-iPhone-Simulator.zip
fi
