import AVFoundation
import Speech
import SwiftUI

// Keep the encrypted transfer format identical to Android: mono 16 kHz PCM16LE.
private final class PCMRecorder: @unchecked Sendable {
    private let lock=NSLock()
    private let converter:AVAudioConverter
    private let target:AVAudioFormat
    private var data=Data()
    init?(_ format:AVAudioFormat) {
        guard let target=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:false),
              let converter=AVAudioConverter(from:format,to:target) else{return nil}
        self.target=target;self.converter=converter
    }
    func append(_ input:AVAudioPCMBuffer){
        lock.lock();defer{lock.unlock()}
        guard data.count<3840000,let output=AVAudioPCMBuffer(pcmFormat:target,frameCapacity:AVAudioFrameCount(ceil(Double(input.frameLength)*16000/input.format.sampleRate))+64) else{return}
        var supplied=false
        var error:NSError?
        let state=converter.convert(to:output,error:&error){_,status in
            if supplied{status.pointee = .noDataNow;return nil}
            supplied=true;status.pointee = .haveData;return input
        }
        if state != .error,let channel=output.int16ChannelData?[0] {
            data.append(Data(bytes:channel,count:min(3840000-data.count,Int(output.frameLength)*2)))
        }
    }
    func finish()->Data {lock.lock();defer{lock.unlock()};return data}
}

@MainActor final class Dictation:ObservableObject {
    @Published var active=false
    @Published var finishing=false
    @Published var caption=""
    @Published var partial=""
    private var engine=AVAudioEngine()
    private var recognizer:SFSpeechRecognizer?
    private var language = "zh"
    private var audio:SFSpeechAudioBufferRecognitionRequest?
    private var operation:SFSpeechRecognitionTask?
    private var serial=0
    private var tapping=false
    var result:((String)->Void)?
    var recorded:((Data,String)->Void)?
    private var pcm:PCMRecorder?
    func start(offline:Bool,remote:String?,locale:String){
        guard !active else{return}
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-fixtureVoice") && ProcessInfo.processInfo.arguments.contains("-testMac"){
            active=true;caption=tr("正在听", "Listening");partial=tr("模拟语音草稿", "Test voice draft");return
        }
        #endif
        guard remote != nil || SFSpeechRecognizer.authorizationStatus() == .authorized else{
            caption=tr("请允许语音识别后再次按住", "Allow speech recognition and try again")
            SFSpeechRecognizer.requestAuthorization{_ in}
            return
        }
        let session=AVAudioSession.sharedInstance()
        guard AVAudioApplication.shared.recordPermission == .granted else{
            caption=tr("请允许麦克风权限后再次按住", "Allow microphone access and try again")
            AVAudioApplication.requestRecordPermission{_ in}
            return
        }
        language = locale.hasPrefix("zh") ? "zh" : "en"
        recognizer = remote != nil ? nil : SFSpeechRecognizer(locale:Locale(identifier:locale))
        guard remote != nil || recognizer?.isAvailable==true else{caption=tr("系统听写不可用，请使用键盘输入", "Dictation unavailable. Use the keyboard.");return}
        if remote == nil && offline && recognizer?.supportsOnDeviceRecognition != true {caption=tr("本机暂不支持所选语言的离线听写，可在设置中切换", "Offline dictation unavailable. Change settings.");return}
        serial+=1;let id=serial
        do {
            try session.setCategory(.record,mode:.measurement)
            try session.setActive(true)
            engine=AVAudioEngine()
            let node=engine.inputNode, format=node.outputFormat(forBus:0)
            guard format.sampleRate>0 && format.channelCount>0 else{throw PadError(tr("没有可用麦克风", "No microphone available"))}
            if let remote {
                guard let recorder=PCMRecorder(format) else{throw PadError(tr("音频转换失败", "Audio conversion failed"))}
                pcm=recorder;active=true;partial="";caption=tr("正在录音 · ", "Recording · ") + remote
                node.installTap(onBus:0,bufferSize:2048,format:format){buffer,_ in recorder.append(buffer)}
                tapping=true;engine.prepare();try engine.start()
                Task{try? await Task.sleep(nanoseconds:120_000_000_000);if id==serial{stop()}}
                return
            }
            guard let recognizer else{throw PadError(tr("识别服务不可用", "Speech unavailable"))}
            let request=SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults=true
            request.requiresOnDeviceRecognition=offline
            audio=request;partial="";active=true;caption=tr("正在听", "Listening")
            node.installTap(onBus:0,bufferSize:1024,format:format){buffer,_ in request.append(buffer)}
            tapping=true
            operation=recognizer.recognitionTask(with:request){[weak self] response,error in
                Task { @MainActor in
                    guard let self,id==self.serial else{return}
                    if let response {
                        self.partial=response.bestTranscription.formattedString
                        if response.isFinal {
                            let text=self.partial
                            self.cancel();self.caption=text.isEmpty ? tr("没听清，请重试", "Try speaking again."):""
                            if !text.isEmpty {self.result?(text)}
                            return
                        }
                    }
                    if error != nil {self.cancel();self.caption=tr("识别失败，请检查听写和麦克风权限", "Check dictation and microphone permissions.")}
                }
            }
            engine.prepare();try engine.start()
            Task {try? await Task.sleep(nanoseconds:60_000_000_000);if id==serial {stop()}}
        } catch {cancel();caption=tr("无法启动录音，请检查麦克风", "Cannot record. Check microphone.")}
    }
    func stop(){
        guard active,!finishing else{return}
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-fixtureVoice") && ProcessInfo.processInfo.arguments.contains("-testMac"){
            let value=partial;cancel();result?(value);return
        }
        #endif
        finishing=true;caption=tr("识别中…", "Recognizing…")
        stopInput()
        if let pcm {
            let data=pcm.finish()
            cancel()
            if data.count<3200 {caption=tr("录音过短", "Recording too short")}else{recorded?(data,language)}
            return
        }
        let id=serial
        Task {try? await Task.sleep(nanoseconds:7_000_000_000);if id==serial{cancel();caption=tr("听写超时，请重试", "Dictation timed out. Try again.")}}
    }
    func stopInput(){
        engine.stop()
        if tapping {engine.inputNode.removeTap(onBus:0);tapping=false}
        audio?.endAudio();audio=nil
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
    }
    func cancel(){
        serial+=1;stopInput();pcm=nil;operation?.cancel();operation=nil
        active=false;finishing=false;partial="";caption=""
    }
}

struct Scanner:UIViewControllerRepresentable {
    var complete:(String?)->Void
    func makeUIViewController(context:Context)->Camera {
        let c=Camera();c.done=complete;return c
    }
    func updateUIViewController(_ c:Camera,context:Context){}
    class Camera:UIViewController,AVCaptureMetadataOutputObjectsDelegate {
        var done:((String?)->Void)?
        let session=AVCaptureSession()
        let queue=DispatchQueue(label:"voicepad.camera")
        var preview:AVCaptureVideoPreviewLayer?
        override func viewDidLoad(){
            super.viewDidLoad()
            AVCaptureDevice.requestAccess(for:.video){allowed in
                DispatchQueue.main.async {
                    guard allowed,let device=AVCaptureDevice.default(for:.video),
                        let input=try? AVCaptureDeviceInput(device:device), self.session.canAddInput(input) else{self.done?(nil);return}
                    self.session.addInput(input)
                    let output=AVCaptureMetadataOutput()
                    guard self.session.canAddOutput(output) else{self.done?(nil);return}
                    self.session.addOutput(output);output.setMetadataObjectsDelegate(self,queue:.main)
                    output.metadataObjectTypes=[.qr]
                    let layer=AVCaptureVideoPreviewLayer(session:self.session)
                    layer.videoGravity = .resizeAspectFill;layer.frame=self.view.bounds
                    self.preview=layer;self.view.layer.addSublayer(layer)
                    self.queue.async{[session=self.session] in session.startRunning()}
                }
            }
        }
        override func viewDidLayoutSubviews(){super.viewDidLayoutSubviews();preview?.frame=view.bounds}
        override func viewDidDisappear(_ animated:Bool){super.viewDidDisappear(animated);queue.async{[session] in session.stopRunning()}}
        func metadataOutput(_ output:AVCaptureMetadataOutput,didOutput objects:[AVMetadataObject],from connection:AVCaptureConnection){
            if let code=(objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue {done?(code);done=nil}
        }
    }
}
