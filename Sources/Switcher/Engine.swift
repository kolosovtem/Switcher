import AppKit
import SwitcherCore

/// Сердце программы: следит за нажатиями, собирает текущее слово и исправляет раскладку.
/// Ничего не сохраняет и никуда не отправляет — буфер живёт только до конца слова.
final class Engine {
    struct Key { let code: UInt16; let shift: Bool; let caps: Bool }

    /// Последнее завершённое слово — его можно перевернуть двойным Shift.
    struct Committed {
        var keys: [Key]
        var displayed: String
        var alternate: String
        var lang: Lang          // язык того, что сейчас на экране
        var trailing: String    // что напечатано после слова (пробел, запятая…)
        var trailingKeys: [Key] = []
        var autoCorrected: Bool
        var typedCore: String?  // исходное ядро слова — станет исключением, если исправление откатили
    }

    private let detector: Detector
    private let sources: InputSources
    private let typist = Typist()
    private let settings = Settings.shared

    private var buffer: [Key] = []
    private var bufferSourceID: String?
    private var bufferManual = false  // слово уже перевёрнуто вручную — не исправлять
    private var before: Character?    // символ перед словом (для URL, e-mail, путей)
    private var last: Committed?

    private var shiftClean = false
    private var lastShiftTap: TimeInterval = 0

    var frontmostBundleID: String?
    var onLayoutChange: (() -> Void)?

    init(detector: Detector, sources: InputSources) {
        self.detector = detector
        self.sources = sources
        detector.exceptions = settings.exceptions
    }

    func reset() {
        buffer = []
        bufferSourceID = nil
        bufferManual = false
        before = nil
        last = nil
    }

    private var active: Bool { !settings.isExcluded(frontmostBundleID) }

    // MARK: - События

    /// Возвращает true, если исходное событие нужно «съесть».
    func handleKeyDown(_ event: CGEvent) -> Bool {
        shiftClean = false
        lastShiftTap = 0
        let code = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let flags = event.flags

        if flags.contains(.maskCommand) || flags.contains(.maskControl) || flags.contains(.maskAlternate) {
            reset(); return false
        }
        switch code {
        case 51: // Backspace
            if !buffer.isEmpty {
                buffer.removeLast()
            } else if var c = last, !c.trailing.isEmpty {
                c.trailing.removeLast()
                if !c.trailingKeys.isEmpty { c.trailingKeys.removeLast() }
                if c.trailing.isEmpty { last = nil; restoreBuffer(from: c) } else { last = c }
            } else {
                last = nil
            }
            return false
        case 53, 115, 116, 117, 119, 121, 123, 124, 125, 126: // Esc, Home, PgUp, Del, End, PgDn, стрелки
            reset(); return false
        default: break
        }

        sources.refreshCurrent()
        guard let src = sources.current, let other = sources.preferred[src.lang.other] else {
            reset(); return false
        }
        let key = Key(code: code, shift: flags.contains(.maskShift), caps: flags.contains(.maskAlphaShift))
        let isSpaceLike = code == 49 || code == 36 || code == 48 || code == 76 // пробел, Return, Tab, Enter
        let cL = src.table.char(code, shift: key.shift, caps: key.caps)
        let cO = other.table.char(code, shift: key.shift, caps: key.caps)

        if !isSpaceLike {
            guard let cL, let cO else { reset(); return false }
            if Detector.isWordChar(cL) || Detector.isWordChar(cO) {
                if bufferSourceID != src.id { buffer = []; bufferSourceID = src.id }
                if buffer.isEmpty { last = nil; bufferManual = false }
                buffer.append(key)
                if buffer.count > 40 { buffer.removeAll(); before = cL }
                return false
            }
        }

        // Граница слова.
        let boundary: Character = cL ?? " "
        defer { before = (code == 36 || code == 76) ? nil : boundary }

        if !buffer.isEmpty {
            let keys = buffer
            let manual = bufferManual
            buffer = []
            bufferManual = false
            if settings.autoSwitch, !manual, active, allowedAfter(before), keys.count >= 2,
               let typed = render(keys, src.table), let conv = render(keys, other.table),
               let fix = detector.analyze(typed: typed, converted: conv, from: src.lang) {
                typist.backspace(keys.count)
                sources.select(other.lang)
                typist.type(fix.output, keys: strokes(keys))
                onLayoutChange?()
                typist.repost(event)
                let trailing = (code == 49) ? " " : ""
                last = code == 49 ? Committed(keys: keys, displayed: fix.output, alternate: String(typed),
                                              lang: other.lang, trailing: trailing, trailingKeys: code == 49 ? [key] : [],
                                              autoCorrected: true, typedCore: fix.typedCore) : nil
                return true
            }
            if code == 49, let typed = render(keys, src.table), let conv = render(keys, other.table) {
                last = Committed(keys: keys, displayed: String(typed), alternate: String(conv), lang: src.lang,
                                 trailing: " ", trailingKeys: [key], autoCorrected: false, typedCore: nil)
            } else {
                last = nil
            }
            return false
        }

        // Пустой буфер: просто пробел/знак после слова.
        if var c = last, !isSpaceLike || code == 49, c.trailing.count < 3, let ch = cL {
            c.trailing.append(ch); c.trailingKeys.append(key); last = c
        } else {
            last = nil
        }
        return false
    }

    func handleFlagsChanged(_ event: CGEvent) {
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags
        guard code == 56 || code == 60 else { // не Shift
            shiftClean = false; lastShiftTap = 0
            return
        }
        let others: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate]
        if flags.contains(.maskShift) {
            shiftClean = flags.intersection(others).isEmpty
        } else if shiftClean {
            shiftClean = false
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastShiftTap < 0.4 {
                lastShiftTap = 0
                if settings.doubleShift, active { toggle() }
            } else {
                lastShiftTap = now
            }
        }
    }

    func handleMouseDown() { reset() }

    // MARK: - Ручное исправление (двойной Shift)

    func toggle() {
        sources.refreshCurrent()
        if !buffer.isEmpty, let src = sources.current, let other = sources.preferred[src.lang.other],
           let conv = render(buffer, other.table) {
            typist.backspace(buffer.count)
            sources.select(other.lang)
            typist.type(String(conv), keys: strokes(buffer))
            bufferSourceID = other.id
            bufferManual = true
            onLayoutChange?()
            return
        }
        guard var c = last else { NSSound.beep(); return }
        typist.backspace(c.displayed.count + c.trailing.count)
        sources.select(c.lang.other)
        typist.type(c.alternate + c.trailing, keys: strokes(c.keys + c.trailingKeys))
        if c.autoCorrected, let core = c.typedCore {
            // Пользователь откатил наше исправление — запоминаем слово и больше его не трогаем.
            let n = LanguageModel.normalize(core)
            detector.exceptions.insert(n)
            settings.exceptions = detector.exceptions
            c.typedCore = nil
        }
        swap(&c.displayed, &c.alternate)
        c.lang = c.lang.other
        sources.select(c.lang)
        onLayoutChange?()
        last = c
    }

    // MARK: - Вспомогательное

    private func restoreBuffer(from c: Committed) {
        // Стёрли пробел после слова — снова считаем слово «текущим».
        // Автоисправленное слово на экране уже не совпадает с клавишами — его не восстанавливаем.
        guard !c.autoCorrected, c.displayed.count == c.keys.count else { return }
        buffer = c.keys
        bufferSourceID = sources.preferred[c.lang]?.id
    }

    private func strokes(_ keys: [Key]) -> [(code: UInt16, shift: Bool)] {
        keys.map { ($0.code, $0.shift) }
    }

    private func render(_ keys: [Key], _ table: KeyTable) -> [Character]? {
        var out: [Character] = []
        out.reserveCapacity(keys.count)
        for k in keys {
            guard let ch = table.char(k.code, shift: k.shift, caps: k.caps) else { return nil }
            out.append(ch)
        }
        return out
    }

    /// Не трогаем слова, приклеенные к адресам, почте, путям и числам.
    private func allowedAfter(_ ch: Character?) -> Bool {
        guard let ch else { return true }
        if ch.isNumber { return false }
        return !"@/\\:_#=.~$%&".contains(ch)
    }

    var exceptionsCount: Int { detector.exceptions.count }

    func clearExceptions() {
        detector.exceptions = []
        settings.exceptions = []
    }
}
