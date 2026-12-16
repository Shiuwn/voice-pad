import SwiftUI
import UIKit

struct PadKey:Codable,Equatable {
    var name:String
    var action:String
    var icon:String
    static let defaults = [
        PadKey(name:"撤销",action:"Cmd+Z",icon:"arrow.uturn.backward"),
        PadKey(name:"换行",action:"Shift+Enter",icon:"return"),
        PadKey(name:"粘贴",action:"Cmd+V",icon:"doc.on.clipboard"),
        PadKey(name:"取消",action:"Esc",icon:"xmark.circle"),
        PadKey(name:"新会话",action:"Cmd+N",icon:"plus.square"),
        PadKey(name:"全选",action:"Cmd+A",icon:"square.dashed"),
        PadKey(name:"切换应用",action:"Cmd+Tab",icon:"arrow.left.arrow.right"),
        PadKey(name:"继续",action:"文本:继续执行，完成后验证。",icon:"text.bubble"),
        PadKey(name:"复制",action:"Cmd+C",icon:"doc.on.doc")]
    var shortcut:String {
        action.hasPrefix("文本:") ? "常用语" : action.replacingOccurrences(of:"Cmd+",with:"⌘ ").replacingOccurrences(of:"Shift+",with:"⇧ ").replacingOccurrences(of:"Ctrl+",with:"⌃ ").replacingOccurrences(of:"Alt+",with:"⌥ ")
    }
    var valid:Bool {
        !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        ((action.hasPrefix("文本:") && action.count>3) || action.range(of:"(?i)^((cmd|ctrl|alt|option|shift)[+])*([a-z0-9=-]|enter|tab|esc|space|delete|left|right|up|down|f7)$",options:.regularExpression) != nil)
    }
}
@MainActor final class Model:ObservableObject {
    @Published var pair=Pair.load()
    @Published var app=""
    @Published var network="尚未连接"
    @Published var notice=""
    @Published var draft=""
    @Published var busy=false
    @Published var keys=PadKey.defaults
    @Published var automatic=UserDefaults.standard.bool(forKey:"automatic") {
        didSet {UserDefaults.standard.set(automatic,forKey:"automatic");loadKeys()}
    }
    var profile:String {automatic ? app : ""}
    @Published var macReady=false
    @Published var macSubmit=false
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
        if pair != nil {network="正在连接…"}
        loadKeys()
    }
    func loadKeys(){
        if let data=UserDefaults.standard.data(forKey:"keys:"+profile),let saved=try? JSONDecoder().decode([PadKey].self,from:data),saved.count==9 {keys=saved}
        else {keys=PadKey.defaults}
    }
    func save(_ key:PadKey,index:Int,group:String){
        guard group==profile else{notice="应用已切换，请重新编辑";return}
        keys[index]=key
        UserDefaults.standard.set(try? JSONEncoder().encode(keys),forKey:"keys:"+profile)
    }
    func connect(_ raw:String)throws{
        let s=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        let next=try Pair(s)
        try Pair.save(s);revision+=1;pair=next;app="";prefer6=false;network="正在连接…";notice="";loadKeys()
        Task{await poll()}
    }
    func forget(){revision+=1;Pair.clear();pair=nil;app="";network="尚未连接";notice="";loadKeys()}
    func call(_ payload:Payload)async->Payload?{
        guard let pair else{notice="请先配对 Mac";return nil}
        let id=revision
        do{
            let response=try await pair.request(payload,prefer6:prefer6)
            guard revision==id else{return nil}
            prefer6=response.via=="IPv6"
            if let message=response.body["error"]{
                if payload["op"]=="status" {network=message}else{notice=message}
                return nil
            }
            if let name=response.body["app"]{
                if app != name {app=name;loadKeys()}
                network="已连接 · "+response.via+" · "+name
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
        let status=await call(["op":"status"])
        macReady=status?["whisper"]=="1"
        macSubmit=status?["submit"]=="1"
    }
    func begin(auto:Bool){
        autoSend=auto;releaseRequired=auto;pending=nil
        focus=nil;notice=""
        guard pair != nil else{return}
        focus=Task{await call(["op":"begin"])?["token"]}
    }
    func released(){
        releaseRequired=false
        if let pending {self.pending=nil;finish(pending)}
    }
    func abandon(){
        if pending != nil {notice="已存入草稿"}
        pending=nil;focus=nil;releaseRequired=false
    }
    func transcribe(_ data:Data){
        busy=true;notice="Mac 正在转写，首次加载可能需要几分钟"
        Task {
            let response=await call(["op":"audio","value":data.base64EncodedString()])
            busy=false
            if let text=response?["text"]{finish(text)}
            else if notice=="Mac 正在转写，首次加载可能需要几分钟"{notice="未收到转写结果，请检查 Mac"}
        }
    }
    func finish(_ text:String){
        draft=text
        if releaseRequired {pending=text;notice="松开后发送";return}
        guard let focus else{notice="已存入草稿";return}
        busy=true
        Task{
            guard let token=await focus.value else{busy=false;notice="未确认光标，文字已存入草稿";return}
            busy=false
            guard self.focus != nil,UIApplication.shared.applicationState == .active else{notice="已存入草稿";return}
            send(autoSend ? "submit":"text",text,token:token)
        }
    }
    func send(_ op:String,_ value:String,token:String?=nil){
        guard !busy else{return}
        guard pair != nil else{notice="请先配对 Mac";return}
        guard !value.isEmpty,value.utf8.count<=16000 else{notice="请输入 1 至 16000 字节的内容";return}
        var payload=["op":op,"value":value]
        payload["token"]=token
        if !app.isEmpty {payload["target"]=app}
        busy=true;notice="发送中…"
        Task{
            let result=await call(payload)
            if let result {
                notice=op=="text" ? "已填入 "+app : op=="submit" ? "已发送到 "+app : "已发送按键 · "+value
                #if targetEnvironment(simulator)
                if let echo=result["echo"] {notice=(result["submitted"]=="1" ? "已自动回车 · ":"收到回传 · ")+echo}
                #endif
            }else if notice=="发送中…" {notice="未收到确认，请检查 Mac"}
            busy=false
        }
    }
}
@main struct VoicePadApp:App {
    var body:some Scene {WindowGroup{Home()}}
}
enum Panel:String,Identifiable {case connect,settings,edit;var id:String{rawValue}}
struct Home:View {
    @StateObject var m=Model()
    @StateObject var speech=Dictation()
    @Environment(\.scenePhase) var phase
    @AppStorage("offline") var offline=true
    @AppStorage("tap") var tapPreference=false
    @AppStorage("autoSend") var autoSend=false
    @AppStorage("leftSide") var leftSide=false
    @AppStorage("macWhisper") var macWhisper=false
    var tap:Bool {!autoSend && tapPreference}
    @AppStorage("awake") var awake=false
    @State var panel:Panel?
    @State var expanded=false
    @State var editing=false
    @State var selected=0
    @State var group=""
    @State var held=false
    @State var confirm=false
    @State var clearCLI=false
    @State var cliTarget=""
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
                    Text("声键").font(.title2.bold())
                    Spacer()
                    Button {panel = .settings} label:{Image(systemName:"slider.horizontal.3").frame(width:46,height:46)}
                    .accessibilityLabel("设置").foregroundStyle(.primary).disabled(speech.active||m.busy||m.pending != nil)
                }.font(.title2)
                Button{panel = .connect}label:{
                    HStack(spacing:10){
                        Image(systemName:"desktopcomputer")
                        Text(m.network).font(.subheadline).multilineTextAlignment(.leading)
                        Spacer()
                        Text(m.pair==nil ? "配对 Mac":"管理").foregroundStyle(Color.accentColor).font(.subheadline.bold())
                    }.foregroundStyle(m.app.isEmpty ? Color.secondary:Color.primary)
                        .padding(.horizontal,16).frame(minHeight:compact ? 48:58).background(card,in:.rect(cornerRadius:18))
                }.disabled(speech.active||m.busy||m.pending != nil).accessibilityIdentifier("connection")
                VStack(spacing:8){
                    HStack{
                        Text(editing ? "选择按键":m.profile.isEmpty ? "快捷键":m.profile+" 快捷键").font(.headline)
                        Spacer()
                        Button(expanded ? "收起":"更多"){expanded.toggle()}.frame(minWidth:46,minHeight:44)
                        Button(editing ? "完成":"编辑"){editing.toggle();if editing{expanded=true}}.frame(minWidth:46,minHeight:44)
                    }
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:10){
                        ForEach(0..<(expanded ? 9:3),id:\.self){i in
                            let key=m.keys[i]
                            Button{
                                if editing{edit(i)}
                                else if key.action.hasPrefix("文本:"){m.send("text",String(key.action.dropFirst(3)))}
                                else{m.send("key",key.action)}
                            } label:{
                                VStack(spacing:5){
                                    Image(systemName:editing ? "pencil":key.icon).font(.title3).frame(height:24)
                                    Text(key.name).font(.subheadline.weight(.medium))
                                    Text(key.shortcut).font(.caption).foregroundStyle(.secondary)
                                }.foregroundStyle(.primary).frame(maxWidth:.infinity,minHeight:compact ? 68:82).padding(.vertical,6)
                                    .background(card,in:.rect(cornerRadius:17))
                            }.buttonStyle(.plain).disabled(m.busy||speech.active||m.pending != nil).accessibilityIdentifier("key-\(i)")
                                .contextMenu{Button("替换按键"){edit(i)}}
                        }
                    }
                }
                HStack(spacing:10){
                    Button("CLI 撤销 · F7"){m.send("key","F7")}
                        .frame(maxWidth:.infinity,minHeight:48).background(card,in:.rect(cornerRadius:16))
                    Button("清空 CLI"){
                        guard !m.app.isEmpty else{m.notice="请先连接 Mac 并聚焦 Codex CLI";return}
                        cliTarget=m.app;clearCLI=true
                    }.foregroundStyle(.red).frame(maxWidth:.infinity,minHeight:48).background(card,in:.rect(cornerRadius:16))
                    .alert("清空 Codex CLI 草稿？",isPresented:$clearCLI){
                        Button("取消",role:.cancel){}
                        Button("清空草稿",role:.destructive){
                            guard !cliTarget.isEmpty,m.app==cliTarget else{m.notice="目标已变化，未清空";return}
                            m.send("key","Ctrl+C")
                        }
                    }message:{Text("将向 "+cliTarget+" 发送 Ctrl+C。请确认焦点在有文字的 Codex 输入框内。草稿为空时可能中断任务或退出。")}
                }.font(.subheadline.weight(.medium)).disabled(m.busy||speech.active||m.pending != nil)
                VStack(spacing:6){
                    HStack{
                        Text("草稿").font(.headline);Spacer()
                        Button("清空"){confirm=true}.disabled(m.draft.isEmpty).frame(minWidth:46,minHeight:44)
                    }
                    VStack(alignment:.leading,spacing:0){
                        ZStack(alignment:.topLeading){
                            if m.draft.isEmpty && speech.partial.isEmpty{
                                Text("识别结果会保存在这里，也可手动输入").foregroundStyle(.secondary).padding(.top,9).padding(.horizontal,5).allowsHitTesting(false)
                            }
                            TextEditor(text:$m.draft).scrollContentBackground(.hidden).focused($typing).accessibilityIdentifier("draft")
                                .opacity(speech.partial.isEmpty ? 1:0).disabled(speech.active)
                            if !speech.partial.isEmpty{Text(speech.partial).padding(6)}
                        }.frame(minHeight:compact ? 64:110,idealHeight:compact ? 64:136)
                        Divider()
                        HStack{
                            Text("\(m.draft.count) 字").font(.footnote).foregroundStyle(.secondary)
                            Spacer()
                            Button {typing=false;m.send("text",m.draft)}label:{Label("填入光标",systemImage:"text.cursor").font(.subheadline.weight(.medium)).frame(minHeight:48)}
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
                    Toggle("松开自动发送",isOn:$autoSend).accessibilityIdentifier("autoSend")
                    if !autoSend{
                        Picker("发送键位置",selection:$leftSide){Text("左侧").tag(true);Text("右侧").tag(false)}.pickerStyle(.segmented)
                        Toggle("点击开始和结束录音",isOn:$tapPreference)
                    }
                }header:{Text(autoSend ? "自动发送":"手动发送 · 发送键位置")}
                footer:{Text(autoSend ? "松开后填入并回车。在终端可能直接执行命令。":"松开填入文字，再点发送键回车。")}
                Section{
                    Toggle("使用 Mac WhisperKit",isOn:$macWhisper)
                    if !macWhisper {Toggle("Apple 离线中文识别",isOn:$offline)}
                }header:{Text("语音识别")}
                footer:{Text(macWhisper ? (m.macReady ? "模型已就绪，录音会加密发送到配对的 Mac。":"请先在 Mac 声键菜单下载模型。"):"关闭离线后，Apple 听写可能联网处理语音。")}
                Toggle("按 Mac 应用切换键盘",isOn:$m.automatic)
                Toggle("使用时保持亮屏",isOn:$awake)
            }.navigationTitle("设置").toolbar{Button("完成"){panel=nil}}}
            case .edit: KeyPanel(key:m.keys[selected],index:selected){m.save($0,index:selected,group:group)}
            }
        }
        .confirmationDialog("清空当前草稿？",isPresented:$confirm){Button("清空草稿",role:.destructive){m.draft=""}}
        .toolbar{ToolbarItemGroup(placement:.keyboard){Spacer();Button("完成"){typing=false}}}
        .onAppear{speech.result={[weak m] text in m?.finish(text)};speech.recorded={[weak m] data in m?.transcribe(data)}}
        .onChange(of:autoSend){_,_ in m.notice="";speech.caption=""}
        .onChange(of:macWhisper){_,_ in m.notice="";speech.caption=""}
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
    func edit(_ i:Int){selected=i;group=m.profile;panel = .edit}
    func start(){
        guard !m.busy,!speech.active,m.pending==nil else{return}
        speech.caption=""
        if macWhisper && (!m.macReady || m.app.isEmpty){m.notice="请连接 Mac 并在声键菜单下载 WhisperKit";return}
        if autoSend && !m.app.isEmpty && !m.macSubmit {m.notice="请连接 Mac 声键 0.3 或更高版本";return}
        typing=false;speech.start(offline:offline,mac:macWhisper)
        if speech.active {m.begin(auto:autoSend);UIImpactFeedbackGenerator(style:.medium).impactOccurred()}
    }
    var feedback:String {
        if !speech.caption.isEmpty{return speech.caption}
        if !m.notice.isEmpty{return m.notice}
        return (macWhisper ? "WhisperKit":offline ? "离线中文":"系统听写")+"  ·  "+(m.app.isEmpty ? (macWhisper ? "请连接 Mac":"未连接时保存到草稿"):autoSend ? "松开后自动回车":"自动填入，手动发送")
    }
    var sendButton:some View {
                Button{m.send("key","Enter")}label:{
                    VStack(spacing:10){Image(systemName:"paperplane.fill").font(.title2);Text("发送").font(.headline)}
                        .frame(width:88,height:104).background(blue.opacity(0.13),in:.rect(cornerRadius:22))
                }.accessibilityLabel("发送").disabled(m.busy||speech.active||m.pending != nil)
    }
    var bottom:some View {
        VStack(spacing:8){
            HStack{
                Text(feedback).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                if speech.active || m.pending != nil {Button("取消录音"){m.abandon();speech.cancel();m.notice="已取消录音"}.font(.subheadline)}
            }.frame(height:44)
            HStack(spacing:10){
                if !autoSend && leftSide {sendButton}
                VStack(spacing:10){
                    HStack(spacing:14){
                        Image(systemName:"waveform").opacity(0.6)
                        Image(systemName:speech.active ? "stop.fill":"mic.fill")
                        Image(systemName:"waveform").opacity(0.6)
                    }.font(.title2)
                    Text(speech.finishing ? "识别中…":speech.active ? (autoSend ? "松开发送":tap ? "点击结束":"松开结束"):(autoSend ? "按住说话 · 松开发送":tap ? "点击说话":"按住说话")).font(.title3.bold())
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
