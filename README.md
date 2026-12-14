<p align="center">
  <img src="docs/icon.png" width="128" alt="Getext icon">
</p>

<h1 align="center">Getext</h1>

<p align="center">Grab the text from anything on your screen. Press a shortcut, drag over an area, and the text appears next to your cursor, ready to edit and copy. Recognition runs entirely on your Mac.</p>

<p align="center">
  <a href="https://github.com/oeduardobrandao/getext/releases/latest"><img src="https://img.shields.io/github/v/release/oeduardobrandao/getext?label=download&color=5b4cf0" alt="Latest release"></a>
</p>

<p align="center">
  <img src="docs/screenshot.png" width="820" alt="Getext reading a slide from a paused video: the selected bullet points appear as editable text in a small card next to the selection">
</p>

## Features

- **Works on anything you can see:** images, videos, PDFs, screen shares, apps that block copying.
- **On-device and private:** uses Apple's Vision framework. Nothing is uploaded.
- **Text appears where you're looking:** a small card next to the cursor, not a big window.
- **Editable result:** fix a recognition mistake, select part of the text, or copy it all. The full text also goes to the clipboard automatically.
- **Lives in the menu bar,** opens at login, and takes English and Portuguese out of the box.
- **Automation:** a "Capture Text from Screen" action in the Shortcuts app, and a `getext://capture` URL for Raycast, Alfred or Stream Deck.

## Install

### Download

Requires macOS 14 or later.

1. Download **Getext-1.0.zip** from the [latest release](https://github.com/oeduardobrandao/getext/releases/latest), unzip it, and drag **Getext** into your Applications folder.
2. Open Getext. Because it isn't notarized by Apple yet, macOS blocks it the first time. Go to System Settings › Privacy & Security, scroll down to the message about Getext, and click **Open Anyway**.
3. Press **⇧⌘2**. Getext asks for **Screen Recording** access: turn it on in System Settings › Privacy & Security › Screen & System Audio Recording, then quit Getext from its menu-bar icon and open it again.
4. Optional: turn on **Open at login** in Getext's Settings (menu-bar icon › Settings…).

### Build from source

It takes about a minute. You need macOS 14 or later and [Xcode](https://apps.apple.com/app/xcode/id497799835) 26 or later.

1. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen), which generates the Xcode project:

   ```bash
   brew install xcodegen
   ```

2. Clone the repository:

   ```bash
   git clone https://github.com/oeduardobrandao/getext.git
   cd getext
   ```

3. Build and install to `/Applications`. Pick the line that matches your signing setup:

   ```bash
   TEAM_ID=YOUR_TEAM_ID ./install.sh --login   # your Apple Developer team (a free Personal Team works)
   TEAM_ID=- ./install.sh --login              # no Apple account: sign locally
   ```

   You can find your Team ID in Xcode › Settings › Accounts, or at [developer.apple.com/account](https://developer.apple.com/account) under Membership. `--login` makes Getext open at login; leave it out if you don't want that.

4. Grant **Screen Recording** access. The first time you press ⇧⌘2, Getext asks for it. Turn on Getext in System Settings › Privacy & Security › Screen & System Audio Recording, then quit Getext from its menu-bar icon and open it again.

To update later, pull the latest changes and run `./install.sh` again. With local signing (`TEAM_ID=-`), macOS treats every build as a new app, so you'll need to turn Screen Recording on again after each update. Signing with a team avoids that.

## Usage

| Action | How |
| --- | --- |
| Capture text | **⇧⌘2**, then drag over an area. Space picks a whole window, Esc cancels. |
| Copy part of the text | Select it in the card, then ⌘C |
| Copy everything and close | ⌘↩, or the copy button |
| Edit | Click into the text and type. ⌘Z undoes. |
| Dismiss | Esc, or click anywhere else |
| Show the last result again | Menu-bar icon › Show Last Result |

You can change the shortcut, turn off auto-copy, and toggle open-at-login in **Settings** (menu-bar icon › Settings…).

## Development

```bash
xcodegen generate                     # after changing project.yml
open Getext.xcodeproj                 # or build from the command line:
xcodebuild -project Getext.xcodeproj -scheme Getext -derivedDataPath build build
xcodebuild -project Getext.xcodeproj -scheme Getext -derivedDataPath build test
```

The default signing team in `project.yml` is the author's. Change `DEVELOPMENT_TEAM` to your own to build in Xcode.

The app icon is an Icon Composer file at `Icon/AppIcon.icon`. Xcode also builds a version of it for older macOS releases.

## License

MIT. See [LICENSE](LICENSE).
