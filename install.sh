#!/bin/zsh
# Builds Getext (Release) and installs it to /Applications, replacing the running copy.
# Usage: ./install.sh [--login]   (--login also turns on "Open at login")
set -euo pipefail

cd "${0:A:h}"
APP_NAME=Getext
DEST="/Applications/$APP_NAME.app"
BUILT="build/Build/Products/Release/$APP_NAME.app"

if command -v xcodegen >/dev/null; then
  xcodegen generate --quiet
fi

echo "Building $APP_NAME (Release)…"
xcodebuild -project "$APP_NAME.xcodeproj" -scheme "$APP_NAME" -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath build -allowProvisioningUpdates -quiet build

if pgrep -x "$APP_NAME" >/dev/null; then
  echo "Quitting the running copy…"
  osascript -e "quit app \"$APP_NAME\"" 2>/dev/null || pkill -x "$APP_NAME" || true
  for _ in {1..20}; do pgrep -x "$APP_NAME" >/dev/null || break; sleep 0.25; done
  pkill -x "$APP_NAME" 2>/dev/null || true
fi

echo "Installing to $DEST…"
rm -rf "$DEST"
ditto "$BUILT" "$DEST"
codesign --verify --deep --strict "$DEST"

if [[ "${1:-}" == "--login" ]]; then
  open -a "$DEST" --args --enable-login-item
else
  open "$DEST"
fi
echo "Done. $APP_NAME is running from $DEST."
