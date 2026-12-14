# Getext

A macOS menu-bar app that reads text from any part of your screen. Press the shortcut, drag over an area, and the text shows up ready to select and copy. Recognition runs on your Mac with Apple's Vision framework.

## Use it

- **⇧⌘2** (you can change it in Settings): drag to select an area. Press Space to pick a whole window, or Esc to cancel.
- A small card appears next to your cursor with the text. You can edit it (⌘Z undoes), select any part and press ⌘C, or use the copy button to take all of it. ⌘↩ copies everything and closes the card. Press Esc or click anywhere else to dismiss it.
- The full text is copied to the clipboard automatically. You can turn this off in Settings.
- **Shortcuts app**: the "Capture Text from Screen" action returns the recognized text, so other actions can use it.
- **URL**: `open getext://capture` starts a capture. This works from Raycast, Alfred and Stream Deck.

## First run

macOS asks for **Screen Recording** permission. Turn on Getext under System Settings › Privacy & Security › Screen & System Audio Recording, then quit and reopen it.

## Icon

`Icon/AppIcon.icon` is an Icon Composer file (Liquid Glass). Open it in Icon Composer to tweak it; Xcode also builds a fallback for older macOS from it.

## Install

```bash
./install.sh          # build Release, replace /Applications/Getext.app, relaunch
./install.sh --login  # same, and turn on "Open at login"
```

## Build (development)

```bash
xcodegen generate
xcodebuild -project Getext.xcodeproj -scheme Getext -derivedDataPath build -allowProvisioningUpdates build
open build/Build/Products/Debug/Getext.app
```

To run the tests: `xcodebuild -project Getext.xcodeproj -scheme Getext -derivedDataPath build test`

## License

MIT. See [LICENSE](LICENSE).
