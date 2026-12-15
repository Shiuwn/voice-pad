import Cocoa
import Network
import CryptoKit
import CoreImage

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
if !testing { try save(secret) }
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
let codes:[String:UInt16] = ["A":0,"S":1,"D":2,"F":3,"H":4,"G":5,"Z":6,"X":7,"C":8,"V":9,"B":11,"Q":12,"W":13,"E":14,"R":15,"Y":16,"T":17,"1":18,"2":19,"3":20,"4":21,"6":22,"5":23,"=":24,"9":25,"7":26,"-":27,"8":28,"0":29,"O":31,"U":32,"I":34,"P":35,"ENTER":36,"L":37,"J":38,"K":40,"N":45,"M":46,"TAB":48,"SPACE":49,"DELETE":51,"ESC":53,"LEFT":123,"RIGHT":124,"DOWN":125,"UP":126]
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
func handle(_ req:[String:String])->[String:String] {
    let op=req["op"] ?? "", value=req["value"] ?? ""
    let current=NSWorkspace.shared.frontmostApplication
    let name=testing ? "模拟 Mac" : (current?.localizedName ?? "Mac")
    if paused {return ["error":"Mac 已暂停接收"]}
    if !testing && !AXIsProcessTrusted() {return ["error":"请在 Mac 开启辅助功能权限"]}
    if op=="status" {return ["app":name]}
    let pid=current?.processIdentifier ?? 0
    let field=testing ? nil : focused()
    if let f=field, attribute(f,kAXSubroleAttribute)=="AXSecureTextField" {return ["error":"已阻止在密码框操作"]}
    if op=="begin" {
        targets=targets.filter{ $0.value.0.timeIntervalSinceNow > -180 }
        let token=UUID().uuidString
        targets[token]=(Date(),pid,field)
        return ["app":name,"token":token]
    }
    if let expected=req["target"], expected != name {
        return ["error":"前台应用已变化，请重新选择按键"]
    }
    if op=="key", press(value) {return ["app":name]}
    if op=="text", !value.isEmpty, value.utf8.count<=16000 {
        if let token=req["token"] {
            guard let (date,old,element)=targets.removeValue(forKey:token), date.timeIntervalSinceNow > -180,old==pid,
                  testing || (field != nil && element != nil && CFEqual(field!,element!))
            else {return ["error":"焦点变化或无法确认，请检查光标后手动填入"]}
        }
        if testing {return ["app":name,"echo":value]}
        let board=NSPasteboard.general
        board.clearContents()
        if board.setString(value,forType:.string),press("CMD+V") {return ["app":name]}
    }
    return ["error":"输入失败或快捷键格式不支持"]
}
// One request per connection. Authenticate both directions against a fresh challenge.
func accept(_ c:NWConnection) {
    c.start(queue:.main)
    let challenge=randomKey()
    DispatchQueue.main.asyncAfter(deadline:.now()+5){c.cancel()}
    c.send(content:challenge,completion:.contentProcessed{error in
        guard error==nil else {c.cancel();return}
        c.receive(minimumIncompleteLength:4,maximumLength:4){data,_,_,_ in
            guard let d=data,d.count==4 else {c.cancel();return}
            let n=d.reduce(0){$0*256+Int($1)}
            guard (28...65536).contains(n) else {c.cancel();return}
            c.receive(minimumIncompleteLength:n,maximumLength:n){body,_,_,_ in
                do {
                    guard let raw=body,raw.count==n else {c.cancel();return}
                    let key=SymmetricKey(data:secret)
                    let msg=try AES.GCM.open(AES.GCM.SealedBox(combined:raw),using:key,authenticating:challenge+Data([0]))
                    let req=try JSONDecoder().decode([String:String].self,from:msg)
                    let response=try JSONEncoder().encode(handle(req))
                    let sealed=try AES.GCM.seal(response,using:key,authenticating:challenge+Data([1])).combined!
                    var length=UInt32(sealed.count).bigEndian
                    c.send(content:Data(bytes:&length,count:4)+sealed,completion:.contentProcessed{_ in c.cancel()})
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
        if !testing {let a=NSAlert();a.messageText="无法启动，请检查端口或是否已打开声键";a.runModal()}
        print(e);exit(1)
    }
}
server.start(queue:.main)
if testing {dispatchMain()}
class Menu:NSObject, NSMenuDelegate {
    let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    let menu=NSMenu()
    override init(){
        super.init()
        item.button?.title="声键"
        item.menu=menu;menu.delegate=self
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle:address()+" · "+(AXIsProcessTrusted() ? "已授权" : "缺少辅助功能权限"),action:nil,keyEquivalent:"")
        for (title,action) in [("手机扫码配对",#selector(pair)),("授权辅助功能",#selector(permission)),(paused ? "恢复接收":"暂停接收",#selector(toggle)),("撤销所有配对",#selector(reset)),("退出",#selector(quit))] {
            menu.addItem(withTitle:title,action:action,keyEquivalent:"").target=self
        }
    }
    @objc func quit(){NSApp.terminate(nil)}
    @objc func toggle(){paused.toggle();targets.removeAll();item.button?.title=paused ? "声键 Ⅱ":"声键"}
    @objc func permission(){
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func reset(){
        let new=randomKey()
        do {try save(new);secret=new;targets.removeAll()} catch {NSAlert(error:error).runModal()}
    }
    @objc func pair(){
        NSApp.activate(ignoringOtherApps:true)
        let a=NSAlert(),ip=address()
        if ip.isEmpty {a.messageText="请先连接局域网";a.runModal();return}
        a.messageText="用声键扫描二维码"
        a.informativeText="同一局域网 · "+ip+"\n扫码后可控制键盘，请勿分享二维码。"
        let code=ip+"|"+secret.base64EncodedString()
        let qr=CIFilter(name:"CIQRCodeGenerator",parameters:["inputMessage":Data(code.utf8)])!.outputImage!.transformed(by:CGAffineTransform(scaleX:6,y:6))
        let view=NSImageView(frame:NSRect(x:0,y:0,width:qr.extent.width+28,height:qr.extent.height+28))
        view.wantsLayer=true;view.layer?.backgroundColor=NSColor.white.cgColor
        let img=NSImage(size:qr.extent.size);img.addRepresentation(NSCIImageRep(ciImage:qr));view.image=img
        a.accessoryView=view;a.addButton(withTitle:"完成");a.addButton(withTitle:"复制配对串")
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
if !UserDefaults.standard.bool(forKey:"shown"){UserDefaults.standard.set(true,forKey:"shown"); DispatchQueue.main.async{controller.pair()}}
app.run()
