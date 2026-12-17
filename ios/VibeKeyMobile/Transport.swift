import Foundation
import Network
import CryptoKit
import Security

struct PadError: LocalizedError {
    let message:String
    init(_ s:String){message=s}
    var errorDescription:String? {message}
}

struct Pair {
    let ip:String
    let v6:String?
    let key:SymmetricKey
    init(_ raw:String) throws {
        let fields=raw.components(separatedBy:"|")
        guard (2...3).contains(fields.count), IPv4Address(fields[0]) != nil,
              let data=Data(base64Encoded:fields[1]), data.count==32 else { throw PadError(tr("配对串无效，请重新扫描", "Invalid pairing code. Scan again.")) }
        ip=fields[0]; key=SymmetricKey(data:data)
        if fields.count==3 {
            guard let addr=IPv6Address(fields[2]), addr.isLinkLocal, !fields[2].contains("%") else {throw PadError(tr("无效的本地 IPv6 地址", "Invalid local IPv6 address"))}
            v6=fields[2]
        } else {v6=nil}
    }
    static var query:[String:Any] {
        [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"pad.voice.ios",kSecAttrAccount as String:"paired-mac"]
    }
    static func save(_ raw:String)throws {
        var item=query
        let attrs=[kSecValueData as String:Data(raw.utf8) as Any,kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        item.merge(attrs){_,b in b}
        var result=SecItemAdd(item as CFDictionary,nil)
        if result==errSecDuplicateItem { result=SecItemUpdate(query as CFDictionary,attrs as CFDictionary) }
        guard result==errSecSuccess else {throw PadError(tr("无法保存到钥匙串", "Keychain save failed"))}
    }
    static func load()->Pair? {
        var item=query; item[kSecReturnData as String]=true
        var data:CFTypeRef?
        guard SecItemCopyMatching(item as CFDictionary,&data)==errSecSuccess,let bytes=data as? Data else {return nil}
        return try? Pair(String(decoding:bytes,as:UTF8.self))
    }
    static func clear(){SecItemDelete(query as CFDictionary)}
}

typealias Payload = [String:String]
struct Reply {let body:Payload; let via:String}
// All network completions and the timeout run on the same serial queue.
private final class Exchange: @unchecked Sendable {
    let connection:NWConnection
    let key:SymmetricKey
    let queue=DispatchQueue(label:"voicepad.exchange")
    var sent=false
    var callback:((Result<Payload,Error>)->Void)?
    init(_ host:String,_ pair:Pair,_ port:UInt16){
        let params=NWParameters.tcp
        #if targetEnvironment(simulator)
        // The simulator routes the host Mac's LAN address through lo0.
        // Let the system select the route for both local and remote Macs.
        params.preferNoProxies = true
        #else
        if !host.hasPrefix("127.") {params.requiredInterfaceType = .wifi}
        #endif
        connection=NWConnection(host:NWEndpoint.Host(host),port:NWEndpoint.Port(rawValue:port)!,using:params)
        key=pair.key
    }
    func finish(_ result:Result<Payload,Error>){
        guard let reply=callback else{return}
        callback=nil;connection.cancel();reply(result)
    }
    func read(_ count:Int,_ then:@escaping (Data)throws->Void){
        connection.receive(minimumIncompleteLength:count,maximumLength:count){data,_,_,_ in
            guard self.callback != nil else{return}
            guard let data=data,data.count==count else {
                self.finish(.failure(PadError(self.sent ? tr("认证中断，请检查配对", "Authentication interrupted. Check pairing.") : tr("握手失败", "Handshake failed"))));return
            }
            do{try then(data)}catch{self.finish(.failure(PadError(tr("配对验证失败，请重新扫码", "Pairing failed. Scan again."))))}
        }
    }
    func run(_ request:Payload)async throws->Payload{
        try await withCheckedThrowingContinuation { continuation in
            callback={continuation.resume(with:$0)}
            connection.start(queue:queue)
            // Keep the short Wi-Fi fallback deadline, even while a cold model may take minutes to load.
            if request["op"]=="audio" {
                queue.asyncAfter(deadline:.now()+3){[weak self] in
                    guard let self,!self.sent else{return}
                    self.finish(.failure(PadError(tr("连接超时，请检查 Wi-Fi 和本地网络权限", "Connection timed out. Check Wi-Fi and local network access."))))
                }
            }
            queue.asyncAfter(deadline:.now()+(request["op"]=="audio" ? 240:3)){[weak self] in
                guard let self else{return}
                self.finish(.failure(PadError(self.sent ? tr("未收到确认，请先检查电脑", "No confirmation. Check computer.") : tr("连接超时，请检查 Wi-Fi 和本地网络权限", "Connection timed out. Check Wi-Fi and local network access."))))
            }
            read(32){challenge in
                let encoder=JSONEncoder();encoder.outputFormatting = .withoutEscapingSlashes
                let plain=try encoder.encode(request)
                let sealed=try AES.GCM.seal(plain,using:self.key,authenticating:challenge+Data([0])).combined!
                var n=UInt32(sealed.count).bigEndian
                self.sent=true
                self.connection.send(content:Data(bytes:&n,count:4)+sealed,completion:.contentProcessed{error in
                    if error != nil {self.finish(.failure(PadError(tr("传输中断，请先检查电脑", "Transfer interrupted. Check your computer."))));return}
                    self.read(4){header in
                        let count=header.reduce(0){$0*256+Int($1)}
                        guard (28...65536).contains(count) else {throw PadError(tr("无效响应", "Invalid response"))}
                        self.read(count){raw in
                            let data=try AES.GCM.open(AES.GCM.SealedBox(combined:raw),using:self.key,authenticating:challenge+Data([1]))
                            self.finish(.success(try JSONDecoder().decode(Payload.self,from:data)))
                        }
                    }
                })
            }
        }
    }
}
extension Pair {
    func request(_ body:Payload, prefer6:Bool=false)async throws->Reply{
        var hosts=[(ip,"IPv4")]
        if let v6 {hosts.append((v6+"%en0","IPv6"))}
        if prefer6 {hosts.reverse()}
        var port:UInt16=39681
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-testMac") && ip=="127.0.0.1"{port=39682}
        #endif
        for (host,via) in hosts {
            let call=Exchange(host,self,port)
            do{return Reply(body:try await call.run(body),via:via)}
            catch{if call.sent || via==hosts.last?.1 {throw error}}
        }
        throw PadError(tr("连接失败", "Connection failed"))
    }
}

// Mac versions before Windows support do not include a platform key.
struct Receiver {
    let status:Payload
    var windows:Bool { status["platform"] == "windows" }
    var supportsWhisper:Bool { !status.isEmpty && (!windows || status["whisperEngine"] == "whisper.cpp") }
    var ready:Bool { supportsWhisper && status["whisper"] == "1" }
    var canSubmit:Bool { !windows && status["submit"] == "1" }
    var engine:String {
        if status.isEmpty { return tr("电脑转写", "Computer transcription") }
        return windows ? "Windows Whisper" : "Mac WhisperKit"
    }
    var guidance:String {
        if status.isEmpty { return tr("请先连接电脑", "Connect a computer first.") }
        if !supportsWhisper {
            return tr("请更新 Windows 接收端以使用 Whisper。", "Update the Windows receiver to use Whisper.")
        }
        if !ready {
            return windows
                ? tr("请在 Windows 接收端主窗口下载 Whisper Base 或 Large V3 Turbo。", "Download Whisper Base or Large V3 Turbo in the Windows receiver window.")
                : tr("请在 Mac 声键菜单中下载 WhisperKit。", "Download WhisperKit from the Mac menu.")
        }
        return windows
            ? tr("录音将加密发送到配对的 Windows 电脑，由 whisper.cpp 本地转写。", "Encrypted audio goes to your paired Windows PC for local transcription with whisper.cpp.")
            : tr("录音将加密发送到配对的 Mac，由 WhisperKit 本地转写。", "Encrypted audio goes to your paired Mac for local transcription with WhisperKit.")
    }
}
