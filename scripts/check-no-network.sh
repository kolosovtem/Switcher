#!/bin/bash
# Проверка приватности: в коде приложения не должно быть сетевых API.
# Единственное, что разрешено, — открыть ссылку в браузере по клику пользователя (NSWorkspace.open).
set -euo pipefail
cd "$(dirname "$0")/.."
PATTERN='URLSession|NSURLConnection|NWConnection|NWPathMonitor|import Network|CFSocket|CFStream|socket\(|getaddrinfo|WKWebView|import WebKit|Data\(contentsOf: *URL\(string|String\(contentsOf: *URL\(string|NSPasteboard'
if grep -rnE "$PATTERN" Sources/; then
  echo "❌ Найдены сетевые API или доступ к буферу обмена — это запрещено политикой проекта."
  exit 1
fi
echo "✅ Сетевых API в исходниках нет."
