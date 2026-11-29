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

    func type(_ text: String) {
        for ch in text {
            let units = Array(String(ch).utf16)
            for down in [true, false] {
                guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
                e.flags = []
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
        e.post(tap: .cghidEventTap)
    }
}
