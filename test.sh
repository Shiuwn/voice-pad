#!/bin/bash
set -eu
cd "$(dirname "$0")"
javac -encoding UTF-8 -d build/test android/src/pad/voice/Link.java tests/Check.java
dist/VoicePad.app/Contents/MacOS/VoicePad --simulate &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
sleep 1
kill -0 "$pid"
java -ea -cp build/test pad.voice.Check
