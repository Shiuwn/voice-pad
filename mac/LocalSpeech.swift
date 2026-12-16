import Cocoa
import WhisperKit

// Only the explicit menu action may fetch model files. Never persist recordings.
@MainActor final class LocalSpeech {
    static let shared = LocalSpeech()
    private let variant="openai_whisper-large-v3-v20240930_turbo_632MB"
    private let root=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/VoicePad/WhisperKit")
    private var marker:URL {root.appendingPathComponent("installed.txt")}
    private var installed:URL? {
        guard let path=try? String(contentsOf:marker,encoding:.utf8),path.hasPrefix(root.path+"/"),
              FileManager.default.fileExists(atPath:path) else {return nil}
        return URL(fileURLWithPath:path)
    }
    private var engine:WhisperKit?
    private var progress:String?
    private var running=false
    var ready:Bool {engine != nil || installed != nil}
    var label:String {progress ?? (running ? "WhisperKit · 转写中" : ready ? "WhisperKit · 已安装（移除）" : "下载 WhisperKit · Large V3 Turbo (632 MB)")}
    var mutable:Bool {progress==nil && !running}
    func manage(){
        guard mutable else{return}
        if ready {
            let a=NSAlert();a.messageText="移除本地 WhisperKit 模型？";a.informativeText="手机自带语音识别和 Vosk 仍可使用。"
            a.addButton(withTitle:"取消");a.addButton(withTitle:"移除")
            guard a.runModal() == .alertSecondButtonReturn else{return}
            do{engine=nil;try FileManager.default.removeItem(at:root)}catch{NSAlert(error:error).runModal()}
            return
        }
        progress="WhisperKit · 正在下载…"
        Task {
            defer{progress=nil}
            do {
                try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                let model=try await WhisperKit.download(variant:variant,downloadBase:root){p in
                    let percent=Int(p.fractionCompleted*100)
                    Task{@MainActor in if self.progress?.contains("下载")==true {self.progress="WhisperKit · 下载 \(percent)%"}}
                }
                progress="WhisperKit · 首次加载中…"
                let loaded=try await load(model)
                try model.path.write(to:marker,atomically:true,encoding:.utf8)
                engine=loaded
                let a=NSAlert();a.messageText="WhisperKit 已就绪";a.informativeText="在手机声键的设置中选择 Mac WhisperKit。";a.runModal()
            }catch{
                let a=NSAlert();a.messageText="模型下载或加载失败，可重新下载";a.informativeText=error.localizedDescription;a.runModal()
            }
        }
    }
    private func load(_ model:URL)async throws->WhisperKit {
        try await WhisperKit(WhisperKitConfig(modelFolder:model.path,tokenizerFolder:root,verbose:false,load:true,download:false))
    }
    func transcribe(_ encoded:String) async -> [String:String] {
        guard let dir=installed else{return ["error":"请先在 Mac 声键菜单下载 WhisperKit"]}
        guard mutable else{return ["error":"Mac 正在处理另一段录音"]}
        guard let bytes=Data(base64Encoded:encoded),bytes.count>=3200,bytes.count<=3840000,bytes.count%2==0 else{return ["error":"录音长度无效"]}
        running=true;defer{running=false}
        do{
            if engine==nil {engine=try await load(dir)}
            let samples=bytes.withUnsafeBytes { buffer in buffer.bindMemory(to:Int16.self).map{Float($0)/32768} }
            guard samples.contains(where:{abs($0)>0.003}) else{return ["error":"未检测到语音"]}
            let result=try await engine!.transcribe(audioArray:samples,decodeOptions:DecodingOptions(language:"zh",skipSpecialTokens:true,withoutTimestamps:true))
            let text=result.map{$0.text}.joined().trimmingCharacters(in:.whitespacesAndNewlines)
            guard !text.isEmpty,text.utf8.count<=16000 else{return ["error":"未识别到有效文字"]}
            return ["text":text]
        }catch{return ["error":"WhisperKit 转写失败，请检查 Mac 模型或切换手机识别"]}
    }
}
