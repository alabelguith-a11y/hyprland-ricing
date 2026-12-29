# Details

## What it is

The config files of one Hyprland desktop, as they run on the computer. There are two shells to choose from, both written in QML for [Quickshell](https://quickshell.org): a dynamic island and a classic bar. A theme you pick in either one also colors the terminals, the launcher, the window borders and the lock screen.

## Components, and where each one goes

| Here | On the computer | What it is |
|---|---|---|
| `quickshell/dynamic-island/` | `~/.config/quickshell/dynamic-island/` | The dynamic island. Its `README.md` covers using it, its `details.md` how it works |
| `quickshell/waybar-qs/` | `/etc/xdg/quickshell/waybar-qs/` | The bar, see its `details.md`. `~/.config/quickshell/waybar-qs` is only a link to it, so there is one copy. Start it with `shell-switch.sh`, which knows it by the path in `/etc/xdg` |
| `quickshell/shell-switch.sh` | `~/.config/quickshell/shell-switch.sh` | A link into the island's folder. Starts one shell, stops the other, and hands your keys to the one that runs |
| `hypr/` | `~/.config/hypr/` | Hyprland (`hyprland.lua`, and `hyprland-gui.lua` from HyprMod), hyprlock, hypridle, the battery warning, and the scripts behind the volume, brightness and performance keys |
| `rofi/config.rasi` | `~/.config/rofi/config.rasi` | The launcher |
| `kitty/`, `ghostty/` | `~/.config/kitty/`, `~/.config/ghostty/` | The terminals |
| `now-playing.sh` | `~/.config/now-playing.sh` | Tells the shell which song plays |
| `quickshell/waybar-qs/keyd/default.conf` | `/etc/keyd/default.conf` | Gives the display key of a Dell keyboard a key of its own |

`architecture.drawio` shows how they work together.

## Run and test

The packages are in `ARCH-SETUP.md` for the bar, and under Requirements in the island's `README.md`.

```sh
~/.config/quickshell/shell-switch.sh                   # start the shell you used last
~/.config/quickshell/shell-switch.sh dynamic-island    # switch to it, or to waybar-qs
Hyprland --verify-config                               # mistakes in ~/.config/hypr
```

The checks need no desktop and leave yours alone:

```sh
(cd quickshell/dynamic-island && ./apply-theme.test.sh && ./shell-switch.test.sh && node monitors.test.js)
(cd quickshell/waybar-qs && node monitors.test.js && node walls.test.js)
hypr/battery-monitor.test.sh
```

## Key decisions

- **This repository is a copy.** The files on the computer are the ones in use. Change them there, then copy them here.
- **What the shells write is not here**: the theme you picked and the colors they hand to the other programs (`*-theme.auto.conf`, `island-theme*`, `~/.local/state/qs-*`). The island writes them when it starts.
- **No wallpapers.** Many belong to their artists. The island's `README.md` says where they come from. They go into `~/Pictures/Wallpapers/<theme name>/`.
- **Some lines only fit this computer**, so change them on yours: the French keyboard and the screens in `hypr/hyprland-gui.lua`, and in `hypr/hyprland.lua` the TV and the `sudo mount` of a Windows partition at login.
