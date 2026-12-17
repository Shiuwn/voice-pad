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
    private var downloading = false
    private var progress:String?
    private var running=false
    var ready:Bool {engine != nil || installed != nil}
    var label:String {progress ?? (running ? tr("WhisperKit · 转写中", "WhisperKit · Transcribing") : ready ? tr("WhisperKit · 已安装（移除）", "WhisperKit · Installed (remove)") : tr("下载 WhisperKit · Large V3 Turbo (632 MB)", "Download WhisperKit · Large V3 Turbo (632 MB)"))}
    var mutable:Bool {progress==nil && !running}
    func manage(){
        guard mutable else{return}
        if ready {
            let a=NSAlert();a.messageText=tr("移除本地 WhisperKit 模型？", "Remove local WhisperKit model?");a.informativeText=tr("手机自带语音识别和 Vosk 仍可使用。", "Phone dictation and Vosk remain available.")
            a.addButton(withTitle:tr("取消", "Cancel"));a.addButton(withTitle:tr("移除", "Remove"))
            guard a.runModal() == .alertSecondButtonReturn else{return}
            do{engine=nil;try FileManager.default.removeItem(at:root)}catch{NSAlert(error:error).runModal()}
            return
        }
        downloading=true
        progress=tr("WhisperKit · 正在下载…", "WhisperKit · Downloading…")
        Task {
            defer{progress=nil;downloading=false}
            do {
                try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
                let model=try await WhisperKit.download(variant:variant,downloadBase:root){p in
                    let percent=Int(p.fractionCompleted*100)
                    Task{@MainActor in if self.downloading {self.progress=tr("WhisperKit · 正在下载…", "WhisperKit · Downloading…") + " \(percent)%"}}
                }
                downloading=false
                progress=tr("WhisperKit · 首次加载中…", "WhisperKit · Loading…")
                let loaded=try await load(model)
                try model.path.write(to:marker,atomically:true,encoding:.utf8)
                engine=loaded
                let a=NSAlert();a.messageText=tr("WhisperKit 已就绪", "WhisperKit ready");a.informativeText=tr("在手机声键的设置中选择 Mac WhisperKit。", "Select Mac WhisperKit in the phone settings.");a.runModal()
            }catch{
                let a=NSAlert();a.messageText=tr("模型下载或加载失败，可重新下载", "Model download or load failed. Retry download.");a.informativeText=error.localizedDescription;a.runModal()
            }
        }
    }
    private func load(_ model:URL)async throws->WhisperKit {
        try await WhisperKit(WhisperKitConfig(modelFolder:model.path,tokenizerFolder:root,verbose:false,load:true,download:false))
    }
    func transcribe(_ encoded:String, language:String?, vocabulary:String) async -> [String:String] {
        guard let dir=installed else{return ["error":tr("请先在 Mac 声键菜单下载 WhisperKit", "Download WhisperKit from the Mac menu")]}
        guard mutable else{return ["error":tr("Mac 正在处理另一段录音", "Mac is busy transcribing")]}
        guard let bytes=Data(base64Encoded:encoded),bytes.count>=3200,bytes.count<=3840000,bytes.count%2==0 else{return ["error":tr("录音长度无效", "Invalid audio length")]}
        running=true;defer{running=false}
        do{
            if engine==nil {engine=try await load(dir)}
            let samples=bytes.withUnsafeBytes { buffer in buffer.bindMemory(to:Int16.self).map{Float($0)/32768} }
            guard samples.contains(where:{abs($0)>0.003}) else{return ["error":tr("未检测到语音", "No speech detected")]}
            guard let engine else {return ["error":tr("模型加载失败", "Model unavailable")]}
            var options = DecodingOptions(
                language:language == "en" || language == "zh" ? language : (tr("zh", "en") == "zh" ? "zh" : "en"),
                skipSpecialTokens:true, withoutTimestamps:true)
            if !vocabulary.isEmpty {
                guard let tokenizer = engine.tokenizer else {
                    return ["error":tr("词库编码器不可用", "Vocabulary tokenizer unavailable")]
                }
                let tokens = tokenizer.encode(text:" " + vocabulary)
                guard tokens.allSatisfy({ $0 < tokenizer.specialTokens.specialTokenBegin }) else {
                    return ["error":tr("词库包含特殊标记", "Vocabulary contains special tokens")]
                }
                options.promptTokens = tokens
            }
            let result = try await engine.transcribe(audioArray:samples, decodeOptions:options)
            let text=result.map{$0.text}.joined().trimmingCharacters(in:.whitespacesAndNewlines)
            guard !text.isEmpty,text.utf8.count<=16000 else{return ["error":tr("未识别到有效文字", "No valid text recognized")]}
            return ["text":text]
        }catch{return ["error":tr("WhisperKit 转写失败，请检查 Mac 模型或切换手机识别", "WhisperKit failed. Check the Mac model or use phone dictation.")]}
    }
}
