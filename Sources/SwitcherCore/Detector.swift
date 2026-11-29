import Foundation

/// Результат: что напечатать вместо слова.
public struct Correction: Equatable, Sendable {
    /// Текст, который должен оказаться на экране вместо набранного.
    public let output: String
    /// Диапазон символов, которые считались «словом» (без висящей пунктуации).
    public let core: Range<Int>
    /// Ядро слова в исходной раскладке (для списка исключений).
    public let typedCore: String
}

/// Решает, набрано ли слово не в той раскладке.
/// Пороги подобраны на ~120 тыс. русских и английских слов (см. tools/eval.py).
public final class Detector {
    public struct Params: Sendable {
        /// Оба варианта — настоящие слова: переключаем, только если вариант в другой раскладке
        /// частотнее минимум в 10^margin раз.
        public var margin: Float = 2.5
        /// Набранного нет в словаре, вариант есть: переключаем, если он частый…
        public var frequentTarget: Float = 4.5
        /// …или набранное явно непохоже на язык…
        public var implausible: Double = -5.5
        /// …или вариант заметно правдоподобнее.
        public var plausibilityGap: Double = 1.0
        /// Ни того, ни другого нет в словаре: нужен большой разрыв правдоподобия.
        public var unknownGap: Double = 2.0
        public var unknownImplausible: Double = -5.5
        public init() {}
    }

    public let models: [Lang: LanguageModel]
    public var params = Params()
    /// Слова (в нормализованном виде), которые пользователь вернул назад — их больше не трогаем.
    public var exceptions: Set<String> = []

    public init(models: [Lang: LanguageModel]) {
        self.models = models
    }

    public convenience init(resourceDirectory: URL) throws {
        var m: [Lang: LanguageModel] = [:]
        for lang in Lang.allCases { m[lang] = try LanguageModel.load(lang, from: resourceDirectory) }
        self.init(models: m)
    }

    // MARK: - Слово целиком

    /// Нужно ли заменить `typed` (набрано в раскладке `lang`) на `converted` (те же клавиши в другой раскладке).
    public func shouldSwitch(typed: String, from lang: Lang, converted: String) -> Bool {
        guard let mL = models[lang], let mO = models[lang.other] else { return false }
        let wL = LanguageModel.normalize(typed)
        let wO = LanguageModel.normalize(converted)
        guard wL.count >= 2, wL.count == wO.count else { return false }
        if exceptions.contains(wL) { return false }

        let zL = mL.zipf(wL)
        let zO = mO.zipf(wO)
        if let zL, let zO { return zO - zL >= params.margin }
        if zL != nil { return false }

        let lL = mL.logProb(wL)
        let lO = mO.logProb(wO)
        if let zO {
            if wL.count == 2 { return zO >= 5.0 && lL < params.implausible }
            return zO >= params.frequentTarget || lL < params.implausible || lO - lL > params.plausibilityGap
        }
        if wL.count < 3 { return false }
        return lO - lL > params.unknownGap && lL < params.unknownImplausible
    }

    // MARK: - Слово с висящей пунктуацией

    /// Анализирует последовательность клавиш, отрендеренную в обеих раскладках.
    /// Умеет отрезать по краям символы, которые в одной из раскладок — пунктуация
    /// («ghbdtn,» → «привет,», «руддщб» → «hello,»).
    public func analyze(typed t: [Character], converted c: [Character], from lang: Lang) -> Correction? {
        let n = t.count
        guard n >= 2, n == c.count, let mL = models[lang] else { return nil }
        let other = lang.other

        if exceptions.contains(LanguageModel.normalize(String(t))) { return nil }
        // Набранное целиком — настоящее слово: сравниваем только слово целиком, без обрезки краёв
        // («клуб» не превратится в «rke,»).
        let fullIsWord = Self.isWord(t, lang) && mL.zipf(String(t)) != nil
        let maxLead = fullIsWord ? 0 : 1
        let maxTrail = fullIsWord ? 0 : 2

        for lead in 0...maxLead {
            if lead == 1 && !Self.strippable(t[0], c[0], lang) { break }
            var trail = 0
            while trail <= maxTrail && n - lead - trail >= 2 {
                if trail > 0 && !Self.strippable(t[n - trail], c[n - trail], lang) { break }
                let core = lead..<(n - trail)
                let ct = Array(t[core]), cc = Array(c[core])
                if Self.isWord(ct, lang), Self.isWord(cc, other),
                   shouldSwitch(typed: String(ct), from: lang, converted: String(cc)) {
                    var out = ""
                    for i in 0..<n {
                        if core.contains(i) {
                            out.append(c[i])
                        } else {
                            // Висящий символ показываем в той раскладке, где он пунктуация.
                            out.append(Self.isLetter(t[i], lang) ? c[i] : t[i])
                        }
                    }
                    return Correction(output: out, core: core, typedCore: String(ct))
                }
                trail += 1
            }
        }
        return nil
    }

    // MARK: - Символы

    public static func isLetter(_ ch: Character, _ lang: Lang) -> Bool {
        guard let s = ch.unicodeScalars.first, ch.unicodeScalars.count == 1 else { return false }
        switch lang {
        case .ru: return (0x0410...0x044F).contains(s.value) || s.value == 0x0401 || s.value == 0x0451
        case .en: return ("a"..."z").contains(s) || ("A"..."Z").contains(s)
        }
    }

    /// Символ может быть частью слова хотя бы в одном языке (буква или апостроф).
    public static func isWordChar(_ ch: Character) -> Bool {
        isLetter(ch, .ru) || isLetter(ch, .en) || ch == "'"
    }

    static func isWord(_ chars: [Character], _ lang: Lang) -> Bool {
        guard !chars.isEmpty else { return false }
        for (i, ch) in chars.enumerated() {
            if isLetter(ch, lang) { continue }
            if lang == .en, ch == "'", i > 0, i < chars.count - 1 { continue }
            return false
        }
        return true
    }

    static func strippable(_ typed: Character, _ converted: Character, _ lang: Lang) -> Bool {
        !isLetter(typed, lang) || !isLetter(converted, lang.other)
    }
}
