import Foundation

public enum Lang: String, CaseIterable, Sendable {
    case ru, en

    public var other: Lang { self == .ru ? .en : .ru }
}

/// Частотный словарь + триграммная модель одного языка.
/// Данные лежат в простых текстовых файлах рядом с приложением и читаются один раз при запуске.
public final class LanguageModel {
    public let lang: Lang
    private var words: [String: Float] = [:]
    private var trigrams: [String: Double] = [:]
    private var bigrams: [String: Double] = [:]
    private var vocabulary: Double = 34

    public init(lang: Lang, words wordsText: String, trigrams trigramsText: String) {
        self.lang = lang
        var words: [String: Float] = [:]
        words.reserveCapacity(70_000)
        wordsText.enumerateLines { line, _ in
            guard let tab = line.firstIndex(of: "\t") else { return }
            let word = String(line[..<tab])
            let zipf = Float(line[line.index(after: tab)...]) ?? 0
            words[word] = zipf / 10
        }
        var tri: [String: Double] = [:]
        var bi: [String: Double] = [:]
        var vocabulary = 34.0
        trigramsText.enumerateLines { line, _ in
            guard let tab = line.firstIndex(of: "\t") else { return }
            let key = String(line[..<tab])
            let value = Double(line[line.index(after: tab)...]) ?? 0
            if key == "#V" { vocabulary = value; return }
            tri[key] = value
            bi[String(key.prefix(2)), default: 0] += value
        }
        self.words = words
        self.trigrams = tri
        self.bigrams = bi
        self.vocabulary = vocabulary
    }

    public static func load(_ lang: Lang, from directory: URL) throws -> LanguageModel {
        let w = try String(contentsOf: directory.appendingPathComponent("words_\(lang.rawValue).txt"), encoding: .utf8)
        let t = try String(contentsOf: directory.appendingPathComponent("trigrams_\(lang.rawValue).txt"), encoding: .utf8)
        return LanguageModel(lang: lang, words: w, trigrams: t)
    }

    public static func normalize(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "ё", with: "е")
    }

    public var wordCount: Int { words.count }

    /// Частотность слова по шкале Zipf (≈1…7.5) или nil, если слова нет в словаре.
    public func zipf(_ s: String) -> Float? {
        words[Self.normalize(s)]
    }

    /// Средний log2-вероятности символа по триграммам: насколько строка «похожа» на язык.
    /// У настоящих слов обычно −2…−5, у мусора вроде «ghbdtn» — ниже −6.
    public func logProb(_ s: String) -> Double {
        let n = Self.normalize(s).replacingOccurrences(of: "-", with: "")
        let chars = ["^", "^"] + n.map { String($0) } + ["$"]
        guard chars.count >= 3 else { return 0 }
        var total = 0.0
        for i in 0..<(chars.count - 2) {
            let b = chars[i] + chars[i + 1]
            let t = b + chars[i + 2]
            total += log2(((trigrams[t] ?? 0) + 1) / ((bigrams[b] ?? 0) + vocabulary))
        }
        return total / Double(chars.count - 2)
    }
}
