#!/bin/bash
set -eu
cd "$(dirname "$0")"
if ! /usr/bin/nc -z -w 1 127.0.0.1 39681 2>/dev/null; then
  echo "请先打开已安装的 Mac 声键，再重新运行。"
  exit 1
fi
exec ./VoicePad.app/Contents/MacOS/VoicePad --wifi-pair
