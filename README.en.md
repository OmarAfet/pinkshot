<img src="docs/icon.png" width="96" alt="">

# Pinkshot

[العربية](README.md)

Select an area of your Mac's screen, circle what matters, and paste it anywhere. Pinkshot is a menu
bar app that uses about 12 MB of memory.

## Use

| Step | Do |
|-|-|
| Select an area | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>2</kbd> (Space selects a window, Esc cancels) |
| Draw | Drag for a line, click for a dot |
| Undo | <kbd>⌘</kbd><kbd>Z</kbd> |
| Copy and close | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>2</kbd> again, or Return |
| Copy an area at once, without drawing | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>1</kbd> |
| Close without a copy | Esc |

The menu bar icon turns Pinkshot on and off, changes the shortcut, and controls the start at login.

## Privacy

Pinkshot has no network code. A picture goes to your clipboard and nowhere else: macOS writes one
temporary file during the selection, and Pinkshot deletes it as soon as it has read it.

macOS requires the Screen Recording permission for every app that takes screenshots, and only you
can turn it on.

## Install

Paste this to your AI agent:

```
Install Pinkshot on this Mac. Follow https://omarafet.github.io/pinkshot/agents.md
```

Or paste this in Terminal. The same line updates it.

```sh
curl -fsSL https://omarafet.github.io/pinkshot/install.sh | bash
```

Then turn on the permission: in the Pinkshot window, choose Open Settings, turn on Pinkshot, and
choose Quit & Reopen. It needs macOS 14 or later.

You can also [download the app](https://github.com/OmarAfet/pinkshot/releases/latest/download/Pinkshot.zip).
macOS blocks it the first time, because it is not registered with Apple. To allow it, open System
Settings > Privacy & Security and choose Open Anyway.

## Change it

The colour, pen width and window size are in [`src/Look.swift`](src/Look.swift). `./build.sh`
builds, installs and starts the app (it needs Xcode). `./build.sh test` runs the tests, which do not touch your
clipboard.

## Decisions

- **Swift and AppKit, no dependencies.** The menu bar item, the global shortcut and a window that
  shows over a full-screen app without moving the screen are all AppKit parts.
- **The selection is macOS's own `screencapture -i`**, so it looks and works as ⇧⌘4 does.
- **The copy is sRGB**, so the pink in the file is exactly 255, 0, 255.
- **No Apple certificate.** The app is free of one on purpose, so an update needs the permission
  again: macOS ties it to the exact build. Your own builds keep it if you have a certificate.
- **The app moves itself to Applications** when it is opened from another folder, so there is
  nothing to drag.

## Remove it

Turn off "Open at Login" in the menu, quit Pinkshot, then delete it from Applications.

## Licence

[MIT](LICENSE). The heading font on the page is Rubik, under the [OFL](docs/fonts/OFL.txt).

<p align="center"><b>Proudly made in Saudi Arabia 🇸🇦</b></p>
