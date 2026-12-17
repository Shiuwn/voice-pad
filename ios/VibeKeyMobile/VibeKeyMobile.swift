import SwiftUI
import UIKit

struct PadKey:Codable,Equatable {
    var name:String
    var action:String
    var icon:String
    var hidden:Bool? = nil
    static let blank = PadKey(name:"",action:"",icon:"keyboard")
    static let defaults = localizedDefaults(appLanguage)
    // Previous releases stored the entire layout when editing just one key.
    // Translate built-in keys only when name, action and icon all match.
    static let builtIns = supportedLanguages.map { localizedDefaults($0) }
    private static func localizedDefaults(_ language:String) -> [PadKey] {
        func tr(_ zh:String, _ en:String) -> String { localized(zh, en, language) }
        return [
            PadKey(name:tr("撤销", "Undo"),action:"Cmd+Z",icon:"arrow.uturn.backward"),
            PadKey(name:tr("换行", "New line"),action:"Shift+Enter",icon:"return"),
            PadKey(name:tr("粘贴", "Paste"),action:"Cmd+V",icon:"doc.on.clipboard"),
            PadKey(name:tr("取消", "Cancel"),action:"Esc",icon:"xmark.circle"),
            PadKey(name:tr("新会话", "New chat"),action:"Cmd+N",icon:"plus.square"),
            PadKey(name:tr("全选", "Select all"),action:"Cmd+A",icon:"square.dashed"),
            PadKey(name:tr("切换应用", "Switch apps"),action:"Cmd+Tab",icon:"arrow.left.arrow.right"),
            PadKey(name:tr("继续", "Continue"),action:tr("文本:继续执行，完成后验证。", "text:Continue, then verify the result."),icon:"text.bubble"),
            PadKey(name:tr("复制", "Copy"),action:"Cmd+C",icon:"doc.on.doc")]
    }
    var phrase:String? {
        for prefix in ["文本:", "文字:", "text:"] where action.hasPrefix(prefix) {
            return String(action.dropFirst(prefix.count))
        }
        return nil
    }
    var shortcut:String {
        phrase != nil ? tr("常用语", "Phrase") : action.replacingOccurrences(of:"Cmd+",with:"⌘ ").replacingOccurrences(of:"Shift+",with:"⇧ ").replacingOccurrences(of:"Ctrl+",with:"⌃ ").replacingOccurrences(of:"Alt+",with:"⌥ ")
    }
    var valid:Bool {
        !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        ((phrase?.isEmpty == false) || action.range(of:"(?i)^((cmd|ctrl|alt|option|shift)[+])*([a-z0-9=-]|enter|tab|esc|space|delete|left|right|up|down|f7)$",options:.regularExpression) != nil)
    }
}
@MainActor final class Model:ObservableObject {
    @Published var pair=Pair.load()
    @Published var app=""
    @Published var network=tr("尚未连接", "Disconnected")
    @Published var notice=""
    @Published var draft=""
    @Published var busy=false
    @Published var keys=PadKey.defaults
    @Published var automatic=UserDefaults.standard.bool(forKey:"automatic") {
        didSet {UserDefaults.standard.set(automatic,forKey:"automatic");loadKeys()}
    }
    var profile:String {automatic ? app : ""}
    @Published var receiver = Receiver(status: [:])
    var releaseRequired=false
    @Published var pending:String?
    var autoSend=false
    var prefer6=false
    var revision=0
    var polling=false
    var focus:Task<String?,Never>?
    init(){
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-testMac"){
            pair=try? Pair("127.0.0.1|"+Data(repeating:42,count:32).base64EncodedString())
        }
        #endif
        if pair != nil {network=tr("正在连接…", "Connecting…")}
        loadKeys()
    }
    func loadKeys(){
        if let data=UserDefaults.standard.data(forKey:"keys:"+profile),let saved=try? JSONDecoder().decode([PadKey].self,from:data),saved.count>=PadKey.defaults.count {
            keys = saved.enumerated().map { index, key in
                guard index < PadKey.defaults.count else { return key }
                var candidate = key
                candidate.hidden = nil
                guard PadKey.builtIns.contains(where: { $0[index] == candidate }) else { return key }
                var translated = PadKey.defaults[index]
                translated.hidden = key.hidden
                return translated
            }
        }
        else {keys=PadKey.defaults}
    }
    func save(_ key:PadKey,index:Int,group:String){
        guard group==profile else{notice=tr("应用已切换，请重新编辑", "App changed. Edit again.");return}
        guard index <= keys.count else { return }
        if index == keys.count {keys.append(key)} else {keys[index]=key}
        UserDefaults.standard.set(try? JSONEncoder().encode(keys),forKey:"keys:"+profile)
    }
    func connect(_ raw:String)throws{
        let s=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        let next=try Pair(s)
        try Pair.save(s);revision+=1;receiver = Receiver(status: [:]);pair=next;app="";prefer6=false;network=tr("正在连接…", "Connecting…");notice="";loadKeys()
        Task{await poll()}
    }
    func forget(){revision+=1;receiver = Receiver(status: [:]);Pair.clear();pair=nil;app="";network=tr("尚未连接", "Disconnected");notice="";loadKeys()}
    func call(_ payload:Payload)async->Payload?{
        guard let pair else{notice=tr("请先配对电脑", "Pair a computer first");return nil}
        let id=revision
        do{
            var request = payload
            request["lang"] = appLanguage == "zh-Hans" ? "zh" : appLanguage
            let response=try await pair.request(request,prefer6:prefer6)
            guard revision==id else{return nil}
            prefer6=response.via=="IPv6"
            if let message=response.body["error"]{
                if payload["op"]=="status" {network=message;if !app.isEmpty {app="";loadKeys()}}else{notice=message}
                return nil
            }
            if let name=response.body["app"]{
                if app != name {app=name;loadKeys()}
                network=tr("已连接 · ", "Connected · ")+response.via+" · "+name
            }
            return response.body
        } catch {
            if revision==id {network=error.localizedDescription;if !app.isEmpty {app="";loadKeys()}}
            return nil
        }
    }
    func poll()async {
        guard pair != nil,!busy,!polling else{return}
        polling=true;defer{polling=false}
        let id = revision
        guard var status = await call(["op":"status"]), revision == id else { return }
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-testMac"),
           ProcessInfo.processInfo.arguments.contains("-fixtureWindows") {
            let ready = ProcessInfo.processInfo.arguments.contains("-fixtureReady")
            status = ["platform":"windows", "whisperEngine":"whisper.cpp", "whisper":ready ? "1":"0", "submit":"0"]
        }
        #endif
        receiver = Receiver(status: status)
    }
    func begin(auto:Bool){
        autoSend=auto && receiver.canSubmit;releaseRequired=autoSend;pending=nil
        focus=nil;notice=""
        guard pair != nil else{return}
        focus=Task{await call(["op":"begin"])?["token"]}
    }
    func released(){
        releaseRequired=false
        if let pending {self.pending=nil;finish(pending)}
    }
    func abandon(){
        if pending != nil {notice=tr("已存入草稿", "Saved to drafts")}
        pending=nil;focus=nil;releaseRequired=false
    }
    func transcribe(_ data:Data, language:String){
        let progress = receiver.engine + tr(" 正在转写，首次加载可能需要几分钟", " is transcribing. First load may take minutes.")
        busy=true;notice=progress
        Task {
            let terms = Vocabulary(UserDefaults.standard.string(forKey:Vocabulary.storageKey) ?? "")
            let response = await call(terms.audioRequest(data, language:language))
            busy=false
            if let text=response?["text"]{finish(text)}
            else if notice==progress {notice=tr("未收到转写结果，请检查电脑", "No transcript. Check your computer.")}
        }
    }
    func finish(_ text:String){
        draft=text
        if releaseRequired {pending=text;notice=tr("松开后发送", "Send on release");return}
        guard let focus else{notice=tr("已存入草稿", "Saved to drafts");return}
        busy=true
        Task{
            guard let token=await focus.value else{busy=false;notice=tr("未确认光标，文字已存入草稿", "Focus unconfirmed. Draft saved.");return}
            busy=false
            guard self.focus != nil,UIApplication.shared.applicationState == .active else{notice=tr("已存入草稿", "Saved to drafts");return}
            send(autoSend ? "submit":"text",text,token:token)
        }
    }
    func send(_ op:String,_ value:String,token:String?=nil){
        guard !busy else{return}
        guard pair != nil else{notice=tr("请先配对电脑", "Pair a computer first");return}
        guard !value.isEmpty,value.utf8.count<=16000 else{notice=tr("请输入 1 至 16000 字节的内容", "Enter 1–16000 bytes");return}
        var payload=["op":op,"value":value]
        payload["token"]=token
        if !app.isEmpty {payload["target"]=app}
        busy=true;notice=tr("发送中…", "Sending…")
        Task{
            let result=await call(payload)
            if let result {
                notice=op=="text" ? tr("已填入 ", "Inserted into ")+app : op=="submit" ? tr("已发送到 ", "Sent to ")+app : tr("已发送按键 · ", "Key sent · ")+value
                #if targetEnvironment(simulator)
                if let echo=result["echo"] {notice=(result["submitted"]=="1" ? tr("已自动回车 · ", "Auto-sent · "):tr("收到回传 · ", "Echo · "))+echo}
                #endif
            }else if notice==tr("发送中…", "Sending…") {notice=tr("未收到确认，请检查电脑", "No confirmation. Check computer.")}
            busy=false
        }
    }
}
@main struct VibeKeyMobileApp:App {
    var body:some Scene {WindowGroup{Home()}}
}
enum Panel:String,Identifiable {case connect,settings,edit;var id:String{rawValue}}
struct Home:View {
    @StateObject var m=Model()
    @StateObject var speech=Dictation()
    @Environment(\.scenePhase) var phase
    @AppStorage("offline") var offline=true
    @AppStorage("tap") var tapPreference=false
    @AppStorage("autoSend") var autoPreference=false
    var autoSend:Bool { autoPreference && !m.receiver.windows }
    @AppStorage("leftSide") var leftSide=false
    @AppStorage("macWhisper") var macWhisper=false
    @AppStorage("windowsWhisper") var windowsWhisper=false
    var useComputer:Bool { m.receiver.windows ? windowsWhisper && m.receiver.supportsWhisper : macWhisper }
    var computerSelection:Binding<Bool> {
        if !m.receiver.windows { return $macWhisper }
        return m.receiver.supportsWhisper ? $windowsWhisper : .constant(false)
    }
    var dictationHelp:String {
        if m.receiver.windows && !m.receiver.supportsWhisper { return m.receiver.guidance }
        if useComputer && m.app.isEmpty { return tr("请先连接电脑", "Connect a computer first.") }
        if useComputer { return m.receiver.guidance }
        return tr("关闭离线后，Apple 听写可能联网处理语音。", "Apple may process audio online when offline mode is off.")
    }
    @AppStorage("speechLocale") var speechLocale = ""
    var spokenLocale:String {
        if !speechLocale.isEmpty { return speechLocale }
        return appLanguage == "zh-Hant" ? "zh-TW" : appLanguage == "zh-Hans" ? "zh-CN" : "en-US"
    }
    var tap:Bool {!autoSend && tapPreference}
    @AppStorage("awake") var awake=false
    @State var panel:Panel?
    @State var expanded=false
    @State var editing=false
    @State var selected=0
    @State var group=""
    @State var held=false
    @State var confirm=false
    @State var confirmInterrupt = false
    @State var interruptTarget = ""
    @State var editingKey = PadKey.blank
    var visibleKeys:[Int] {
        if editing {return Array(m.keys.indices)}
        let visible = m.keys.indices.filter { m.keys[$0].hidden != true }
        return expanded ? visible : Array(visible.prefix(3))
    }
    @FocusState var typing:Bool
    var compact:Bool {UIScreen.main.bounds.height <= 700}
    let blue=Color(red:0.21,green:0.38,blue:0.93)
    let card=Color(uiColor:.secondarySystemGroupedBackground)
    let bg=Color(uiColor:.systemGroupedBackground)
    var body:some View {
        ScrollView{
            VStack(spacing:compact ? 6:16){
                HStack(spacing:9){
                    Image(systemName:"waveform").foregroundStyle(blue)
                    Text(Bundle.main.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String ?? tr("声键", "Vibe Key Mobile")).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                    Button {panel = .settings} label:{Image(systemName:"slider.horizontal.3").frame(width:46,height:46)}
                    .accessibilityLabel(tr("设置", "Settings")).foregroundStyle(.primary).disabled(speech.active||m.busy||m.pending != nil)
                }.font(.title2)
                Button{panel = .connect}label:{
                    HStack(spacing:10){
                        Image(systemName:"desktopcomputer")
                        Text(m.network).font(.subheadline).multilineTextAlignment(.leading)
                        Spacer()
                        Text(m.pair==nil ? tr("配对电脑", "Pair computer"):tr("管理", "Manage")).foregroundStyle(Color.accentColor).font(.subheadline.bold())
                    }.foregroundStyle(m.app.isEmpty ? Color.secondary:Color.primary)
                        .padding(.horizontal,16).frame(minHeight:compact ? 48:58).background(card,in:.rect(cornerRadius:18))
                }.disabled(speech.active||m.busy||m.pending != nil).accessibilityIdentifier("connection")
                VStack(spacing:8){
                    HStack{
                        Text(editing ? tr("选择按键", "Choose key"):m.profile.isEmpty ? tr("快捷键", "Shortcuts"):m.profile+tr(" 快捷键", " shortcuts")).font(.headline)
                        Spacer()
                        Button(expanded ? tr("收起", "Less"):tr("更多", "More")){expanded.toggle()}.frame(minWidth:46,minHeight:44)
                        Button(editing ? tr("完成", "Done"):tr("编辑", "Edit")){editing.toggle();if editing{expanded=true}}.frame(minWidth:46,minHeight:44)
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:10){
                        ForEach(visibleKeys,id:\.self){i in
                            let key=m.keys[i]
                            Button{
                                if editing{edit(i)}
                                else if key.phrase != nil{m.send("text",key.phrase ?? "")}
                                else if key.action.lowercased()=="ctrl+c" {
                                    interruptTarget=m.app
                                    confirmInterrupt=true
                                } else {m.send("key",key.action)}
                            } label:{
                                VStack(spacing:5){
                                    Image(systemName:editing ? (key.hidden == true ? "eye.slash" : "pencil"):key.icon).font(.title3).frame(height:24)
                                    Text(key.name).font(.subheadline.weight(.medium))
                                    Text(key.shortcut).font(.caption).foregroundStyle(.secondary)
                                }.foregroundStyle(.primary).frame(maxWidth:.infinity,minHeight:compact ? 68:82).padding(.vertical,6)
                                    .background(card,in:.rect(cornerRadius:17))
                            }.buttonStyle(.plain).disabled(m.busy||speech.active||m.pending != nil).accessibilityIdentifier("key-\(i)")
                                .contextMenu{Button(tr("替换按键", "Replace key")){edit(i)}}
                        }
                        if editing {
                            Button { edit(m.keys.count) } label:{
                                Label(tr("添加按键", "Add key"),systemImage:"plus")
                                    .frame(maxWidth:.infinity,minHeight:68)
                            }.accessibilityIdentifier("addKey")
                        }
                    }
                    .alert(tr("发送 Ctrl+C？", "Send Ctrl+C?"),isPresented:$confirmInterrupt){
                        Button(tr("取消", "Cancel"),role:.cancel){}
                        Button(tr("发送", "Send"),role:.destructive){
                            guard !interruptTarget.isEmpty,m.app==interruptTarget else{
                                m.notice=tr("目标已变化，请重试", "Target changed. Try again.");return
                            }
                            m.send("key","Ctrl+C")
                        }
                    } message:{Text(interruptTarget + " · " + tr("可能中断正在执行的任务或退出终端。", "This can interrupt a task or exit the terminal."))}
                }
                VStack(spacing:6){
                    HStack{
                        Text(tr("草稿", "Draft")).font(.headline);Spacer()
                        Button(tr("清空", "Clear")){confirm=true}.disabled(m.draft.isEmpty).frame(minWidth:46,minHeight:44)
                    }
                    VStack(alignment:.leading,spacing:0){
                        ZStack(alignment:.topLeading){
                            if m.draft.isEmpty && speech.partial.isEmpty{
                                Text(tr("识别结果会保存在这里，也可手动输入", "Dictate or type here")).foregroundStyle(.secondary).padding(.top,9).padding(.horizontal,5).allowsHitTesting(false)
                            }
                            TextEditor(text:$m.draft).scrollContentBackground(.hidden).focused($typing).accessibilityIdentifier("draft")
                                .opacity(speech.partial.isEmpty ? 1:0).disabled(speech.active)
                            if !speech.partial.isEmpty{Text(speech.partial).padding(6)}
                        }.frame(minHeight:compact ? 64:110,idealHeight:compact ? 64:136)
                        Divider()
                        HStack{
                            Text("\(m.draft.count) " + tr("字", "characters")).font(.footnote).foregroundStyle(.secondary)
                            Spacer()
                            Button {typing=false;m.send("text",m.draft)}label:{Label(tr("填入光标", "Insert"),systemImage:"text.cursor").font(.subheadline.weight(.medium)).frame(minHeight:48)}
                                .disabled(m.busy || m.draft.isEmpty || speech.active)
                        }.padding(.horizontal,5)
                    }.padding(.horizontal,12).padding(.top,8).background(card,in:.rect(cornerRadius:18))
                }
            }.padding(.horizontal,18).padding(.vertical,8).frame(maxWidth:540)
        }.scrollDismissesKeyboard(.interactively).background(bg)
        .safeAreaInset(edge:.bottom,spacing:0){bottom}
        .sheet(item:$panel){which in
            switch which {
            case .connect: PairPanel(m:m)
            case .settings: NavigationStack{Form{
                Section{
                    if m.receiver.windows {
                        Text(tr("Windows 仅支持手动发送", "Windows supports manual send only"))
                    } else {
                        Toggle(tr("松开自动发送", "Auto-send on release"),isOn:$autoPreference).accessibilityIdentifier("autoSend")
                    }
                    if !autoSend{
                        Picker(tr("发送键位置", "Send button position"),selection:$leftSide){Text(tr("左侧", "Left")).tag(true);Text(tr("右侧", "Right")).tag(false)}.pickerStyle(.segmented)
                        Toggle(tr("点击开始和结束录音", "Tap to start and stop recording"),isOn:$tapPreference)
                    }
                }header:{Text(autoSend ? tr("自动发送", "Auto-send"):tr("手动发送 · 发送键位置", "Manual send · Button position"))} footer:{Text(autoSend ? tr("松开后填入并回车。在终端可能直接执行命令。", "Release to insert and press Enter. This can run terminal commands."):tr("松开填入文字，再点发送键回车。", "Release to insert, then tap Send for Enter."))}
                Section{
                    Picker(tr("听写语言", "Spoken language"), selection:$speechLocale) {
                        Text(tr("默认", "Default") + " · " + (appLanguage.hasPrefix("zh") ? "中文" : "English")).tag("")
                        Text("普通话（中国大陆）").tag("zh-CN")
                        Text("國語（台灣）").tag("zh-TW")
                        Text("English (US)").tag("en-US")
                    }
                    Toggle(tr("使用 ", "Use ") + m.receiver.engine, isOn:computerSelection)
                        .disabled(!m.receiver.supportsWhisper && !useComputer)
                        .accessibilityIdentifier("computerWhisper")
                    if useComputer {
                        NavigationLink(destination:VocabularyPanel()) {
                            Label(tr("自定义词库", "Custom vocabulary"), systemImage:"text.book.closed")
                        }.accessibilityIdentifier("editVocabulary")
                    }
                    if !useComputer {Toggle(tr("Apple 离线听写", "Apple offline dictation"),isOn:$offline)}
                }header:{Text(tr("语音识别", "Dictation"))} footer:{Text(dictationHelp)}
                Toggle(tr("按电脑应用切换键盘", "Switch layouts by app"),isOn:$m.automatic)
                Toggle(tr("使用时保持亮屏", "Keep screen on"),isOn:$awake)
            }.navigationTitle(tr("设置", "Settings")).toolbar{Button(tr("完成", "Done")){panel=nil}}}
            case .edit: KeyPanel(key:editingKey,index:selected,adding:selected == m.keys.count){m.save($0,index:selected,group:group)}
            }
        }
        .confirmationDialog(tr("清空当前草稿？", "Clear current draft?"),isPresented:$confirm){Button(tr("清空草稿", "Clear draft"),role:.destructive){m.draft=""}}
        .toolbar{ToolbarItemGroup(placement:.keyboard){Spacer();Button(tr("完成", "Done")){typing=false}}}
        .onAppear{speech.result={[weak m] text in m?.finish(text)};speech.recorded={[weak m] data, language in m?.transcribe(data, language:language)}}
        .onChange(of:autoSend){_,_ in m.notice="";speech.caption=""}
        .onChange(of:useComputer){_,_ in m.notice="";speech.caption=""}
        .onChange(of:awake){_,on in UIApplication.shared.isIdleTimerDisabled=on}
        .task(id:phase){
            UIApplication.shared.isIdleTimerDisabled=awake && phase == .active
            guard phase == .active else{held=false;m.abandon();if speech.active{speech.cancel()};return}
            while !Task.isCancelled {
                if !speech.active && m.pending==nil {await m.poll()}
                try? await Task.sleep(nanoseconds:3_000_000_000)
            }
        }
    }
    func edit(_ i:Int){
        selected=i;group=m.profile
        editingKey=m.keys.indices.contains(i) ? m.keys[i] : .blank
        panel = .edit
    }
    func start(){
        guard !m.busy,!speech.active,m.pending==nil else{return}
        speech.caption=""
        if useComputer && (!m.receiver.ready || m.app.isEmpty){m.notice=dictationHelp;return}
        if autoSend && !m.app.isEmpty && !m.receiver.canSubmit {m.notice=tr("此接收端不支持自动发送，请切换为手动发送", "Auto-send unavailable. Switch to manual send.");return}
        typing=false;speech.start(offline:offline,remote:useComputer ? m.receiver.engine : nil,locale:spokenLocale)
        if speech.active {m.begin(auto:autoSend);UIImpactFeedbackGenerator(style:.medium).impactOccurred()}
    }
    var feedback:String {
        if !speech.caption.isEmpty{return speech.caption}
        if !m.notice.isEmpty{return m.notice}
        return (useComputer ? m.receiver.engine:offline ? tr("离线听写", "Offline"):tr("系统听写", "System dictation"))+"  ·  "+(m.app.isEmpty ? (useComputer ? tr("请连接电脑", "Connect a computer"):tr("未连接时保存到草稿", "Save draft when offline")):autoSend ? tr("松开后自动回车", "Enter on release"):tr("自动填入，手动发送", "Insert, then send manually"))
    }
    var sendButton:some View {
                Button{m.send("key","Enter")}label:{
                    VStack(spacing:10){Image(systemName:"paperplane.fill").font(.title2);Text(tr("发送", "Send")).font(.headline)}
                        .frame(width:88,height:104).background(blue.opacity(0.13),in:.rect(cornerRadius:22))
                }.accessibilityLabel(tr("发送", "Send")).disabled(m.busy||speech.active||m.pending != nil)
    }
    var bottom:some View {
        VStack(spacing:8){
            HStack{
                Text(feedback).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                if speech.active || m.pending != nil {Button(tr("取消录音", "Cancel recording")){m.abandon();speech.cancel();m.notice=tr("已取消录音", "Recording cancelled")}.font(.subheadline)}
            }.frame(height:44)
            HStack(spacing:10){
                if !autoSend && leftSide {sendButton}
                VStack(spacing:10){
                    HStack(spacing:14){
                        Image(systemName:"waveform").opacity(0.6)
                        Image(systemName:speech.active ? "stop.fill":"mic.fill")
                        Image(systemName:"waveform").opacity(0.6)
                    }.font(.title2)
                    Text(speech.finishing ? tr("识别中…", "Recognizing…"):speech.active ? (autoSend ? tr("松开发送", "Release to send"):tap ? tr("点击结束", "Tap to stop"):tr("松开结束", "Release to stop")):(autoSend ? tr("按住说话 · 松开发送", "Hold to talk · Release to send"):tap ? tr("点击说话", "Tap to talk"):tr("按住说话", "Hold to talk"))).font(.title3.bold())
                }.frame(maxWidth:.infinity,minHeight:104).foregroundStyle(.white)
                    .background(LinearGradient(colors:speech.active ? [.red,.pink]:[blue,Color.indigo],startPoint:.topLeading,endPoint:.bottomTrailing),in:.rect(cornerRadius:23))
                    .contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged{_ in
                        if !held {held=true;if !tap{start()}}
                    }.onEnded{_ in
                        held=false;m.released()
                        if tap && !speech.active{start()}else{speech.stop()}
                    }).accessibilityElement(children:.combine).accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("mic")
                    .accessibilityAction{if speech.active{m.released();speech.stop()}else{start()}}
                if !autoSend && !leftSide {sendButton}
            }
        }.padding(.horizontal,18).padding(.bottom,8).frame(maxWidth:540).background(bg)
    }
}


let supportedLanguages = ["en","zh-Hans","zh-Hant","ja","ko","es","pt","fr","de","ru"]
let appLanguage = Bundle.main.preferredLocalizations.first ?? "en"

func tr(_ zh:String, _ en:String) -> String {
    localized(zh, en, appLanguage)
}

private func localized(_ zh:String, _ en:String, _ language:String) -> String {
    if language == "zh-Hant" {
        return zh.applyingTransform(StringTransform("Hans-Hant"), reverse:false) ?? zh
    }
    if language.hasPrefix("zh") { return zh }
    return languageBundles[language]?.localizedString(forKey:en, value:en, table:nil) ?? en
}

private let languageBundles: [String:Bundle] = Dictionary(uniqueKeysWithValues:
    supportedLanguages.compactMap { code -> (String,Bundle)? in
        guard let url = Bundle.main.url(forResource:code,withExtension:"lproj"),
              let bundle = Bundle(url:url) else { return nil }
        return (code,bundle)
    })
