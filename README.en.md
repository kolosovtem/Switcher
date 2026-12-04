<p align="center"><img src="Resources/AppIcon-1024.png" width="128" alt="Switcher"></p>

<h1 align="center">Switcher RU/EN</h1>

<p align="center"><a href="README.md">Русский</a> · <b>English</b></p>

<p align="center"><b>A free, open-source and fully offline alternative to Punto Switcher for macOS.</b><br>
Typed “ghbdtn” - got “привет”. No internet, no analytics, open code.</p>

<p align="center">
  <a href="https://github.com/kolosovtem/Switcher/releases/latest"><b>⬇︎ Download the latest version</b></a> ·
  <a href="#install-from-terminal">Install from Terminal</a> ·
  <a href="https://t.me/dobroeagency">💬 Support</a> ·
  <a href="https://boosty.to/gambody">❤️ Support the author</a>
</p>

---

## Why

If you write in Russian and English, you know the pain: you type a whole word before noticing the layout was wrong. Yandex stopped developing Punto Switcher for Mac in 2017, and the alternatives are paid or closed. Such an app sees **everything** you type, so it is fair to ask where that data goes.

Switcher answers with code:

- **Zero network.** There is not a single network call in the app. Every build checks this automatically ([`scripts/check-no-network.sh`](scripts/check-no-network.sh)) and fails if `URLSession`, sockets, WebKit or clipboard access ever appear.
- **Nothing is recorded.** The app only remembers the current word (until the space) and the last word, so you can flip it. No keystroke logs.
- **Never sees passwords.** In password fields macOS itself disables keyboard monitoring (Secure Input).
- **Open code and builds.** Releases are built by GitHub Actions straight from this repository.

## Features

| | |
|---|---|
| **Auto-correction** | “ghbdtn” → “привет”, “руддщ” → “hello”, “ghbdtn,” → “привет,”. The layout switches by itself. |
| **Double ⇧ Shift** | Flip the last (or current) word manually. |
| **Self-learning** | Undo an auto-correction with double Shift and the word becomes an exception. |
| **Per-app exceptions** | Terminals, code editors and password managers are excluded by default; any app can be disabled from the menu. |
| **Smart boundaries** | Leaves URLs, e-mails, file paths and words after digits alone. |
| **Any RU/EN layouts** | “Russian”, “Russian - PC”, “ABC”, “U.S.”: characters come from the macOS layout itself. |
| **Interface language** | Русский or English: menu → “Язык / Language”. Follows the system by default. |
| **Hidden mode** | Hide the menu bar icon; Switcher keeps working in the background. |
| **Launch at login** | One click in the menu. |

## Install from Terminal

Open **Terminal** (⌘ Space → “Terminal”) and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/kolosovtem/Switcher/main/install.sh | bash
```

The script downloads the latest release, verifies its SHA-256 checksum, installs Switcher into Applications, removes the macOS quarantine flag and launches the app. The same command **updates** Switcher.

Uninstall completely (app, settings and permission):

```bash
curl -fsSL https://raw.githubusercontent.com/kolosovtem/Switcher/main/uninstall.sh | bash
```

## Manual install

1. Download `Switcher-x.y.z.zip` from [Releases](https://github.com/kolosovtem/Switcher/releases/latest), unzip it and move **Switcher.app** to **Applications**.
2. The app is ad-hoc signed, so on first launch: **macOS 13-14:** right-click → **Open** → **Open**. **macOS 15+:** launch it, close the warning, then **System Settings → Privacy & Security → Open Anyway**.
3. Allow **Accessibility**: **System Settings → Privacy & Security → Accessibility →** turn on **Switcher**. Without it macOS does not let the app see key presses.
4. Make sure Russian and English layouts are enabled in **System Settings → Keyboard → Input Sources**.

Requirements: macOS 13 Ventura or later, Apple Silicon or Intel.

## How to use

- **Just type.** Type “ghbdtn”, press space, get “привет”, and the layout switches to Russian.
- **Double ⇧ Shift** flips the last word manually (“ns” ↔ “ты”).
- **Wrong fix?** Press double Shift right after it: the word comes back and becomes an exception.
- **Menu bar** (`RU` / `EN`): auto-switch on/off, disable in the current app, reset exceptions, language, launch at login, hide icon, help.

### FAQ

- **Does not work in Terminal / VS Code.** Excluded by default. Uncheck “Disable in …” in the menu.
- **Stopped working after an update.** Each version has a new ad-hoc signature: remove Switcher from Accessibility (the “−” button) and add it again.
- **Hid the icon and can't get it back.** Open Switcher again via Spotlight or Applications.

## How it detects the wrong layout

Frequency dictionaries (~58k Russian and ~59k English words) plus trigram language models. For each word Switcher compares “as typed” with “same keys in the other layout”, and only fixes it when the typed text is not a real word and the alternative is clearly more likely. Thresholds were tuned on ~120k word forms ([`tools/eval.py`](tools/eval.py)): false positives on common words are about 0.01-0.04%.

## Build from source

```bash
git clone https://github.com/kolosovtem/Switcher.git
cd Switcher
swift test
bash scripts/package.sh 1.0.0   # → dist/Switcher.app and zip
```

## Support

Questions, ideas, bugs: Telegram **[t.me/dobroeagency](https://t.me/dobroeagency)** or [Issues](https://github.com/kolosovtem/Switcher/issues).

### ❤️ Want to support the author or say thanks?

**[boosty.to/gambody](https://boosty.to/gambody)**

## License

Code: MIT. Dictionaries are derived from [wordfreq](https://github.com/rspeer/wordfreq) (Robyn Speer), CC BY-SA 4.0.

Punto Switcher is a trademark of Yandex LLC. Switcher is not affiliated with Yandex.

---

<p align="center">
  <a href="https://dobroe.agency/"><b>Dobroe.agency</b></a> - marketing agency: websites, SEO, ads, SMM (ad)<br>
  💬 Support: <a href="https://t.me/dobroeagency">t.me/dobroeagency</a><br>
  ❤️ Support the author: <a href="https://boosty.to/gambody">boosty.to/gambody</a><br>
  Developed by <a href="https://produmano.kg">produmano.kg</a>
</p>
