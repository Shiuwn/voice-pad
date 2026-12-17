import Foundation

struct Vocabulary {
    static let limit = 200
    static let storageKey = "whisperVocabulary"
    let lines:String
    let prompt:String
    let unsafe:Bool
    var bytes:Int { prompt.utf8.count }
    var valid:Bool { !unsafe && bytes <= Self.limit }

    init(_ raw:String) {
        var seen = Set<String>()
        let terms = raw.components(separatedBy:CharacterSet(charactersIn:"\r\n\u{2028}\u{2029}"))
        unsafe = raw.contains("<|") || terms.contains { line in
            line.unicodeScalars.contains { $0.properties.generalCategory == .control }
        }
        let unique = terms.map { $0.trimmingCharacters(in:.whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
        lines = unique.joined(separator:"\n")
        prompt = unique.joined(separator:", ")
    }

    func audioRequest(_ data:Data, language:String) -> [String:String] {
        var request = ["op":"audio", "value":data.base64EncodedString(), "speechLang":language]
        if valid && !prompt.isEmpty { request["vocabulary"] = prompt }
        return request
    }
}
