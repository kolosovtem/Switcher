import CoreGraphics

/// Печатает текст и стирает символы, помечая свои события, чтобы перехватчик их не обрабатывал.
final class Typist {
    static let marker: Int64 = 0x5357_4954 // "SWIT"
    private let source = CGEventSource(stateID: .privateState)

    init() { source?.userData = Typist.marker }

    static func isOwn(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == marker
    }

    func backspace(_ count: Int) {
        for _ in 0..<max(0, count) { press(51) }
    }

    func press(_ code: CGKeyCode) {
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { continue }
            e.flags = []
            post(e)
        }
    }

    /// Печатает текст. Для каждого символа передаём и сам символ, и настоящую клавишу с Shift:
    /// часть приложений берёт символ, часть пересчитывает его из клавиши по текущей раскладке,
    /// поэтому раскладку нужно переключить ДО вызова type.
    func type(_ text: String, keys: [(code: UInt16, shift: Bool)]) {
        let chars = Array(text)
        for (i, ch) in chars.enumerated() {
            let key: (code: UInt16, shift: Bool) = i < keys.count ? keys[i] : (ch == " " ? 49 : 0, false)
            let units = Array(String(ch).utf16)
            for down in [true, false] {
                guard let e = CGEvent(keyboardEventSource: source, virtualKey: key.code, keyDown: down) else { continue }
                e.flags = key.shift ? .maskShift : []
                units.withUnsafeBufferPointer { e.keyboardSetUnicodeString(stringLength: units.count, unicodeString: $0.baseAddress) }
                post(e)
            }
        }
    }

    /// Повторяет исходное нажатие (пробел, Enter и т. п.) уже после смены раскладки.
    func repost(_ event: CGEvent) {
        guard let copy = event.copy() else { return }
        post(copy)
    }

    private func post(_ e: CGEvent) {
        e.setIntegerValueField(.eventSourceUserData, value: Typist.marker)
        // Уровень сессии, а не HID: на уровне HID macOS заново переводит клавишу в символ
        // и затирает переданный текст (так получалось «aaaaaa» вместо «привет»).
        e.post(tap: .cgSessionEventTap)
    }
}
