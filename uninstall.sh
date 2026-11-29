#!/bin/bash
# Полное удаление Switcher RU/EN:
#   curl -fsSL https://raw.githubusercontent.com/kolosovtem/Switcher/main/uninstall.sh | bash
set -euo pipefail
osascript -e 'quit app "Switcher"' >/dev/null 2>&1 || true
pkill -x Switcher >/dev/null 2>&1 || true
SUDO=""; [[ -w /Applications ]] || SUDO="sudo"
$SUDO rm -rf /Applications/Switcher.app
defaults delete com.kolosovtem.switcher >/dev/null 2>&1 || true
tccutil reset Accessibility com.kolosovtem.switcher >/dev/null 2>&1 || true
echo "✓ Switcher удалён вместе с настройками."
