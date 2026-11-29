import AppKit
import Carbon
import ServiceManagement
import SwitcherCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var sources: InputSources!
    private var engine: Engine!
    private var monitor: KeyboardMonitor!
    private var permissionTimer: Timer?
    private let settings = Settings.shared

    static let repoURL = URL(string: "https://github.com/kolosovtem/Switcher")!
    static let agencyURL = URL(string: "https://dobroe.agency/")!
    static let supportURL = URL(string: "https://t.me/dobroeagency")!
    static let developerURL = URL(string: "https://produmano.kg")!

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)

        let detector: Detector
        do {
            detector = try Detector(resourceDirectory: Self.resourceDirectory())
        } catch {
            fatalAlert("Не удалось загрузить словари: \(error.localizedDescription)")
            return
        }
        sources = InputSources()
        engine = Engine(detector: detector, sources: sources)
        engine.frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        engine.onLayoutChange = { [weak self] in self?.updateTitle() }
        monitor = KeyboardMonitor(engine: engine)

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        statusItem.isVisible = !settings.hideIcon

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            self?.engine.frontmostBundleID = app?.bundleIdentifier
            self?.engine.reset()
        }
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
                        object: nil, queue: .main) { [weak self] _ in
            self?.sources.refreshCurrent(); self?.updateTitle()
        }
        dnc.addObserver(forName: NSNotification.Name(kTISNotifyEnabledKeyboardInputSourcesChanged as String),
                        object: nil, queue: .main) { [weak self] _ in
            self?.sources.reload(); self?.updateTitle()
        }

        if !UserDefaults.standard.bool(forKey: "welcomeShown") {
            UserDefaults.standard.set(true, forKey: "welcomeShown")
            showHelp()
        }
        startMonitoring()
        updateTitle()
    }

    /// Повторный запуск уже работающего Switcher (Finder, Spotlight, Launchpad) возвращает значок.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if settings.hideIcon || !statusItem.isVisible {
            settings.hideIcon = false
            statusItem.isVisible = true
            updateTitle()
        }
        return false
    }

    /// Словари ищем в Contents/Resources внутри .app, а при запуске из исходников — рядом с кодом.
    static func resourceDirectory() -> URL {
        if let res = Bundle.main.resourceURL,
           FileManager.default.fileExists(atPath: res.appendingPathComponent("words_ru.txt").path) {
            return res
        }
        return URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("SwitcherCore/Resources")
    }

    private func startMonitoring() {
        if KeyboardMonitor.hasAccessibility, monitor.start() {
            permissionTimer?.invalidate(); permissionTimer = nil
            updateTitle()
            return
        }
        KeyboardMonitor.requestAccessibility()
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            guard let self else { return }
            if KeyboardMonitor.hasAccessibility, self.monitor.start() {
                self.permissionTimer?.invalidate(); self.permissionTimer = nil
                self.updateTitle()
            }
        }
    }

    private func updateTitle() {
        guard let button = statusItem.button else { return }
        let lang = sources.current?.lang.rawValue.uppercased() ?? "··"
        if !monitor.isRunning {
            button.title = "⚠︎ " + lang
            button.toolTip = "Switcher: нужен доступ «Универсальный доступ»"
        } else {
            button.title = lang
            button.toolTip = settings.autoSwitch ? "Switcher: автопереключение включено" : "Switcher: автопереключение выключено"
        }
        button.alphaValue = settings.autoSwitch ? 1.0 : 0.5
    }

    // MARK: - Меню

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let front = NSWorkspace.shared.frontmostApplication
        let frontID = front?.bundleIdentifier

        if !monitor.isRunning {
            let warn = item("⚠︎ Выдать доступ к клавиатуре…", #selector(openAccessibility))
            menu.addItem(warn)
            menu.addItem(.separator())
        }

        let auto = item("Автопереключение раскладки", #selector(toggleAuto))
        auto.state = settings.autoSwitch ? .on : .off
        menu.addItem(auto)

        let dbl = item("Исправлять слово двойным ⇧ Shift", #selector(toggleDoubleShift))
        dbl.state = settings.doubleShift ? .on : .off
        menu.addItem(dbl)

        if let frontID, frontID != Bundle.main.bundleIdentifier {
            let name = front?.localizedName ?? frontID
            let ex = item("Не работать в «\(name)»", #selector(toggleExcluded(_:)))
            ex.representedObject = frontID
            ex.state = settings.isExcluded(frontID) ? .on : .off
            menu.addItem(ex)
        }

        menu.addItem(.separator())
        let count = engine.exceptionsCount
        let exc = item(count == 0 ? "Слова-исключения: нет" : "Сбросить слова-исключения (\(count))",
                       count == 0 ? nil : #selector(clearExceptions))
        menu.addItem(exc)

        menu.addItem(item("Скрыть значок из строки меню…", #selector(hideIcon)))

        let login = item("Запускать при входе в систему", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        let info = NSMenuItem(title: "Работает локально, без интернета", action: nil, keyEquivalent: "")
        info.isEnabled = false
        menu.addItem(info)
        menu.addItem(item("Как пользоваться…", #selector(showHelp)))
        menu.addItem(item("О программе", #selector(showAbout)))
        menu.addItem(item("Исходный код на GitHub", #selector(openRepo)))
        menu.addItem(.separator())
        menu.addItem(item("💬 Поддержка или «спасибо» — Telegram", #selector(openSupport)))
        menu.addItem(item("Реклама: Dobroe.agency — маркетинг под ключ", #selector(openAgency)))
        menu.addItem(item("Разработано produmano.kg", #selector(openDeveloper)))
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Выйти", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    private func item(_ title: String, _ action: Selector?) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        return i
    }

    @objc private func toggleAuto() {
        settings.autoSwitch.toggle(); engine.reset(); updateTitle()
    }

    @objc private func toggleDoubleShift() { settings.doubleShift.toggle() }

    @objc private func toggleExcluded(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        settings.setExcluded(id, !settings.isExcluded(id))
        engine.reset()
    }

    @objc private func clearExceptions() { engine.clearExceptions() }

    @objc private func hideIcon() {
        let a = NSAlert()
        a.messageText = "Скрыть значок Switcher?"
        a.informativeText = """
        Switcher продолжит работать в фоне — автоисправление и двойной ⇧ Shift останутся.

        Чтобы вернуть значок, просто откройте Switcher ещё раз: через Spotlight (⌘ Пробел → «Switcher») или из папки «Программы».
        """
        a.addButton(withTitle: "Скрыть")
        a.addButton(withTitle: "Отмена")
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return }
        settings.hideIcon = true
        statusItem.isVisible = false
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let a = NSAlert()
            a.messageText = "Не получилось изменить автозапуск"
            a.informativeText = "Перенесите Switcher в папку «Программы» и попробуйте снова.\n\n\(error.localizedDescription)"
            NSApp.activate(ignoringOtherApps: true)
            a.runModal()
        }
    }

    @objc private func openAccessibility() {
        KeyboardMonitor.requestAccessibility()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        startMonitoring()
    }

    @objc private func openRepo() { NSWorkspace.shared.open(Self.repoURL) }
    @objc private func openSupport() { NSWorkspace.shared.open(Self.supportURL) }
    @objc private func openAgency() { NSWorkspace.shared.open(Self.agencyURL) }
    @objc private func openDeveloper() { NSWorkspace.shared.open(Self.developerURL) }

    @objc private func showHelp() {
        let a = NSAlert()
        a.messageText = "Как пользоваться Switcher"
        a.informativeText = """
        1. Разрешите доступ: Системные настройки → Конфиденциальность и безопасность → Универсальный доступ → включите Switcher. Без этого macOS не показывает программе нажатия.

        2. Печатайте как обычно. Если слово набрано не в той раскладке («ghbdtn»), после пробела оно исправится («привет»), и раскладка переключится сама.

        3. Двойной ⇧ Shift — перевернуть последнее слово вручную. Если так откатить автоисправление, слово запомнится и больше не будет исправляться.

        4. Значок в строке меню показывает раскладку: RU или EN. Через него можно выключить автопереключение, отключить программу в отдельном приложении, включить автозапуск или скрыть сам значок (вернуть — открыть Switcher ещё раз).

        Терминалы, редакторы кода и менеджеры паролей исключены по умолчанию. В полях паролей macOS сама закрывает доступ к клавиатуре.

        Вопросы и «спасибо» — в Telegram: t.me/dobroeagency
        """
        a.addButton(withTitle: "Понятно")
        a.addButton(withTitle: "Открыть настройки доступа")
        a.addButton(withTitle: "Telegram")
        NSApp.activate(ignoringOtherApps: true)
        switch a.runModal() {
        case .alertSecondButtonReturn: openAccessibility()
        case .alertThirdButtonReturn: openSupport()
        default: break
        }
    }

    @objc private func showAbout() {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let a = NSAlert()
        a.messageText = "Switcher RU/EN \(version)"
        a.informativeText = """
        Автоматически исправляет текст, набранный не в той раскладке: «ghbdtn» → «привет», «руддщ» → «hello».

        • Двойное нажатие ⇧ Shift — перевернуть последнее слово вручную (и запомнить его как исключение, если исправление было автоматическим).
        • Всё работает на вашем Mac: нет сети, аналитики и логов нажатий. Код открыт.

        Поддержка или «спасибо»: t.me/dobroeagency
        Реклама: маркетинговое агентство Dobroe.agency — dobroe.agency
        Разработано produmano.kg
        """
        a.addButton(withTitle: "OK")
        a.addButton(withTitle: "Telegram")
        a.addButton(withTitle: "Dobroe.agency")
        a.addButton(withTitle: "GitHub")
        NSApp.activate(ignoringOtherApps: true)
        switch a.runModal() {
        case .alertSecondButtonReturn: openSupport()
        case .alertThirdButtonReturn: openAgency()
        case NSApplication.ModalResponse(rawValue: NSApplication.ModalResponse.alertThirdButtonReturn.rawValue + 1): openRepo()
        default: break
        }
    }

    private func fatalAlert(_ text: String) {
        let a = NSAlert()
        a.messageText = "Switcher"
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
        NSApp.terminate(nil)
    }
}
