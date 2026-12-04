import Foundation

/// Настройки хранятся только локально, в UserDefaults (~/Library/Preferences).
final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    /// Редакторы кода и терминалы по умолчанию исключены: там «слова» вроде `ls` или `ntcn` — норма.
    static let defaultExcluded: [String] = [
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "net.kovidgoyal.kitty",
        "com.mitchellh.ghostty", "io.alacritty", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92",
        "com.apple.dt.Xcode", "com.sublimetext.4", "dev.zed.Zed", "com.jetbrains.*",
        "com.apple.keychainaccess", "com.1password.1password", "com.bitwarden.desktop",
    ]

    init() {
        d.register(defaults: [
            "autoSwitch": true,
            "excludedApps": Settings.defaultExcluded,
            "exceptions": [String](),
            "doubleShift": true,
            "hideIcon": false,
            "uiLanguage": "auto",
        ])
    }

    var autoSwitch: Bool {
        get { d.bool(forKey: "autoSwitch") }
        set { d.set(newValue, forKey: "autoSwitch") }
    }

    var doubleShift: Bool {
        get { d.bool(forKey: "doubleShift") }
        set { d.set(newValue, forKey: "doubleShift") }
    }

    /// Значок в строке меню скрыт; программа при этом продолжает работать.
    var hideIcon: Bool {
        get { d.bool(forKey: "hideIcon") }
        set { d.set(newValue, forKey: "hideIcon") }
    }

    /// Язык интерфейса: "auto" (как в системе), "ru" или "en".
    var uiLanguage: String {
        get { d.string(forKey: "uiLanguage") ?? "auto" }
        set { d.set(newValue, forKey: "uiLanguage") }
    }

    var isRussianUI: Bool {
        switch uiLanguage {
        case "ru": return true
        case "en": return false
        default: return (Locale.preferredLanguages.first ?? "en").hasPrefix("ru")
        }
    }

    var excludedApps: [String] {
        get { d.stringArray(forKey: "excludedApps") ?? [] }
        set { d.set(newValue, forKey: "excludedApps") }
    }

    var exceptions: Set<String> {
        get { Set(d.stringArray(forKey: "exceptions") ?? []) }
        set { d.set(Array(newValue).sorted(), forKey: "exceptions") }
    }

    func isExcluded(_ bundleID: String?) -> Bool {
        guard let id = bundleID else { return false }
        return excludedApps.contains { pattern in
            pattern.hasSuffix("*") ? id.hasPrefix(String(pattern.dropLast())) : id == pattern
        }
    }

    func setExcluded(_ bundleID: String, _ excluded: Bool) {
        var list = excludedApps
        if excluded {
            if !list.contains(bundleID) { list.append(bundleID) }
        } else {
            list.removeAll { $0 == bundleID }
            // Если приложение попадало под шаблон (com.jetbrains.*) — снимаем и шаблон.
            list.removeAll { $0.hasSuffix("*") && bundleID.hasPrefix(String($0.dropLast())) }
        }
        excludedApps = list
    }
}

/// Текст интерфейса на выбранном языке.
func tr(_ ru: String, _ en: String) -> String {
    Settings.shared.isRussianUI ? ru : en
}
