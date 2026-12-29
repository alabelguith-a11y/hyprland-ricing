# Details

## What it is

waybar-qs, "the bar": a Quickshell (QML) shell for Hyprland with a classic bar at the top of each monitor, its popups, a settings window, a power menu, a clipboard history and the wallpaper behind everything. `~/.config/quickshell/dynamic-island` is the other shell on this computer, and its `shell-switch.sh` swaps between the two. `ARCH-SETUP.md` covers installing it, this file covers how it works and why.

## Components

- **`shell.qml`** creates the five parts: `Bar`, `SettingsWindow`, `NotificationPopups`, `Clipboard` and `Wallpaper`.
- **`Bar.qml`** draws three islands on each screen (`Island.qml` is the rounded box). Left: launcher, window title, track. Middle: date, workspaces, time. Right: tray, clipboard, notifications, idle lock, CPU, memory, network, Bluetooth, volume, battery, settings, power. It asks for CPU, memory and network every 2 seconds and for `hypridle` every 5. The rest reports by itself.
- **`PopupPanel.qml`** is the frame of everything that drops down from the bar: `CalendarView`, `ClockView`, `NotificationList`, `AudioPanel`, `BluetoothPanel` and `MenuList` (the menus of tray icons). The settings window uses the panels for sound, Bluetooth and notifications as well.
- **`SettingsWindow.qml`** has the pages Display, Sound, Network, Bluetooth, Power, Notifications and Appearance (theme, wallpaper, which shell runs), plus the night light. `monitors.js` turns a display layout into Hyprland commands.
- **`NotifStore.qml`** (singleton) is the notification server, with the history and Do not disturb. `NotificationPopups.qml` draws the cards, and the volume and brightness display.
- **`Clipboard.qml`** is the history of `cliphist`, with small pictures. It starts the `wl-paste` watchers if none run.
- **`Wallpaper.qml`** draws the wallpaper, lets you pick one, and tells hyprlock which one it is. Each theme has its own folder, `~/Pictures/Wallpapers/<theme name>/`. `walls.js` decides which image of it you see.
- **`PowerMenu.qml`** locks, logs out, suspends, reboots or shuts down.
- **`Idle.qml`** (singleton) shows and switches `hypridle`.
- **`Theme.qml`** (singleton) has the colors, the themes, the sizes and the commands the bar launches. It saves the theme you pick and runs the island's `apply-theme.sh`.
- **`keyd/default.conf`** gives the display key of the Dell keyboard a key of its own, see `ARCH-SETUP.md`.

## Run and test

```sh
qs -p /etc/xdg/quickshell/waybar-qs/shell.qml          # run it in the foreground, with its log
~/.config/quickshell/shell-switch.sh waybar-qs         # switch to it (or to dynamic-island) and remember that
qs -p /etc/xdg/quickshell/waybar-qs/shell.qml ipc show # what a keybind can call: power, settings, nightlight, clipboard, wallpaper
node monitors.test.js                                  # display layouts
node walls.test.js                                     # which wallpaper you see
/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml *.qml     # warnings about missing Quickshell types are expected
```

Keybinds call `~/.config/quickshell/shell-switch.sh ipc power toggle`, not the bar itself, so that they work in both shells.

Quickshell reloads the running bar when you save a file. After changing several at once, run `touch shell.qml`: a reload misses files that change while it loads.

## Files it shares

All in `~/.local/state`:

| File | Written by | Read by |
|---|---|---|
| `qs-theme.json` | the island's `apply-theme.sh` | `Theme.qml`: the colors |
| `quickshell/by-shell/<id of the island>/theme.json` | `Theme.qml` and the island | both: the theme, and your wallpaper for each |
| `quickshell/by-shell/<id>/settings.json` | `SettingsWindow.qml` and the island | both: night light, display modes, workspaces |
| `qs-wallpaper` | `Wallpaper.qml` | `Wallpaper.qml`, while there is no theme |
| `qs-wallpaper.conf` | the shell that runs | hyprlock |
| `qs-active-shell` | `shell-switch.sh` | `shell-switch.sh` at login, and the Appearance page |

The list of themes is `themes.json` in the island's folder.

## Key decisions

- **You pick a theme in either shell, and it counts in both.** At first only the island had a selector. Now the bar has one too, but not a list or a memory of its own: it uses the island's `themes.json` and `theme.json`, so the two cannot disagree. Picking one saves it and runs the island's `apply-theme.sh`. That writes `qs-theme.json`, and the bar changes its colors when that file changes.
- **Wallpapers belong to a theme.** You see the image you last picked for it, or the first one in its folder, or its background color while the folder is empty. Images directly in `~/Pictures/Wallpapers` are for the bar without a theme.
- **Without `qs-theme.json`, or if it cannot be read, the bar has its own look**: cyan on dark grey, navy notification cards, a pink wallpaper picker, and the wallpaper saved in `qs-wallpaper`. `~/.config/quickshell/dynamic-island/apply-theme.sh off` deletes the file. Without the island there is no selector either.
- **Red stays red in every theme** (`Theme.warn`): urgent messages, shut down, a nearly empty battery.
- **A popup never stays longer than 5 seconds, not even an urgent one** (`maxTimeout`). It is in the list behind the bell afterwards. In the island, urgent messages wait for you instead.
- **The bar is the only notification server while it runs.** Another one (mako, dunst) must not run at the same time, and neither must the island.
- **The settings file is shared with the island.** Quickshell keeps only the keys it knows when it writes, so a new key has to be added in the island's `Displays.qml` too.
- **A new display layout goes back after 15 seconds** unless you confirm it, because the screen with the question may have gone dark.
- **The network menu is the one of `nm-applet`**, which the bar starts and hides from the tray.
