import Carbon
import SwitcherCore

/// Что печатает каждая клавиша в конкретной раскладке (берётся из самой раскладки macOS,
/// поэтому работают и «Русская», и «Русская — ПК», и «ABC», и «U.S.»).
struct KeyTable {
    private var normal: [UInt16: Character] = [:]
    private var shifted: [UInt16: Character] = [:]

    init?(source: TISInputSource) {
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue()
        guard let bytes = CFDataGetBytePtr(data) else { return nil }
        let layout = UnsafeRawPointer(bytes).assumingMemoryBound(to: UCKeyboardLayout.self)
        let kbType = UInt32(LMGetKbdType())
        let shiftState = UInt32((shiftKey >> 8) & 0xFF)
        let options = OptionBits(1 << kUCKeyTranslateNoDeadKeysBit)

        for code in UInt16(0)..<UInt16(128) {
            for (mod, isShift) in [(UInt32(0), false), (shiftState, true)] {
                var dead: UInt32 = 0
                var length = 0
                var buffer = [UniChar](repeating: 0, count: 4)
                let status = UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), mod, kbType,
                                            options, &dead, buffer.count, &length, &buffer)
                guard status == noErr, length == 1 else { continue }
                let s = String(utf16CodeUnits: buffer, count: length)
                guard let ch = s.first, let scalar = ch.unicodeScalars.first,
                      scalar.value >= 0x20, scalar.value != 0x7F else { continue }
                if isShift { shifted[code] = ch } else { normal[code] = ch }
            }
        }
        if normal.isEmpty { return nil }
    }

    func char(_ code: UInt16, shift: Bool, caps: Bool) -> Character? {
        guard let base = shift ? (shifted[code] ?? normal[code]) : normal[code] else { return nil }
        if caps, base.isLetter { return Character(String(base).uppercased()) }
        return base
    }
}

/// Список включённых раскладок пользователя и переключение между ними.
final class InputSources {
    struct Source {
        let ref: TISInputSource
        let id: String
        let lang: Lang
        let table: KeyTable
    }

    private(set) var byID: [String: Source] = [:]
    private(set) var preferred: [Lang: Source] = [:]
    private(set) var currentID: String?

    init() { reload() }

    func reload() {
        byID = [:]
        preferred = [:]
        let filter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: true,
        ] as CFDictionary
        guard let unmanaged = TISCreateInputSourceList(filter, false) else { return }
        let list = unmanaged.takeRetainedValue()
        for i in 0..<CFArrayGetCount(list) {
            let src = unsafeBitCast(CFArrayGetValueAtIndex(list, i), to: TISInputSource.self)
            guard let type: String = property(src, kTISPropertyInputSourceType),
                  type == (kTISTypeKeyboardLayout as String),
                  let id: String = property(src, kTISPropertyInputSourceID),
                  let langs: [String] = property(src, kTISPropertyInputSourceLanguages),
                  let first = langs.first else { continue }
            let lang: Lang
            if first.hasPrefix("ru") { lang = .ru } else if first.hasPrefix("en") { lang = .en } else { continue }
            guard let table = KeyTable(source: src) else { continue }
            let source = Source(ref: src, id: id, lang: lang, table: table)
            byID[id] = source
            if preferred[lang] == nil { preferred[lang] = source }
        }
        refreshCurrent()
    }

    func refreshCurrent() {
        guard let cur = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { currentID = nil; return }
        currentID = property(cur, kTISPropertyInputSourceID)
        // Если текущая раскладка RU/EN — её и считаем «предпочтительной» для своего языка.
        if let id = currentID, let s = byID[id] { preferred[s.lang] = s }
    }

    var current: Source? { currentID.flatMap { byID[$0] } }

    var isReady: Bool { preferred[.ru] != nil && preferred[.en] != nil }

    func select(_ lang: Lang) {
        guard let s = preferred[lang] else { return }
        TISSelectInputSource(s.ref)
        currentID = s.id
    }
}

private func property<T>(_ src: TISInputSource, _ key: CFString) -> T? {
    guard let p = TISGetInputSourceProperty(src, key) else { return nil }
    return Unmanaged<AnyObject>.fromOpaque(p).takeUnretainedValue() as? T
}
