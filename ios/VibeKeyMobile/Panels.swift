import SwiftUI
struct KeyPanel:View {
    @Environment(\.dismiss) var dismiss
    @State var key:PadKey
    let index:Int
    let adding:Bool
    let save:(PadKey)->Void
    var body:some View {
        NavigationStack {
            Form{
                Section(tr("按键名称", "Key name")){TextField(tr("名称", "Name"),text:$key.name).accessibilityIdentifier("keyName")}
                Section{
                    TextField(tr("动作", "Action"),text:$key.action,axis:.vertical).accessibilityIdentifier("keyAction").textInputAutocapitalization(.never).autocorrectionDisabled()
                }header:{Text(tr("电脑快捷键或常用语", "Shortcut or phrase"))}footer:{Text(tr("例如 Cmd+Shift+P、Enter、Esc 或 文本:继续执行", "Try Cmd+Shift+P, Enter, Esc or text:Continue"))}
                if !adding {
                    Toggle(tr("隐藏按键", "Hide key"),isOn:Binding(get:{key.hidden == true},set:{key.hidden=$0}))
                        .accessibilityIdentifier("hideKey")
                }
                if PadKey.defaults.indices.contains(index) {
                    Button(tr("恢复默认", "Reset")){key=PadKey.defaults[index]}
                }
            }.navigationTitle(adding ? tr("添加按键", "Add key") : tr("替换按键", "Replace key")).navigationBarTitleDisplayMode(.inline)
                .toolbar{
                    ToolbarItem(placement:.cancellationAction){Button(tr("取消", "Cancel")){dismiss()}}
                    ToolbarItem(placement:.confirmationAction){Button(tr("保存", "Save")){
                        if !PadKey.defaults.indices.contains(index) || key.action != PadKey.defaults[index].action{key.icon=key.phrase != nil ? "text.bubble":"keyboard"}
                        save(key);dismiss()
                    }.disabled(!key.valid)}
                }
        }
    }
}
struct PairPanel:View {
    @ObservedObject var m:Model
    @Environment(\.dismiss) var dismiss
    @State var code=""
    @State var scanning=false
    @State var error=""
    func pair(_ raw:String){
        do{try m.connect(raw);dismiss()}catch{self.error=error.localizedDescription}
    }
    var body:some View {
        NavigationStack{
            Form {
                Section{
                    Button{scanning=true}label:{Label(tr("扫码配对", "Scan QR code"),systemImage:"qrcode.viewfinder")}
                }footer:{Text(tr("在同一 Wi-Fi 下，选择 Mac 菜单的「Wi-Fi 双栈配对」或 Windows 的「显示配对码」。只扫描自己的电脑。", "On the same Wi-Fi, choose Wi-Fi pairing on Mac or Show QR code on Windows. Scan only your own computer."))}
                Section(tr("手动配对", "Pair manually")){
                    SecureField(tr("粘贴配对串", "Paste pairing code"),text:$code).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button(tr("连接", "Connect")){pair(code)}.disabled(code.isEmpty)
                }
                if !error.isEmpty {Text(error).foregroundStyle(.red)}
                if let p=m.pair {
                    Section(tr("当前电脑", "Computer")){Text(p.ip);Button(tr("忘记此设备", "Forget device"),role:.destructive){m.forget();dismiss()}}
                }
            }.navigationTitle(tr("连接电脑", "Connect computer")).toolbar{Button(tr("完成", "Done")){dismiss()}}
            .sheet(isPresented:$scanning){
                ZStack(alignment:.topTrailing){
                    Scanner{value in
                        scanning=false
                        if let value{pair(value)}else{error=tr("相机不可用，可手动粘贴配对串", "Camera unavailable. Paste pairing code.")}
                    }
                    Button(tr("取消", "Cancel")){scanning=false}.buttonStyle(.borderedProminent).padding()
                }
            }
        }
    }
}

struct VocabularyPanel:View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft = UserDefaults.standard.string(forKey:Vocabulary.storageKey) ?? ""

    var body:some View {
        let value = Vocabulary(draft)
        Form {
            Section {
                TextEditor(text:$draft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .frame(minHeight:150)
                    .accessibilityLabel(tr("每行一个词", "One term per line"))
                    .accessibilityIdentifier("vocabularyEditor")
                HStack {
                    Text("\(value.bytes) / \(Vocabulary.limit) " + tr("字节", "bytes"))
                        .monospacedDigit().foregroundStyle(.secondary)
                    Spacer()
                    Button(tr("清空", "Clear"), role:.destructive) { draft = "" }
                        .buttonStyle(.borderless).frame(minHeight:44)
                        .disabled(draft.isEmpty).accessibilityIdentifier("clearVocabulary")
                }
                if !value.valid {
                    Label(value.unsafe
                        ? tr("请移除控制字符和 <| 标记。", "Remove control characters and <| markers.")
                        : tr("请删减词条后再保存。", "Shorten the list before saving."),
                        systemImage:"exclamationmark.triangle")
                        .foregroundStyle(.red).accessibilityIdentifier("vocabularyError")
                }
            } header: {
                Text(tr("每行一个词，如 Nuxt、SwiftUI", "One term per line, e.g. Nuxt or SwiftUI"))
            } footer: {
                Text(tr("自动去掉空行和重复词，按逗号和空格连接后计算 UTF-8 字节数。", "Empty lines and duplicates are removed. The UTF-8 byte count includes a comma and space between terms."))
            }
            Section {
                Label(tr("词库保存在此 iPhone 上。仅在使用电脑转写时，才随录音加密发送给配对电脑。词条仅作识别提示，不会强制替换文字。", "Your list stays on this iPhone until you use computer transcription. It is sent encrypted with the recording only to the paired computer. Terms guide recognition without forcing replacements."), systemImage:"lock")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(tr("自定义词库", "Custom vocabulary"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement:.confirmationAction) {
                Button(tr("保存", "Save")) {
                    guard value.valid else { return }
                    UserDefaults.standard.set(value.lines, forKey:Vocabulary.storageKey)
                    dismiss()
                }.disabled(!value.valid).accessibilityIdentifier("saveVocabulary")
            }
        }
    }
}
