#!/bin/bash
set -eu
language="$(defaults read -g AppleLanguages 2>/dev/null | sed -n '2p')"
function local_message() {
    case "$language" in
        *zh*) echo "$1" ;;
        *ja*) echo "$3" ;;
        *ko*) echo "$4" ;;
        *es*) echo "$5" ;;
        *pt*) echo "$6" ;;
        *fr*) echo "$7" ;;
        *de*) echo "$8" ;;
        *ru*) echo "$9" ;;
        *) echo "$2" ;;
    esac
}
adb="${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb"
if [[ ! -x "$adb" ]]; then adb="$(command -v adb || true)"; fi
if [[ ! -x "$adb" ]]; then local_message "未找到 Android SDK platform-tools 中的 adb。" "Cannot find adb in the Android SDK platform-tools." "Android SDK の adb がありません。" "Android SDK adb를 찾을 수 없습니다." "Falta adb del SDK de Android." "adb do Android SDK não encontrado." "adb du SDK Android introuvable." "adb im Android SDK fehlt." "Не найден adb из Android SDK."; exit 1; fi
target=(-d)
if [[ "${1:-}" == --test-emulator ]]; then target=(-e); fi
function device_adb() { "$adb" "${target[@]}" "$@"; }
if ! device_adb get-state >/dev/null 2>&1; then
    local_message "请用数据线连接一台已开启 USB 调试的 Android 手机，并在手机上确认这台 Mac 的授权。" "Connect one Android phone with USB debugging enabled. Authorize this Mac on the phone." "USB デバッグを有効にした Android を1台接続し、この Mac を許可してください。" "USB 디버깅을 켠 Android 한 대를 연결하고 이 Mac을 승인하세요." "Conecta un Android con depuración USB y autoriza este Mac." "Conecte um Android com depuração USB e autorize este Mac." "Connectez un Android avec débogage USB et autorisez ce Mac." "Ein Android-Gerät mit USB-Debugging anschließen und diesen Mac autorisieren." "Подключите Android с отладкой USB и разрешите доступ Mac."
    exit 1
fi
if ! /usr/bin/nc -z -w 1 127.0.0.1 39681; then local_message "请先启动 Mac 上的声键。" "Open Vibe Key Mobile on this Mac first." "Mac で Vibe Key Mobile を開いてください。" "Mac에서 Vibe Key Mobile을 여세요." "Abre Vibe Key Mobile en el Mac." "Abra o Vibe Key Mobile no Mac." "Ouvrez Vibe Key Mobile sur le Mac." "Vibe Key Mobile auf dem Mac öffnen." "Откройте Vibe Key Mobile на Mac."; exit 1; fi
if ! device_adb reverse --no-rebind tcp:39681 tcp:39681; then
    local_message "无法建立转发，请检查是否已有其他程序使用此端口。" "Cannot forward the port. Check if another program is using it." "転送失敗。ポートを確認してください。" "전달 실패. 포트를 확인하세요." "Error de redirección. Revisa el puerto." "Falha no redirecionamento. Confira a porta." "Échec de redirection. Vérifiez le port." "Weiterleitung fehlgeschlagen. Port prüfen." "Ошибка перенаправления. Проверьте порт."; exit 1
fi
function disconnect_voicepad() { device_adb reverse --remove tcp:39681 >/dev/null 2>&1 || true; }
trap disconnect_voicepad EXIT
trap 'exit 0' INT TERM HUP
local_message "USB 通道已建立。首次使用请用声键扫描弹窗中的二维码。" "USB forwarding started. For initial pairing, scan the QR code with Vibe Key Mobile." "USB 接続中。初回は QR をスキャンしてください。" "USB 연결됨. 처음에는 QR을 스캔하세요." "USB activo. Para enlazar escanea el QR." "USB ativo. Para parear escaneie o QR." "USB actif. Scannez le QR pour jumeler." "USB aktiv. Zum Koppeln QR-Code scannen." "USB активен. Для сопряжения отсканируйте QR-код."
if [[ "${1:-}" != --test-emulator ]]; then
/usr/bin/swift - <<'SWIFT'
import Cocoa
import CoreImage
func tr(_ zh:String, _ en:String, _ others:[String]) -> String {
    let language = Locale.preferredLanguages.first ?? "en"
    if language.hasPrefix("zh-Hant") {return zh.applyingTransform(StringTransform("Hans-Hant"), reverse:false) ?? zh}
    if language.hasPrefix("zh") {return zh}
    if let index = ["ja","ko","es","pt","fr","de","ru"].firstIndex(where:{language.hasPrefix($0)}) {return others[index]}
    return en
}
let path=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/VoicePad/pairing")
guard let key=try? Data(contentsOf:path),key.count==32 else { print(tr("找不到声键配对信息，请先启动 Mac 端。", "No pairing key found. Open Vibe Key Mobile on the Mac first.", ["Mac で Vibe Key Mobile を開いてください。", "Mac에서 Vibe Key Mobile을 여세요.", "Abre Vibe Key Mobile en el Mac.", "Abra o Vibe Key Mobile no Mac.", "Ouvrez Vibe Key Mobile sur le Mac.", "Vibe Key Mobile auf dem Mac öffnen.", "Откройте Vibe Key Mobile на Mac."]));exit(1) }
let data=Data(("127.0.0.1|"+key.base64EncodedString()).utf8)
let qr=CIFilter(name:"CIQRCodeGenerator",parameters:["inputMessage":data])!.outputImage!.transformed(by:CGAffineTransform(scaleX:7,y:7))
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let dialog=NSAlert()
dialog.messageText=tr("声键 · USB 配对", "Vibe Key Mobile · USB pairing", ["USB ペアリング", "USB 페어링", "Enlace USB", "Pareamento USB", "Jumelage USB", "USB-Kopplung", "Сопряжение по USB"])
dialog.informativeText=tr("在手机上选择「配对电脑 → 扫码配对」。已配对此 USB 地址可直接关闭弹窗。请勿分享二维码。", "Choose Pair computer, then Scan QR code on your phone. Close this dialog if USB is already paired. Keep this code private.", ["スマホで QR をスキャン。ペアリング済みなら閉じてください。コードを共有しないでください。", "휴대폰으로 QR을 스캔하세요. 이미 연결된 경우 닫으세요. 코드를 공유하지 마세요.", "Escanea el QR con el móvil. Cierra si ya está enlazado. No compartas el código.", "Escaneie o QR com o celular. Feche se já pareado. Não compartilhe o código.", "Scannez le QR avec le téléphone. Fermez si déjà jumelé. Ne partagez pas le code.", "QR-Code mit dem Handy scannen. Bei bestehender Kopplung schließen. Code geheim halten.", "Отсканируйте QR-код телефоном. Если уже сопряжено, закройте окно. Не делитесь кодом."])
let view=NSImageView(frame:NSRect(x:0,y:0,width:qr.extent.width+56,height:qr.extent.height+56))
view.wantsLayer=true
view.layer?.backgroundColor=NSColor.white.cgColor
let image=NSImage(size:qr.extent.size)
image.addRepresentation(NSCIImageRep(ciImage:qr))
view.image=image
dialog.accessoryView=view
dialog.addButton(withTitle:tr("隐藏二维码，保持 USB 连接", "Hide QR code and stay connected", ["QR を隠し USB 接続を維持", "QR 숨기고 USB 연결 유지", "Ocultar QR y mantener USB", "Ocultar QR e manter USB", "Masquer le QR et garder USB", "QR ausblenden und USB aktiv lassen", "Скрыть QR и оставить USB подключённым"]))
app.activate(ignoringOtherApps:true)
dialog.runModal()
SWIFT
fi
local_message "保持终端窗口打开，按回车可断开 USB 转发。切回 Wi-Fi 请重新扫描 Mac 菜单栏二维码。" "Keep Terminal open. Press Return to disconnect. Scan the Mac menu QR code to switch back to Wi-Fi." "ターミナルを開いたままにしてください。Return で切断。Wi-Fi は Mac メニューの QR をスキャン。" "터미널을 열어 두세요. Return으로 연결 해제. Wi-Fi는 Mac 메뉴의 QR을 스캔하세요." "Deja Terminal abierto. Intro desconecta. Para Wi-Fi escanea el QR del menú del Mac." "Mantenha o Terminal aberto. Return desconecta. Para Wi-Fi escaneie o QR do menu do Mac." "Gardez Terminal ouvert. Retour déconnecte. Pour le Wi-Fi, scannez le QR du menu du Mac." "Terminal offen lassen. Eingabetaste trennt USB. Für WLAN QR-Code im Mac-Menü scannen." "Не закрывайте Терминал. Return отключит USB. Для Wi-Fi сканируйте QR в меню Mac."
read -r line
