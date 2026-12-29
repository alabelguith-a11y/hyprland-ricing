#!/bin/sh
# Start the chosen Quickshell config and stop the other one.
#   shell-switch.sh                    start the saved choice (used for autostart)
#   shell-switch.sh dynamic-island     switch now and remember it
#   shell-switch.sh waybar-qs
#   shell-switch.sh ipc power toggle   pass a keybind on to the shell that runs
state="${XDG_STATE_HOME:-$HOME/.local/state}/qs-active-shell"
waybar=/etc/xdg/quickshell/waybar-qs/shell.qml
island="$HOME/.config/quickshell/dynamic-island/shell.qml"
rofi="$HOME/.config/rofi/island-theme.rasi"    # written by the island's apply-theme.sh

# Both shells answer to the same words, so a keybind need not know which one is there.
if [ "$1" = ipc ]; then
    shift
    qs -p "$island" ipc call "$@" 2>/dev/null || exec qs -p "$waybar" ipc call "$@"
    exit
fi

choice=${1:-$(cat "$state" 2>/dev/null)}
choice=${choice:-waybar-qs}
case "$choice" in
    dynamic-island) on=$island; off=$waybar ;;
    waybar-qs)      on=$waybar; off=$island ;;
    *) echo "unknown shell, use dynamic-island or waybar-qs" >&2; exit 1 ;;
esac

# Start the new shell, and stop the old one only once the new one is up. That way a broken config leaves you the shell
# you had, and there is no moment without a notification service, in which D-Bus would start mako and leave it the job.
pgrep -f "qs -p $on" >/dev/null || pgrep -f "qs -c $(basename "$(dirname "$on")")" >/dev/null || qs -p "$on" -d
tries=100
until qs -p "$on" ipc show >/dev/null 2>&1; do
    tries=$((tries - 1)); [ $tries -gt 0 ] || { echo "$on did not start, keeping the old shell" >&2; exit 1; }
    sleep 0.1
done
# saved only now, so a shell that can't start isn't remembered for the next login
mkdir -p "$(dirname "$state")" && printf '%s\n' "$choice" > "$state"
qs kill -p "$off" >/dev/null 2>&1
# Both shells keep your theme. Only rofi has the shape of the shell that runs: without this line it is that of the bar.
if [ "$on" = "$waybar" ] && [ -e "$rofi" ]; then sed -i '/^@theme/d' "$rofi"; fi
