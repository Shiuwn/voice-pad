import SwiftUI
struct KeyPanel:View {
    @Environment(\.dismiss) var dismiss
    @State var key:PadKey
    let index:Int
    let save:(PadKey)->Void
    var body:some View {
        NavigationStack {
            Form{
                Section("按键名称"){TextField("名称",text:$key.name).accessibilityIdentifier("keyName")}
                Section{
                    TextField("动作",text:$key.action,axis:.vertical).textInputAutocapitalization(.never).autocorrectionDisabled()
                }header:{Text("Mac 快捷键或常用语")}footer:{Text("例如 Cmd+Shift+P、Enter、Esc 或 文本:继续执行")}
                Button("恢复默认"){key=PadKey.defaults[index]}
            }.navigationTitle("替换按键").navigationBarTitleDisplayMode(.inline)
                .toolbar{
                    ToolbarItem(placement:.cancellationAction){Button("取消"){dismiss()}}
                    ToolbarItem(placement:.confirmationAction){Button("保存"){
                        if key.action != PadKey.defaults[index].action{key.icon=key.action.hasPrefix("文本:") ? "text.bubble":"keyboard"}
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
                    Button{scanning=true}label:{Label("扫码配对",systemImage:"qrcode.viewfinder")}
                }footer:{Text("在同一 Wi-Fi 下，打开 Mac 菜单栏的声键，选择 Wi-Fi 双栈配对。只扫描自己的 Mac。")}
                Section("手动配对"){
                    SecureField("粘贴配对串",text:$code).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("连接"){pair(code)}.disabled(code.isEmpty)
                }
                if !error.isEmpty {Text(error).foregroundStyle(.red)}
                if let p=m.pair {
                    Section("当前 Mac"){Text(p.ip);Button("忘记此设备",role:.destructive){m.forget();dismiss()}}
                }
            }.navigationTitle("连接 Mac").toolbar{Button("完成"){dismiss()}}
            .sheet(isPresented:$scanning){
                ZStack(alignment:.topTrailing){
                    Scanner{value in
                        scanning=false
                        if let value{pair(value)}else{error="相机不可用，可手动粘贴配对串"}
                    }
                    Button("取消"){scanning=false}.buttonStyle(.borderedProminent).padding()
                }
            }
        }
    }
}
