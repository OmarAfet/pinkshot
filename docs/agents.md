# Pinkshot: instructions for AI agents

Pinkshot is a macOS menu bar app. The user presses Shift-Command-2, selects an area of the screen,
draws on it in pink, and presses Shift-Command-2 again. The picture is then on the clipboard, ready
to paste. Shift-Command-1 copies an area at once, without drawing. Source: https://github.com/OmarAfet/pinkshot (MIT).

## Install or update

Needs macOS 14 or later. No sudo.

```sh
curl -fsSL https://omarafet.github.io/pinkshot/install.sh | bash
```

You can read the script first: https://omarafet.github.io/pinkshot/install.sh. It downloads the
latest release from GitHub, puts `Pinkshot.app` in /Applications (or ~/Applications when that folder
is not writable), and opens it. The app sets itself to open at login.

Check that it runs: `pgrep -x Pinkshot`

## Tell the user

The app needs the Screen Recording permission. macOS lets only the user turn it on, so do not try to
do it for them. Tell them:

1. In the Pinkshot window, choose Open Settings.
2. Turn on Pinkshot.
3. Choose Quit & Reopen.
4. Press Shift-Command-2.

An update needs the permission again.

To open that settings page again:

```sh
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
```

## When the user sends you a picture from Pinkshot

The pink marks (exactly #FF00FF) are the user's own. A line or a loop shows the area they mean. A dot
marks a point. The marks are not part of the design in the picture.

## Change the settings

Settings are in the defaults domain `io.github.omarafet.pinkshot`. Restart the app after a change:
`pkill -x Pinkshot; sleep 1; open -a Pinkshot`

| Key | Type | Meaning |
|-|-|-|
| `enabled` | bool | The shortcuts are on. Default: true |
| `keyCode` | int | The macOS virtual key code of the drawing shortcut. Default: 19 (the 2 key) |
| `modifiers` | int | The sum of: Shift 131072, Control 262144, Option 524288, Command 1048576. Default: 1179648. Include Control, Option or Command |
| `quickKeyCode`, `quickModifiers` | int | The same for the shortcut that copies without drawing. Default: 18 (the 1 key) and 1179648 |

Set `keyCode` and `modifiers` together. For example, Option-Command-S:

```sh
defaults write io.github.omarafet.pinkshot keyCode -int 1
defaults write io.github.omarafet.pinkshot modifiers -int 1572864
```

"Open at Login" is in the menu of the menu bar icon.

## Change the app itself

Needs Xcode. The colour, pen width, dot size and window size are constants in `src/Look.swift`.

```sh
git clone https://github.com/OmarAfet/pinkshot.git && cd pinkshot
./build.sh test   # tests; they do not touch the clipboard
./build.sh        # builds, installs in /Applications and starts it
```

## Remove it

Ask the user to turn off "Open at Login" in the menu first. Then:

```sh
pkill -x Pinkshot
rm -rf /Applications/Pinkshot.app
defaults delete io.github.omarafet.pinkshot
tccutil reset ScreenCapture io.github.omarafet.pinkshot
```
