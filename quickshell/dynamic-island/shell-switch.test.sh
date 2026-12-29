#!/bin/sh
# Checks how shell-switch.sh passes keybinds on and changes shells, with a stand-in for qs: ./shell-switch.test.sh
here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" PATH="$tmp:$PATH" tmp up
# like the real one: qs -p <shell.qml> ipc call … fails unless that shell runs
printf '#!/bin/sh\ncase "$2" in *"/$up/"*) shift 4; echo "$up: $*" >> "$tmp/heard" ;; *) echo "No running instances" >&2; exit 255 ;; esac\n' > "$tmp/qs"; chmod +x "$tmp/qs"
fail=0; check() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: got '$2'"; fail=1; fi; }
press() { : > "$tmp/heard"; "$here/shell-switch.sh" ipc "$@" 2>/dev/null; code=$?; heard=$(cat "$tmp/heard"); }

up=dynamic-island; press power toggle
check "the island gets the key while it runs"      "$heard, $code" "dynamic-island: power toggle, 0"
up=waybar-qs; press settings openPage display
check "the bar gets it while that runs"            "$heard, $code" "waybar-qs: settings openPage display, 0"
up=none; press power toggle
check "with neither it fails, and starts nothing"  "$heard, $code" ", 255"
check "a key never changes the saved choice"       "$(find "$tmp" -name qs-active-shell)" ""

# a stand-in that starts and stops anything
printf '#!/bin/sh\nexit 0\n' > "$tmp/qs"; cp "$tmp/qs" "$tmp/pgrep"; chmod +x "$tmp/pgrep"
rofi="$tmp/.config/rofi/island-theme.rasi"; mkdir -p "$(dirname "$rofi")"; look='@theme "/island/rofi.rasi"'; colors='* { accent: #123456; }'
printf '%s\n%s\n' "$look" "$colors" > "$rofi"
unset XDG_STATE_HOME; "$here/shell-switch.sh" dynamic-island
check "the island keeps its launcher"              "$(cat "$rofi")" "$look
$colors"
"$here/shell-switch.sh" waybar-qs
check "on the bar the launcher keeps only the colors" "$(cat "$rofi")" "$colors"
check "the choice is remembered"                   "$(cat "$tmp/.local/state/qs-active-shell")" waybar-qs
rm "$rofi"; "$here/shell-switch.sh" waybar-qs; check "without a theme the bar starts as well" "$?" 0
exit $fail
