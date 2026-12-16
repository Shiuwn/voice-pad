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
    private let recognizer=SFSpeechRecognizer(locale:Locale(identifier:"zh-CN"))
    private var audio:SFSpeechAudioBufferRecognitionRequest?
    private var operation:SFSpeechRecognitionTask?
    private var serial=0
    private var tapping=false
    var result:((String)->Void)?
    var recorded:((Data)->Void)?
    private var pcm:PCMRecorder?
    func start(offline:Bool,mac:Bool){
        guard !active else{return}
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-fixtureVoice") && ProcessInfo.processInfo.arguments.contains("-testMac"){
            active=true;caption="正在听";partial="模拟语音草稿";return
        }
        #endif
        guard mac || SFSpeechRecognizer.authorizationStatus() == .authorized else{
            caption="请允许语音识别后再次按住"
            SFSpeechRecognizer.requestAuthorization{_ in}
            return
        }
        let session=AVAudioSession.sharedInstance()
        guard AVAudioApplication.shared.recordPermission == .granted else{
            caption="请允许麦克风权限后再次按住"
            AVAudioApplication.requestRecordPermission{_ in}
            return
        }
        guard mac || recognizer?.isAvailable==true else{caption="系统听写不可用，请使用键盘输入";return}
        if !mac && offline && recognizer?.supportsOnDeviceRecognition != true {caption="本机暂不支持离线中文，可在设置中切换";return}
        serial+=1;let id=serial
        do {
            try session.setCategory(.record,mode:.measurement)
            try session.setActive(true)
            engine=AVAudioEngine()
            let node=engine.inputNode, format=node.outputFormat(forBus:0)
            guard format.sampleRate>0 && format.channelCount>0 else{throw PadError("没有可用麦克风")}
            if mac {
                guard let recorder=PCMRecorder(format) else{throw PadError("音频转换失败")}
                pcm=recorder;active=true;partial="";caption="正在录音 · Mac 转写"
                node.installTap(onBus:0,bufferSize:2048,format:format){buffer,_ in recorder.append(buffer)}
                tapping=true;engine.prepare();try engine.start()
                Task{try? await Task.sleep(nanoseconds:120_000_000_000);if id==serial{stop()}}
                return
            }
            guard let recognizer else{throw PadError("识别服务不可用")}
            let request=SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults=true
            request.requiresOnDeviceRecognition=offline
            audio=request;partial="";active=true;caption="正在听"
            node.installTap(onBus:0,bufferSize:1024,format:format){buffer,_ in request.append(buffer)}
            tapping=true
            operation=recognizer.recognitionTask(with:request){[weak self] response,error in
                Task { @MainActor in
                    guard let self,id==self.serial else{return}
                    if let response {
                        self.partial=response.bestTranscription.formattedString
                        if response.isFinal {
                            let text=self.partial
                            self.cancel();self.caption=text.isEmpty ? "没听清，请重试":""
                            if !text.isEmpty {self.result?(text)}
                            return
                        }
                    }
                    if error != nil {self.cancel();self.caption="识别失败，请检查中文听写和麦克风权限"}
                }
            }
            engine.prepare();try engine.start()
            Task {try? await Task.sleep(nanoseconds:60_000_000_000);if id==serial {stop()}}
        } catch {cancel();caption="无法启动录音，请检查麦克风"}
    }
    func stop(){
        guard active,!finishing else{return}
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-fixtureVoice") && ProcessInfo.processInfo.arguments.contains("-testMac"){
            let value=partial;cancel();result?(value);return
        }
        #endif
        finishing=true;caption="识别中…"
        stopInput()
        if let pcm {
            let data=pcm.finish()
            cancel()
            if data.count<3200 {caption="录音过短"}else{recorded?(data)}
            return
        }
        let id=serial
        Task {try? await Task.sleep(nanoseconds:7_000_000_000);if id==serial{cancel();caption="听写超时，请重试"}}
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
