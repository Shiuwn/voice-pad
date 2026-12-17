#!/bin/bash
set -eu
cd "$(dirname "$0")"
if ! /usr/bin/nc -z -w 1 127.0.0.1 39681 2>/dev/null; then
  case "$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2p')" in
    *zh*) echo "请先打开已安装的 Mac 声键，再重新运行。" ;;
    *ja*) echo "Mac で Vibe Key Mobile を開いてください。" ;;
    *ko*) echo "Mac에서 Vibe Key Mobile을 여세요." ;;
    *es*) echo "Abre Vibe Key Mobile en el Mac." ;;
    *pt*) echo "Abra o Vibe Key Mobile no Mac." ;;
    *fr*) echo "Ouvrez Vibe Key Mobile sur le Mac." ;;
    *de*) echo "Vibe Key Mobile auf dem Mac öffnen." ;;
    *ru*) echo "Откройте Vibe Key Mobile на Mac." ;;
    *) echo "Open Vibe Key Mobile on the Mac and try again." ;;
  esac
  exit 1
fi
exec ./VibeKeyMobile.app/Contents/MacOS/VibeKeyMobile --wifi-pair
