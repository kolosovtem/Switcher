#!/bin/bash
# Установка / обновление Switcher RU/EN одной командой:
#   curl -fsSL https://raw.githubusercontent.com/kolosovtem/Switcher/main/install.sh | bash
# Скрипт скачивает последний релиз с GitHub, сверяет SHA-256, ставит в /Applications и запускает.
set -euo pipefail

REPO="kolosovtem/Switcher"
BASE="https://github.com/$REPO/releases/latest/download"
APP="/Applications/Switcher.app"
BUNDLE_ID="com.kolosovtem.switcher"

if [[ "$(uname)" != "Darwin" ]]; then echo "Switcher работает только на macOS."; exit 1; fi
major="$(sw_vers -productVersion | cut -d. -f1)"
if (( major < 13 )); then echo "Нужна macOS 13 Ventura или новее."; exit 1; fi

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

echo "→ Скачиваю последнюю версию Switcher…"
curl -fsSL "$BASE/Switcher.zip" -o "$TMP/Switcher.zip"
curl -fsSL "$BASE/SHA256SUMS.txt" -o "$TMP/SHA256SUMS.txt"

echo "→ Проверяю контрольную сумму…"
expected="$(awk '$2=="Switcher.zip"{print $1}' "$TMP/SHA256SUMS.txt")"
actual="$(shasum -a 256 "$TMP/Switcher.zip" | awk '{print $1}')"
if [[ -z "$expected" || "$expected" != "$actual" ]]; then
  echo "✗ Контрольная сумма не совпала — установка отменена."; exit 1
fi

SUDO=""
[[ -w /Applications ]] || SUDO="sudo"

UPDATE=0
if [[ -d "$APP" ]]; then
  UPDATE=1
  echo "→ Закрываю старую версию…"
  osascript -e 'quit app "Switcher"' >/dev/null 2>&1 || true
  pkill -x Switcher >/dev/null 2>&1 || true
  sleep 1
  $SUDO rm -rf "$APP"
fi

echo "→ Устанавливаю в /Applications…"
$SUDO ditto -x -k "$TMP/Switcher.zip" /Applications
$SUDO xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

if (( UPDATE )); then
  # У новой версии другая подпись — старое разрешение больше не действует, сбрасываем его.
  tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
fi

echo "→ Запускаю…"
open "$APP"

cat <<'MSG'

✓ Switcher установлен.

Осталось одно: разрешите доступ к клавиатуре —
  Системные настройки → Конфиденциальность и безопасность → Универсальный доступ → включите Switcher.

Двойной ⇧ Shift — перевернуть последнее слово.  Поддержка: https://t.me/dobroeagency
MSG
