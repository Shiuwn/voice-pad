#!/bin/bash
set -eu
cd "$(dirname "$0")"
javac -encoding UTF-8 -d build/test android/src/pad/voice/{Link,Language,Vocabulary}.java android/tests/{VocabularyTest,LanguageTest}.java tests/Check.java
java -ea -cp build/test pad.voice.VocabularyTest
java -ea -cp build/test pad.voice.LanguageTest
dist/VibeKeyMobile.app/Contents/MacOS/VibeKeyMobile --simulate &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
sleep 1
kill -0 "$pid"
java -ea -cp build/test pad.voice.Check
