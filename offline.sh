#!/bin/bash
set -eu
mkdir -p build/assets
cd build
test -f cn.zip || curl -fsSL https://alphacephei.com/vosk/models/vosk-model-small-cn-0.22.zip -o cn.zip
test -f vosk.aar || curl -fsSL https://repo.maven.apache.org/maven2/com/alphacephei/vosk-android/0.3.47/vosk-android-0.3.47.aar -o vosk.aar
test -f jna.aar || curl -fsSL https://repo.maven.apache.org/maven2/net/java/dev/jna/jna/5.14.0/jna-5.14.0.aar -o jna.aar
shasum -a 256 -c - <<'HASH'
3af8b0e7e0f835ae9d414ce5df580237a3cfb08d586c9fbbb0f7ff29ad5b14ba  cn.zip
81a8b9afc65f9d6b205338c25908af8de0ff8411a00985104c9d83fffdfab380  jna.aar
e3b82bb877753569f5e5f007807e4bc6165c34ba04e772d1df93552af0d27ffa  vosk.aar
HASH
for a in vosk jna; do
 unzip -p "$a.aar" classes.jar > "$a.jar"
 unzip -oq "$a.aar" 'jni/arm64-v8a/*' 'jni/armeabi-v7a/*' 'jni/x86*/*'
done
mkdir -p lib
cp -R jni/* lib/
cp cn.zip assets/
