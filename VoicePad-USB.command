#!/bin/bash
set -eu
adb="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
if [[ ! -x "$adb" ]]; then adb="$(command -v adb || true)"; fi
if [[ ! -x "$adb" ]]; then echo "未找到 Android SDK platform-tools 中的 adb。"; exit 1; fi
target=(-d)
if [[ "${1:-}" == --test-emulator ]]; then target=(-e); fi
function device_adb() { "$adb" "${target[@]}" "$@"; }
if ! device_adb get-state >/dev/null 2>&1; then
    echo "请用数据线连接一台已开启 USB 调试的 Android 手机，并在手机上确认这台 Mac 的授权。"
    exit 1
fi
if ! /usr/bin/nc -z -w 1 127.0.0.1 39681; then echo "请先启动 Mac 上的 VoicePad。"; exit 1; fi
if ! device_adb reverse --no-rebind tcp:39681 tcp:39681; then
    echo "无法建立转发，请检查是否已有其他程序使用此端口。"; exit 1
fi
function disconnect_voicepad() { device_adb reverse --remove tcp:39681 >/dev/null 2>&1 || true; }
trap disconnect_voicepad EXIT
trap 'exit 0' INT TERM HUP
echo "USB 通道已建立。首次使用请用声键扫描弹窗中的二维码。"
if [[ "${1:-}" != --test-emulator ]]; then
/usr/bin/swift - <<'SWIFT'
import Cocoa
import CoreImage
let path=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/VoicePad/pairing")
guard let key=try? Data(contentsOf:path),key.count==32 else { print("找不到声键配对信息，请先启动 Mac 端。");exit(1) }
let data=Data(("127.0.0.1|"+key.base64EncodedString()).utf8)
let qr=CIFilter(name:"CIQRCodeGenerator",parameters:["inputMessage":data])!.outputImage!.transformed(by:CGAffineTransform(scaleX:7,y:7))
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let dialog=NSAlert()
dialog.messageText="声键 · USB 配对"
dialog.informativeText="在手机上选择「配对 Mac → 扫码配对」。已配对此 USB 地址可直接关闭弹窗。请勿分享二维码。"
let view=NSImageView(frame:NSRect(x:0,y:0,width:qr.extent.width+56,height:qr.extent.height+56))
view.wantsLayer=true
view.layer?.backgroundColor=NSColor.white.cgColor
let image=NSImage(size:qr.extent.size)
image.addRepresentation(NSCIImageRep(ciImage:qr))
view.image=image
dialog.accessoryView=view
dialog.addButton(withTitle:"隐藏二维码，保持 USB 连接")
app.activate(ignoringOtherApps:true)
dialog.runModal()
SWIFT
fi
echo "保持终端窗口打开，按回车可断开 USB 转发。切回 Wi-Fi 请重新扫描 Mac 菜单栏二维码。"
read -r line
