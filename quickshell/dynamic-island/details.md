# Details

## What it is

A Quickshell (QML) shell for Hyprland: a pill at the top of each monitor that grows into whatever it has to show, plus the wallpaper behind everything. It replaces waybar-qs, and `shell-switch.sh` swaps between the two. `README.md` covers installing and using it, this file covers how it works and why.

## Components

- **`shell.qml`** creates one `Wallpaper` and one `Island` per screen, offers the IPC targets `island`, `settings`, `power`, `clipboard` and `wallpaper`, and has the clipboard history fed (`wl-paste` into `cliphist`).
- **`Island.qml`** holds the state: `expanded`, `mode` (`idle`, `gauge`, `notif`), `tab` (4 is the calendar), and `menu` for what a keybind opened in place of the tabs. It also reads the system tray, the battery and the RAM in use. Exactly one `Stage` is shown at a time, and the pill springs to that stage's implicit size. To add a state, add a `Stage` and pick it in `pill.stage`.
- **The four tabs and `CalendarPage.qml`** are stages too, inside the panel. The panel is as tall as the current one.
- **`SettingsPage.qml`** is a list with pages behind it. `Island.sub` names the open one, and `SettingsPage.parts` lists them all. A page is built when you open it and gone when you leave, so nothing scans, searches or polls in the background. To add one, write a `SubPage`, add it to `parts` and give it a `Line`.
- **`AppPage.qml`** is such a page, for the menu of an app in the tray. `AppMenu.qml` draws the menu, and a submenu is another `AppMenu` below its line.
- **`PowerMenu.qml`** and **`Clipboard.qml`** are stages of their own, opened by `Island.toggle()`. The clipboard is built when you open it and gone when you leave.
- **`WallPicker.qml`** is the wallpaper picker of the bar: a window of its own over the whole screen, with the images of the current theme. `shell.qml` builds it when you open it, and closes the island then.
- **`Displays.qml`** (singleton) looks after brightness, night light, the displays (layout, resolution, refresh rate, scale) and the workspaces of each. It runs `brightnessctl`, `gammastep` and `hyprctl`. `monitors.js` turns a layout or a setting into Hyprland commands, and writes the rule that makes a setting last.
- Wi-Fi, Bluetooth, sound, battery and power profiles need no helper: the pages talk to Quickshell's own services.
- **`Theme.qml`** (singleton) has the animated current colors, saves the theme and one wallpaper per theme, and runs `apply-theme.sh`. The themes are in **`themes.json`**, so that the bar can show the same list.
- **`Notifs.qml`** (singleton) is the notification server. It drops the messages of the volume and now-playing scripts, because the island already shows both, and turns the brightness script's message into the gauge. `urgent` is the newest urgent message you have not seen in the list yet: the pill shows it for as long as there is one.
- **`apply-theme.sh`** writes the colors of a theme for kitty, ghostty, rofi, the window borders, the lock screen and the bar, or deletes them (`off`). Open terminals, the borders and the bar change at once, rofi and the lock screen when they next open. The bar calls it with `--bar`, and rofi then gets the colors without the island's shape.
- **`rofi.rasi`** is the launcher as the open island. Its sizes are those of `Clipboard.qml`, so change them together. Its colors come from `Theme.qml`, through `apply-theme.sh`.
- **`shell-switch.sh`** starts one shell and stops the other. On the bar it also takes the island's shape out of rofi's theme file. `shell-switch.sh ipc …` passes a keybind on to the one that runs. Everything outside this folder calls it through the link `~/.config/quickshell/shell-switch.sh`.

## Run and test

```sh
qs -p ~/.config/quickshell/dynamic-island        # run it in the foreground, with its log
~/.config/quickshell/shell-switch.sh dynamic-island   # switch to it (or to waybar-qs) and remember that
./apply-theme.test.sh                            # what follows the theme, in a throwaway home
node monitors.test.js                            # display layouts and settings
./shell-switch.test.sh                           # which shell gets a keybind, and what a switch changes
/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml *.qml    # warnings about missing Quickshell types are expected
```

Quickshell reloads the running island when you save a file. Two limits:

- It starts at the first file that changes and misses the ones that follow while it loads. After changing several at once, run `touch shell.qml`: it loads again if it missed one.
- It cannot take a new inline `component` ("… is not a type"), and until the next good reload the island ignores its keys. Give the component a file of its own, or restart the island.

## Key decisions

- **Everything is themed by files next to your config, never by editing it.** The first version relied on a permanent `include` at the end of `kitty.conf`, and there was no way back to your own colors. Kitty reads its `*-theme.auto.conf` files on top of `kitty.conf` and forgets them when they are deleted. The others have an optional line for their file. Deleting the files is the whole undo. The script leaves kitty files alone that do not carry its own first line.
- **The theme stays when you switch to the bar.** It used to end with the island, and the bar had one fixed look. Now a theme is something you pick once for the whole desktop, in either shell. The bar reads and writes the island's `theme.json`, so the wallpaper you picked for a theme is the same in both as well.
- **The window borders are set twice**: with `hyprctl eval` for now, and in a file for the next reload. Hyprland does not watch that file, and a full reload would end "Mirror" or "Only HDMI-A-1". HyprMod sets a border color too, so the file is read after HyprMod's.
- **hyprlock gets an empty file after `off`, not none**, because it logs an error about a missing one.
- **Rofi has one shape per shell, in the colors of your theme.** `~/.config/rofi/config.rasi` is the look of the bar: the sizes of its clipboard window and, without a theme, the colors of its `Theme.qml`. The last line imports the island's file. The `@theme` in there replaces the whole look, so the two never mix. Without it, only the colors are replaced. Rofi's settings (modes, name formats) are shared.
- **Rofi's window covers the whole screen**, because only such a window may lie on top of the pill. Rofi then takes every click for one on the menu, so the space around the panel is made of invisible buttons that close it. One limit: in a menu without a single entry, rofi 2.1.2 crashes on that click instead of just closing.
- **The number in rofi's search field does a job.** In a full-screen window, rofi fits the panel to the results only when that number changes. Without it the panel would keep its first height.
- **An urgent message waits, everything else leaves.** The battery warning used to be gone after 5 seconds like any other. It has a button, because it does not leave by itself, and opening the Notifications tab counts as having read it. It also passes Do not disturb and covers full-screen windows: a laptop that switches off is worse than an interruption. The charger is its answer, so plugging in removes it.
- **The battery script only sends messages.** It is `battery-monitor.sh` in the Hyprland folder. The island knows it by its icon, `battery-caution`, so another script can use the same. At login it waits until a shell takes messages. One that comes earlier is lost, or starts mako, and mako keeps the job for the whole session.
- **The tray is read from the start, not when you open the settings.** Some apps look for one only when they start, and then have no icon until you restart them.
- **The tray has a line in the settings, not a place in the pill.** The pill shows what changes. An icon that never does would only make it wider.
- **RAM and battery have a place in the pill**, because they change and you want them without opening anything. RAM is `MemTotal` minus `MemAvailable`, which is what the bar shows too. It is read every 2 seconds, and only while the closed pill is on screen. Without a battery there is only the RAM.
- **The new shell starts before the old one stops.** In the gap, D-Bus would start mako for the next notification, and mako would keep the job. The choice is saved only after that too, so a shell that cannot start is not remembered for the next login.
- **Keybinds go to `shell-switch.sh ipc`, never to one shell.** They used to name the bar's path, so in the island they did nothing. The island's targets have the bar's names, and its power menu has the bar's commands and letters.
- **The open island covers full-screen windows, and takes keys only once it has been drawn.** Hyprland hides the closed one behind them and stops drawing it. A power menu opened in that state would be invisible while P still shuts down. If it is not drawn within 150 ms, `Island.qml` moves to a new surface.
- **The pointer does not move the selection** in the power menu and the clipboard, it only lights up what it is on. It may rest there by chance when a key opens the menu, and Enter would then reboot instead of lock.
- **Delete removes a clipboard entry.** The bar uses Ctrl+D, but a global Hyprland bind (rofi) takes that key first.
- **Pictures from the clipboard are decoded into the runtime folder while the history is open**, and deleted when it closes. They may be private, and that folder is memory.
- **The shell that finds no `wl-paste` watcher starts one.** Watchers outlive the shell that started them, so a second pair would store everything twice.
- **One settings file for both shells.** `Displays.qml` reads and writes the bar's `settings.json`. A copy of its own would drift, and switching shells would bring back an old display layout. Quickshell only keeps the keys it knows when it writes, so a key that is new in the bar has to be added here too.
- **Wi-Fi passwords go to NetworkManager over D-Bus**, not on an `nmcli` command line, where every running program can read them.
- **A new network that fails is forgotten again, a saved one never.** NetworkManager saves a network before it knows whether the password is right. `forget()` deletes the saved password, so `fresh` is worked out anew for every try.
- **A change to a display has to be confirmed.** The question appears on every display, because the one you clicked on may have gone dark, and above full-screen windows, because no answer means going back. Until it is answered, the keys open nothing.
- **The resolution, refresh rate and scale you keep go into HyprMod's `hyprland-gui.lua`.** What `hyprctl` sets is gone after the next reload. A file of the island's own would silently win over HyprMod or lose to it. This way both show the same values. Only `mode` and `scale` in the display's last rule change. A display without a rule gets one by make and model, so it follows the TV and not the port.
- **Hyprland looks away while that file is written.** It reloads when the file changes, and that would end "Mirror" or "Only HDMI-A-1". So auto reload is off for a second. A timer inside Hyprland turns it on again, which works even if the island is gone by then.
- **Only scales that come out at whole pixels are offered.** Hyprland takes no others: it picks the nearest one and shows a warning.
- **Lines stay under the pointer.** Found Bluetooth devices appear below the search line, your devices are sorted by name only, and a network you are trying to join keeps its place. Otherwise a second click could pair a stranger's phone.
- **Text is always plain** (`T.qml`). Song titles, network names and device names come from strangers, and Qt would show anything that looks like HTML as HTML, including pictures from the web.
- **The look: an island in water.** The land is a solid pill in the theme's background color, readable on any wallpaper. The water moves: a notification sends out a ripple, the song is a wave that goes flat when paused, volume rises like a tide. A capsule always means "you are here" (workspace, tab, today). Everything else stays quiet.
- **Motion respects the system's reduced motion setting** (`Theme.calm`): no ripple and a still wave.

## Costs that were measured, so they stay fixed

- `Wave.qml` draws its wave once and slides it at 25 steps a second. Repainting it every frame took 45% of a CPU core, now it is about 6% while you look at it and nothing otherwise.
- `Icon.qml` must not animate the `FILL` axis. Every step is another font instance that Qt keeps, which leaked about 1 MB per opening. The tabs cross-fade two icons instead.
- `ThemesPage.qml` is built on the first visit. Nine folder models and their images cost about 60 MB at login otherwise.
- The settings list is built when the island first opens. Opening all six pages 40 times over adds about 30 MB the first time and nothing after that, and an open page uses no measurable CPU.
