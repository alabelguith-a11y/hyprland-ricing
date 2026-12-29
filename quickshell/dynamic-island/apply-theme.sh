#!/bin/sh
# Make the rest of the desktop follow the theme you pick in the island or in the bar. Your own configs are never edited.
#   apply-theme.sh [--bar] "<kitty theme>" "<ghostty theme>" <bg> <surface> <fg> <muted> <accent>
#   apply-theme.sh off    everything gets its own look back, until you pick a theme or start the island again
# rofi takes the shape of the island as well, or with --bar only the colors.
# The names are those of `kitten themes` and `ghostty +list-themes`. The colors are written #rrggbb.
# kitty lets <dark|light|no-preference>-theme.auto.conf override the colors in kitty.conf, and drops them once deleted.
# Everything else reads one of these files through an optional line in its own config, see README.md.
mark="# Written by the dynamic island"    # a kitty file that starts differently is yours
kitty="$HOME/.config/kitty"
ghostty="$HOME/.config/ghostty/island-theme"
rofi="$HOME/.config/rofi/island-theme.rasi"
state="$HOME/.local/state/qs-theme"       # .json is for the bar, .lua for the window borders, .conf for the lock screen
exec 9>"${XDG_RUNTIME_DIR:-$HOME/.cache}/island-theme.lock"; flock 9    # quick clicks queue up, so the last theme wins
shape="@theme \"$(cd "$(dirname "$0")" && pwd)/rofi.rasi\""
if [ "$1" = --bar ]; then shape=; shift; fi
put() { cat > "$1.tmp" && mv "$1.tmp" "$1"; }                           # in one step, so nobody reads half a file

if [ "$1" = off ]; then
    rm -f "$ghostty" "$rofi" "$state.json" "$state.lua"
    : > "$state.conf"    # hyprlock complains about a missing one
    hyprctl reload config-only
else
    printf 'theme = %s\n' "$2" | put "$ghostty"
    # rofi cannot fade a color, so glass, here and edge are the background at 94%, the accent at 20% and the text at 9%
    printf '/* %s */\n%s\n* { bg: %s; glass: %sf0; surface: %s; fg: %s; muted: %s; accent: %s; here: %s33; edge: %s17; }\n' \
        "${mark#\# }" "$shape" "$3" "$3" "$4" "$5" "$6" "$7" "$7" "$5" | put "$rofi"
    printf '{ "bg": "%s", "surface": "%s", "fg": "%s", "muted": "%s", "accent": "%s" }\n' "$3" "$4" "$5" "$6" "$7" | put "$state.json"
    printf 'hl.config({ general = { col = { active_border = "rgb(%s)", inactive_border = "rgba(%s17)" } } })\n' "${7#?}" "${5#?}" | put "$state.lua"
    printf '$accent = rgb(%s)\n$bg = rgb(%s)\n$fg = rgb(%s)\n$clock = rgb(%s)\n' "${7#?}" "${3#?}" "${5#?}" "${5#?}" | put "$state.conf"
    hyprctl eval "$(cat "$state.lua")"    # now; the file is for the next reload
fi > /dev/null

if [ "$1" != off ]; then    # the cached copy first, so this works offline and at once
    colors=$(kitten themes --cache-age=-1 --dump-theme "$1" 2>/dev/null || kitten themes --dump-theme "$1") ||
        { echo "kitty has no theme called '$1', keeping its colors" >&2; colors=; }
fi
for scheme in dark light no-preference; do
    f="$kitty/$scheme-theme.auto.conf"
    if [ -e "$f" ] && ! head -n 1 "$f" | grep -q "^$mark"; then
        echo "$f is not from the island, leaving it alone" >&2
    elif [ "$1" = off ]; then
        rm -f "$f"
    elif [ -n "$colors" ]; then
        printf '%s for the theme you picked.\n%s\n' "$mark" "$colors" | put "$f"
    fi
done
pkill -USR1 -x kitty      # both reload their config on these signals
pkill -USR2 -x ghostty
exit 0
