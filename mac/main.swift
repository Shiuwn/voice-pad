import Cocoa
import Carbon.HIToolbox
import Network
import CryptoKit
import CoreImage

let pairOnly = CommandLine.arguments.contains("--wifi-pair")
let testing = CommandLine.arguments.contains("--simulate")
let port: UInt16 = testing ? 39682 : 39681
func randomKey() -> Data { SymmetricKey(size:.bits256).withUnsafeBytes { Data($0) } }
let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/VoicePad")
let keyFile = folder.appendingPathComponent("pairing")
func save(_ data:Data) throws {
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    try data.write(to:keyFile,options:.atomic)
    try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:keyFile.path)
}
var secret = testing ? Data(repeating:42,count:32) : ((try? Data(contentsOf:keyFile)) ?? randomKey())
if pairOnly {
    guard let current=try? Data(contentsOf:keyFile),current.count==32 else {print(tr("请先启动已安装的声键", "Open Vibe Key Mobile first"));exit(1)}
    secret=current
} else if !testing { try save(secret) }
func address() -> String {
    var ptr:UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ptr)==0, let first=ptr else { return "" }
    defer { freeifaddrs(ptr) }
    var result=[String:String]()
    for item in sequence(first:first,next:{$0.pointee.ifa_next}) {
        let name=String(cString:item.pointee.ifa_name)
        guard name.hasPrefix("en"), let a=item.pointee.ifa_addr, a.pointee.sa_family==AF_INET else { continue }
        var buf=[CChar](repeating:0,count:128)
        if getnameinfo(a,socklen_t(a.pointee.sa_len),&buf,128,nil,0,NI_NUMERICHOST)==0 {
            result[name]=String(cString:buf)
        }
    }
    return result["en0"] ?? result.sorted{$0.key<$1.key}.first?.value ?? ""
}
// Scope IDs belong to the receiving phone, never encode the Mac interface index.
func wifiV6(_ ipv4:String) -> String? {
    var ptr:UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ptr)==0, let first=ptr else {return nil}
    defer { freeifaddrs(ptr) }
    var device:String?, links=[String:String]()
    for item in sequence(first:first,next:{$0.pointee.ifa_next}) {
        let name=String(cString:item.pointee.ifa_name)
        guard name.hasPrefix("en"),let a=item.pointee.ifa_addr else {continue}
        var buf=[CChar](repeating:0,count:128)
        guard getnameinfo(a,socklen_t(a.pointee.sa_len),&buf,128,nil,0,NI_NUMERICHOST)==0 else {continue}
        let value=String(cString:buf)
        if value==ipv4 {device=name}
        if value.hasPrefix("fe80:") {links[name]=String(value.prefix(while:{$0 != "%"}))}
    }
    return device.flatMap{links[$0]}
}
func focused() -> AXUIElement? {
    var obj:CFTypeRef?
    guard AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(),kAXFocusedUIElementAttribute as CFString,&obj) == .success, let value=obj else {return nil}
    return (value as! AXUIElement)
}
func attribute(_ item:AXUIElement,_ name:String)->String {
    var obj:CFTypeRef?
    AXUIElementCopyAttributeValue(item,name as CFString,&obj)
    return obj as? String ?? ""
}
let codes:[String:UInt16] = ["F7":UInt16(kVK_F7),"A":0,"S":1,"D":2,"F":3,"H":4,"G":5,"Z":6,"X":7,"C":8,"V":9,"B":11,"Q":12,"W":13,"E":14,"R":15,"Y":16,"T":17,"1":18,"2":19,"3":20,"4":21,"6":22,"5":23,"=":24,"9":25,"7":26,"-":27,"8":28,"0":29,"O":31,"U":32,"I":34,"P":35,"ENTER":36,"L":37,"J":38,"K":40,"N":45,"M":46,"TAB":48,"SPACE":49,"DELETE":51,"ESC":53,"LEFT":123,"RIGHT":124,"DOWN":125,"UP":126]
func press(_ spec:String)->Bool {
    var parts=spec.uppercased().split(separator:"+").map(String.init)
    guard let last=parts.popLast(), let code=codes[last] else {return false}
    var flags=CGEventFlags()
    for p in parts {
        switch p {
        case "CMD":flags.insert(.maskCommand)
        case "SHIFT":flags.insert(.maskShift)
        case "CTRL":flags.insert(.maskControl)
        case "ALT","OPTION":flags.insert(.maskAlternate)
        default:return false
        }
    }
    if testing {return true}
    for down in [true,false] {
        guard let e=CGEvent(keyboardEventSource:nil,virtualKey:code,keyDown:down) else {return false}
        e.flags=flags
        e.post(tap:.cghidEventTap)
    }
    return true
}
var targets=[String:(Date,pid_t,AXUIElement?)]()
var paused=false
@MainActor func handle(_ req:[String:String]) async ->[String:String] {
    let op=req["op"] ?? "", value=req["value"] ?? ""
    let current=NSWorkspace.shared.frontmostApplication
    let name=testing ? tr("模拟 Mac", "Test Mac") : (current?.localizedName ?? "Mac")
    if paused {return ["error":tr("Mac 已暂停接收", "Mac input paused")]}
    if !testing && !AXIsProcessTrusted() {return ["error":tr("请在 Mac 开启辅助功能权限", "Enable Accessibility on your Mac")]}
    if op=="status" {return ["app":name,"submit":"1","whisper":!testing && LocalSpeech.shared.ready ? "1":"0"]}
    if op=="audio" {
        let vocabulary = req["vocabulary"] ?? ""
        guard vocabulary.utf8.count <= 200, !vocabulary.contains("<|"),
              !vocabulary.unicodeScalars.contains(where: { $0.properties.generalCategory == .control || CharacterSet.newlines.contains($0) })
        else {return ["error":tr("词库无效，请检查特殊字符及 200 字节限制", "Invalid vocabulary. Check for special characters and the 200-byte limit.")]}
        guard !testing else{return ["error":tr("测试端未安装模型", "No model on test receiver")]}
        var reply=await LocalSpeech.shared.transcribe(value, language: req["speechLang"], vocabulary:vocabulary)
        if reply["text"] != nil {reply["app"]=name}
        return reply
    }
    let pid=current?.processIdentifier ?? 0
    let field=testing ? nil : focused()
    if let f=field, attribute(f,kAXSubroleAttribute)=="AXSecureTextField" {return ["error":tr("已阻止在密码框操作", "Password field blocked")]}
    if op=="begin" {
        targets=targets.filter{ $0.value.0.timeIntervalSinceNow > -180 }
        let token=UUID().uuidString
        targets[token]=(Date(),pid,field)
        return ["app":name,"token":token]
    }
    if let expected=req["target"], expected != name {
        return ["error":tr("前台应用已变化，请重新选择按键", "App changed. Select the shortcut again.")]
    }
    if op=="key", press(value) {return ["app":name]}
    if op=="text" || op=="submit", !value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty, value.utf8.count<=16000 {
        let submit=op=="submit"
        if submit && req["token"]==nil {return ["error":tr("自动发送需要有效的录音目标", "Auto-send requires a valid target")]}
        if let token=req["token"] {
            guard let (date,old,element)=targets.removeValue(forKey:token), date.timeIntervalSinceNow > -180,old==pid,
                  testing || (field != nil && element != nil && CFEqual(field!,element!))
            else {return ["error":tr("焦点变化或无法确认，请检查光标后手动填入", "Focus changed or unconfirmed. Check cursor and insert manually.")]}
        }
        if testing {return ["app":name,"echo":value,"submitted":submit ? "1":"0"]}
        let board=NSPasteboard.general
        board.clearContents()
        if board.setString(value,forType:.string),press("CMD+V") {
            if submit {
                let change=board.changeCount,sessionKey=secret
                try? await Task.sleep(nanoseconds:160_000_000)
                guard !paused,secret==sessionKey,change==board.changeCount,pid==NSWorkspace.shared.frontmostApplication?.processIdentifier,
                      let old=field,let now=focused(),CFEqual(old,now),attribute(now,kAXSubroleAttribute) != "AXSecureTextField",
                      press("ENTER") else{return ["error":tr("已尝试填入，焦点或剪贴板变化，未回车", "Paste attempted. Focus or clipboard changed. Enter skipped.")]}
            }
            return ["app":name,"submitted":submit ? "1":"0"]
        }
    }
    return ["error":tr("输入失败或快捷键格式不支持", "Input failed or unsupported shortcut")]
}
// One request per connection. Authenticate both directions against a fresh challenge.
func accept(_ c:NWConnection) {
    c.start(queue:.main)
    let challenge=randomKey()
    let deadline=DispatchWorkItem{c.cancel()}
    DispatchQueue.main.asyncAfter(deadline:.now()+15,execute:deadline)
    c.send(content:challenge,completion:.contentProcessed{error in
        guard error==nil else {c.cancel();return}
        c.receive(minimumIncompleteLength:4,maximumLength:4){data,_,_,_ in
            guard let d=data,d.count==4 else {c.cancel();return}
            let n=d.reduce(0){$0*256+Int($1)}
            guard (28...6000000).contains(n) else {c.cancel();return}
            c.receive(minimumIncompleteLength:n,maximumLength:n){body,_,_,_ in
                do {
                    guard let raw=body,raw.count==n else {c.cancel();return}
                    let key=SymmetricKey(data:secret)
                    let msg=try AES.GCM.open(AES.GCM.SealedBox(combined:raw),using:key,authenticating:challenge+Data([0]))
                    let req=try JSONDecoder().decode([String:String].self,from:msg)
                    deadline.cancel()
                    Task { @MainActor in
                        do {
                            guard key==SymmetricKey(data:secret) else {c.cancel();return}
                            // Older clients only supported Mandarin. Keep each connection's language isolated.
                            let language = req["lang"] ?? "zh"
                            let result = await Client.$language.withValue(language) {
                                await handle(req)
                            }
                            let response=try JSONEncoder().encode(result)
                            let sealed=try AES.GCM.seal(response,using:key,authenticating:challenge+Data([1])).combined!
                            var length=UInt32(sealed.count).bigEndian
                            c.send(content:Data(bytes:&length,count:4)+sealed,completion:.contentProcessed{_ in c.cancel()})
                        } catch {c.cancel()}
                    }
                } catch {c.cancel()}
            }
        }
    })
}
let params=NWParameters.tcp
if testing {params.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:NWEndpoint.Port(rawValue:port)!)}
let server=try NWListener(using:params,on:testing ? .any : NWEndpoint.Port(rawValue:port)!)
server.newConnectionHandler=accept
server.stateUpdateHandler={state in
    if case .failed(let e)=state {
        if !testing {let a=NSAlert();a.messageText=tr("无法启动，请检查端口或是否已打开声键", "Cannot start. Check port or running instance.");a.runModal()}
        print(e);exit(1)
    }
}
if !pairOnly {server.start(queue:.main)}
if testing {dispatchMain()}
class Menu:NSObject, NSMenuDelegate {
    let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    let menu=NSMenu()
    override init(){
        super.init()
        updateIcon()
        item.menu=menu;menu.delegate=self
    }
    @MainActor func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle:address()+" · "+(AXIsProcessTrusted() ? tr("已授权", "Authorized") : tr("缺少辅助功能权限", "Accessibility permission required")),action:nil,keyEquivalent:"")
        let model=menu.addItem(withTitle:LocalSpeech.shared.label,action:LocalSpeech.shared.mutable ? #selector(manageModel):nil,keyEquivalent:"")
        model.target=self
        for (title,action) in [(tr("Wi-Fi 双栈配对", "Pair over Wi-Fi"),#selector(pair)),(tr("旧版 IPv4 配对", "Legacy IPv4 pairing"),#selector(legacy)),(tr("授权辅助功能", "Allow Accessibility"),#selector(permission)),(paused ? tr("恢复接收", "Resume input"):tr("暂停接收", "Pause input"),#selector(toggle)),(tr("撤销所有配对", "Revoke all pairings"),#selector(reset)),(tr("退出", "Quit"),#selector(quit))] {
            menu.addItem(withTitle:title,action:action,keyEquivalent:"").target=self
        }
    }
    @MainActor @objc func manageModel(){LocalSpeech.shared.manage()}
    @objc func quit(){NSApp.terminate(nil)}
    private func updateIcon() {
        guard let button=item.button else { return }
        let label=paused ? tr("声键 · 已暂停", "Vibe Key Mobile · Paused") : tr("声键 · 正在接收", "Vibe Key Mobile · Listening")
        button.image=StatusIcon.image(paused:paused)
        button.imagePosition = .imageOnly
        button.toolTip=label
        button.setAccessibilityLabel(label)
    }
    @objc func toggle(){paused.toggle();targets.removeAll();updateIcon()}
    @objc func permission(){
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func reset(){
        let new=randomKey()
        do {try save(new);secret=new;targets.removeAll()} catch {NSAlert(error:error).runModal()}
    }
    @objc func legacy(){showCode(false)}
    @objc func pair(){showCode(true)}
    func showCode(_ dual:Bool){
        NSApp.activate(ignoringOtherApps:true)
        let a=NSAlert(),ip=address()
        if ip.isEmpty {a.messageText=tr("请先连接局域网", "Join a local network first");a.runModal();return}
        a.messageText=tr("用声键扫描二维码", "Scan with Vibe Key Mobile")
        a.informativeText=tr("同一局域网 · ", "Local network · ")+ip+tr("\n扫码后可控制键盘，请勿分享二维码。", "\nScanning grants keyboard access. Keep this code private.")
        let link=dual ? wifiV6(ip) : nil
        if link != nil {a.messageText=tr("Wi-Fi 双栈配对 · Android / iPhone", "Wi-Fi pairing · Android / iPhone")}
        let code=ip+"|"+secret.base64EncodedString()+(link.map{"|"+$0} ?? "")
        let qr=CIFilter(name:"CIQRCodeGenerator",parameters:["inputMessage":Data(code.utf8)])!.outputImage!.transformed(by:CGAffineTransform(scaleX:6,y:6))
        let view=NSImageView(frame:NSRect(x:0,y:0,width:qr.extent.width+28,height:qr.extent.height+28))
        view.wantsLayer=true;view.layer?.backgroundColor=NSColor.white.cgColor
        let img=NSImage(size:qr.extent.size);img.addRepresentation(NSCIImageRep(ciImage:qr));view.image=img
        a.accessoryView=view;a.addButton(withTitle:tr("完成", "Done"));a.addButton(withTitle:tr("复制配对串", "Copy pairing code"))
        if a.runModal() == .alertSecondButtonReturn {
            let board=NSPasteboard.general
            board.clearContents();board.setString(code,forType:.string)
            let change=board.changeCount
            DispatchQueue.main.asyncAfter(deadline:.now()+60){if board.changeCount==change {board.clearContents()}}
        }
    }
}
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let controller=Menu()
if pairOnly {DispatchQueue.main.async{controller.pair();app.terminate(nil)}}
else if !UserDefaults.standard.bool(forKey:"shown"){UserDefaults.standard.set(true,forKey:"shown"); DispatchQueue.main.async{controller.pair()}}
app.run()


private enum Client {
    @TaskLocal static var language: String?
    static let bundles: [String:Bundle] = Dictionary(uniqueKeysWithValues:
        ["ja","ko","es","pt","fr","de","ru"].compactMap { code -> (String,Bundle)? in
            guard let url = Bundle.main.url(forResource:code, withExtension:"lproj"),
                  let bundle = Bundle(url:url) else { return nil }
            return (code,bundle)
        })
}

func tr(_ zh: String, _ en: String) -> String {
    let language = Client.language ?? Bundle.main.preferredLocalizations.first ?? "en"
    if !language.hasPrefix("zh") {
        return Client.bundles[language]?.localizedString(forKey:en, value:en, table:nil) ?? en
    }
    if language.hasPrefix("zh-Hant") {
        return zh.applyingTransform(StringTransform("Hans-Hant"), reverse: false) ?? zh
    }
    return zh
}
