# dynamic-island

A dynamic-island-style pill for the top of the screen, built with [Quickshell](https://quickshell.org) for Hyprland. One island appears on each monitor.

## What it shows

- **Idle:** this monitor's workspaces (the current one as a numbered capsule, the others as dots), the clock and the date, then the RAM in use and the battery level. While a track is playing, its art and title replace the date.
- **Volume, brightness and charge:** a gauge that fills up for a moment whenever one of the first two changes, and when you plug in the charger.
- **Notifications:** a popup that stays for 5 s and sends out a ripple. The island runs its own notification daemon.
- **Urgent notifications** stay until you dismiss them or open the Notifications tab, on top of full-screen windows and with Do not disturb on too. A battery warning (one with the icon `battery-caution`) also leaves when you plug in the charger.
- **Open panel:** four tabs, and the calendar behind the clock.
  - Media: art, controls, the timeline as a wave (flat while paused, click it to seek) and the volume.
  - Notifications: click one to open it, hover it to dismiss it, or clear them all.
  - Themes: every theme as a small preview of the desktop you would get, and the wallpapers of the current one.
  - Settings: everything the bar's settings window has, and the apps that run in the background, see [Settings](#settings).
- **Power menu and clipboard history:** each opens on its own with a key, see [Keybinds](#keybinds).

## Requirements

- Quickshell 0.3 or newer (tested with 0.3.2), built with the Hyprland, Pipewire, MPRIS, Notifications, Network, Bluetooth, UPower and SystemTray services
- Hyprland and PipeWire
- Fonts: Geist, and the variable Material Symbols Rounded (`ttf-material-symbols-variable`)
- Optional: the Papirus-Dark icon theme for app icons in notifications, kitty 0.38 or newer and ghostty for matching terminals, rofi 2 for a matching launcher (tested with 2.1.2)
- Optional, for the keybinds: `cliphist` and `wl-clipboard` (clipboard history), `hyprlock` (Lock in the power menu)
- Optional, for the settings: NetworkManager, BlueZ, `power-profiles-daemon`, `brightnessctl`, `gammastep` (night light), `hypridle` (lock when idle), and the full editors the pages link to: `nm-connection-editor`, `blueman-manager`, `pavucontrol`, `hyprmod`

## Install

```sh
git clone <repo> ~/.config/quickshell/dynamic-island
qs -c dynamic-island
```

The rest of your desktop follows the theme too, if you add a line to its config. Every line is optional, and none does harm while the file it names is missing. Kitty and waybar-qs need no setup.

For ghostty, the last line of `~/.config/ghostty/config`:

```
config-file = ?island-theme
```

For rofi, the last line of `~/.config/rofi/config.rasi`:

```
?import "island-theme.rasi"
```

For the window borders, a line in `~/.config/hypr/hyprland.lua`, below everything else that sets their color (with HyprMod, below `require("hyprland-gui")`):

```lua
pcall(dofile, os.getenv("HOME") .. "/.local/state/qs-theme.lua")
```

For the lock screen, your own colors and the line that replaces them, near the top of `~/.config/hypr/hyprlock.conf`. Use the four names further down, for example `outer_color = $accent`.

```
$accent = rgb(151515)
$bg = rgb(200, 200, 200)
$fg = rgb(10, 10, 10)
$clock = rgb(254, 254, 254)
source = ~/.local/state/qs-theme.conf
```

To start the island at login, see [Choosing the shell](#choosing-the-shell).

Stop any other notification daemon (mako, dunst, swaync, waybar-qs) first. If another daemon owns the bus name, the island quietly gets no notifications.

## Usage

| Action | Effect |
|---|---|
| Left click on the time or the date | Open the calendar |
| Left click elsewhere | Open the Settings tab, or Notifications if one is showing |
| Middle click | Play/pause |
| Scroll | Volume ±5% |
| Left / Right | Previous / next tab. In the calendar, previous / next month |
| Esc | One step back: from a settings page to the list, then close |
| The chevron, or a click outside | Close |

### IPC

```sh
qs -c dynamic-island ipc call island toggle          # open on Settings/close, on the focused monitor
qs -c dynamic-island ipc call island themes          # list themes
qs -c dynamic-island ipc call island theme "Nord"    # switch theme
qs -c dynamic-island ipc call settings openPage display   # or network, bluetooth, sound, power, shell, appearance (the Themes tab)
qs -c dynamic-island ipc call power toggle           # or clipboard, wallpaper
```

### Keybinds

`shell-switch.sh ipc` passes a key on to the shell that runs, so one bind works in the island and in the bar:

```lua
hl.bind("SUPER + O", hl.dsp.exec_cmd("~/.config/quickshell/shell-switch.sh ipc power toggle"))
```

| Key | After `ipc` | In the island |
|---|---|---|
| SUPER+O, SUPER+P, the power key | `power toggle` | Lock, log out, suspend, reboot, shut down. Left / Right and Enter, or the letter under each |
| SUPER+SHIFT+V | `clipboard toggle` | What you copied before. Type to search, Up / Down, Enter copies it again, Delete removes it |
| SUPER+W | `wallpaper toggle` | The wallpapers of the current theme, over the whole screen, as in the bar. Left / Right or scroll, Enter or a click takes one, R a random one |
| SUPER+T | `settings openPage appearance` | The Themes tab. In the bar, the Appearance page |
| The display key | `settings openPage display` | The display settings |

Esc, or the same key again, closes them. SUPER+T and the display key only open. Esc closes the Themes tab; from the display settings it goes back to the list of settings and a second Esc closes it. They open on the focused monitor, on top of full-screen windows too.

These keys are bound in `hyprland.lua` and in HyprMod's `hyprland-gui.lua`. The island itself has no key yet. To add one, use `ipc island toggle`, which does nothing while the bar runs.

## Settings

Each line shows what the thing is doing now. The round icons of Wi-Fi, Bluetooth and Sound are switches, a click on the rest of the line opens its page.

| Line | What you can do there |
|---|---|
| Wi-Fi | Join a network, type its password, or leave it. Company networks open in the connection editor |
| Bluetooth | Connect and disconnect your devices, search for new ones and pair them |
| Sound | Volume, microphone, and which output plays |
| Do not disturb | No popups, except urgent ones. Notifications are still listed |
| Display | Brightness, night light and its warmth, the attached displays, and the resolution, refresh rate and scale of the one you select. With a second display: extend, mirror or use only one, and which workspaces live on each |
| Power | Battery, power profile, and whether the computer locks and sleeps when idle |
| Shell | Dynamic Island or the bar |
| Hyprland options | Opens `hyprmod` |
| Background apps | The icons of apps like Steam or qBittorrent. Click one to open it, right click for its menu. The line is there only while such an app runs. The applets for Wi-Fi and Bluetooth are left out, because those have a line of their own |

A change to a display goes back by itself after 15 seconds unless you click Keep. The resolution, refresh rate and scale you keep are written to HyprMod's `~/.config/hypr/hyprland-gui.lua`, so they are still there after a reload or a login. Without that file they last until the next reload. HyprMod drops the rules of displays that are not plugged in when it saves, so plug the TV in before you press Save there. A display that mirrors another one, or is off, has no settings of its own.

The layout is not saved: after a reload or a login the displays stand side by side again. Night light and workspaces are saved in the bar's own settings file, so they are the same in both shells.

## Themes

The presets are Island Black (the default), Catppuccin Mocha, Tokyo Night, Gruvbox, Nord, Rosé Pine, Dracula, Everforest and Kanagawa. Your choice, and the wallpaper you picked for each theme, are saved to `theme.json` in Quickshell's state dir. The bar has the same themes in its settings, under Appearance, and uses the same file.

Picking a theme also changes:

- **The wallpaper.** Each theme has its own folder, `~/Pictures/Wallpapers/<theme name>/`. Add or remove images there whenever you like. A theme shows the image you last picked for it, or the first one in its folder. The button at the end of the row picks another one at random. The island draws the wallpaper itself and writes `~/.local/state/qs-wallpaper.conf` for hyprlock. While a folder is empty, you see the theme's background color.
- **Kitty, ghostty, rofi, the window borders, the lock screen and the bar**, through `apply-theme.sh`. **Your own configs are never edited.** The colors go into separate files that are read on top of your config:
  - kitty: `~/.config/kitty/{dark,light,no-preference}-theme.auto.conf`, [a kitty feature](https://sw.kovidgoyal.net/kitty/kittens/themes/). If you already have files with these names, they are left alone and kitty keeps your colors.
  - ghostty: `~/.config/ghostty/island-theme`.
  - rofi: `~/.config/rofi/island-theme.rasi`. It holds the colors and loads `rofi.rasi`, which gives the launcher the shape and the place of the open island. On the bar that line is left out, and the launcher has the shape of the bar in the colors of your theme.
  - window borders: `~/.local/state/qs-theme.lua`. The width is yours to choose: `border_size` in HyprMod, 0 for none.
  - lock screen: `~/.local/state/qs-theme.conf`.
  - the bar: `~/.local/state/qs-theme.json`.

The theme and its wallpaper stay when you switch to the bar. To give everything its own look back, run `./apply-theme.sh off`. That lasts until you pick a theme or start the island again.

To add a theme, add an entry to `themes.json` with its five colors plus a `kitty` and a `ghostty` theme name. `kitten themes` and `ghostty +list-themes` list the names. Everything else takes the five colors. Then create its wallpaper folder. Both shells show the theme as soon as you save the file.

### Where the wallpapers come from

| Theme | Source |
|---|---|
| Catppuccin Mocha | [orangci/walls-catppuccin-mocha](https://github.com/orangci/walls-catppuccin-mocha) |
| Dracula | [dracula/wallpaper](https://github.com/dracula/wallpaper), [aynp/dracula-wallpapers](https://github.com/aynp/dracula-wallpapers) |
| Everforest | [Apeiros-46B/everforest-walls](https://github.com/Apeiros-46B/everforest-walls) |
| Gruvbox | [AngelJumbo/gruvbox-wallpapers](https://github.com/AngelJumbo/gruvbox-wallpapers), [Omarchy](https://github.com/omacom/omarchy) |
| Island Black | NASA photos from Wikimedia Commons, [Omarchy](https://github.com/omacom/omarchy) |
| Kanagawa | [philikarus/Kanagawa-wallpapers](https://github.com/philikarus/Kanagawa-wallpapers), [Gurjaka/Kanagawa-Wallpapers](https://github.com/Gurjaka/Kanagawa-Wallpapers), Hokusai prints from Wikimedia Commons |
| Nord | [linuxdotexe/nordic-wallpapers](https://github.com/linuxdotexe/nordic-wallpapers), [Omarchy](https://github.com/omacom/omarchy) |
| Rosé Pine | [rose-pine/wallpapers](https://github.com/rose-pine/wallpapers) |
| Tokyo Night | [D3Ext/aesthetic-wallpapers](https://github.com/D3Ext/aesthetic-wallpapers), greed-d, [Omarchy](https://github.com/omacom/omarchy) |

They are fine on your own desktop. Many are artworks whose rights belong to their artists, so check before you republish them.

## Choosing the shell

`shell-switch.sh` decides which shell runs. The keybinds and the bar call it as `~/.config/quickshell/shell-switch.sh`, which is a link to the one in this folder (`ln -s dynamic-island/shell-switch.sh ~/.config/quickshell/`). Hyprland autostart (`hyprland.lua`, after `require("hyprland-gui")`) calls it with no argument, and it starts the saved choice from `~/.local/state/qs-active-shell` (waybar-qs if nothing is saved yet). Called with `dynamic-island` or `waybar-qs`, it starts the chosen shell and, once that is up, saves the choice and stops the other one. If the new shell cannot start, you keep the old one, now and at the next login. Both shells have a button for switching: Settings → Shell in the island and Settings → Appearance in waybar-qs.

Only one shell should run at a time. Both act as the notification daemon, and both draw the wallpaper.

## Files

| File | Purpose |
|---|---|
| `shell.qml` | Entry point: one island and one wallpaper per screen, IPC handler |
| `Island.qml` | The pill: which layer shows, its size, clicks and keys |
| `Stage.qml` | One layer of the pill, with the blur cross-fade |
| `MediaPage.qml`, `NotifsPage.qml`, `ThemesPage.qml`, `SettingsPage.qml`, `CalendarPage.qml` | The four tabs, and the calendar behind the clock |
| `PowerMenu.qml`, `Clipboard.qml` | What the power and clipboard keys open |
| `NetworkPage.qml`, `BluetoothPage.qml`, `SoundPage.qml`, `DisplayPage.qml`, `PowerPage.qml`, `ShellPage.qml` | The pages behind the settings list |
| `AppPage.qml`, `AppMenu.qml` | The menu of an app in the background |
| `Displays.qml` | Brightness, night light, the displays with their layout and settings, workspaces, and the settings file shared with the bar |
| `monitors.js`, `monitors.test.js` | Display layouts and settings as Hyprland commands (began as a copy of the bar's), the rule in `hyprland-gui.lua`, and their checks |
| `themes.json` | The themes. The bar reads this list too |
| `Theme.qml` | The current colors, the saved theme and wallpapers |
| `Walls.qml` | The images in one theme's folder |
| `Wallpaper.qml` | Background layer that draws the wallpaper |
| `WallPicker.qml` | The full-screen wallpaper picker behind SUPER+W |
| `Notifs.qml` | Notification server, and what is urgent |
| `Wave.qml`, `Level.qml`, `Mini.qml` | The song timeline, the volume/brightness/charge gauge, the miniature desktop |
| `SubPage.qml`, `Line.qml`, `Toggle.qml`, `Choice.qml`, `Chip.qml`, `Btn.qml` | What the settings are made of: page frame, line, switch, one of a few, one of many, button |
| `Art.qml`, `Icon.qml`, `IconBtn.qml`, `NotifIcon.qml`, `NotifText.qml`, `T.qml` | Small UI helpers |
| `rofi.rasi` | The look of rofi while the island runs |
| `apply-theme.sh` | Makes everything else follow the theme, or gives it its own look back (`apply-theme.sh off`) |
| `shell-switch.sh` | Starts the island or the bar, and passes keybinds on to the one that runs |
| `apply-theme.test.sh`, `shell-switch.test.sh` | Check those two in a throwaway home |

`details.md` explains the design decisions, `architecture.drawio` shows how the parts connect.
