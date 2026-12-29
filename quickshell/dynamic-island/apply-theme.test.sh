#!/bin/sh
# Checks apply-theme.sh in a throwaway home: ./apply-theme.test.sh
here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_RUNTIME_DIR="$tmp" PATH="$tmp/bin:$PATH"
k="$HOME/.config/kitty"; g="$HOME/.config/ghostty"; r="$HOME/.config/rofi"; q="$HOME/.local/state/qs-theme"; mkdir -p "$k" "$g" "$r" "$tmp/bin" "$HOME/.local/state"
one="#111111 #222222 #333333 #444444 #555555"; two="#666666 #777777 #888888 #999999 #aaaaaa"    # bg surface fg muted accent
# stand-ins, so the test needs no themes and reloads no real terminal
printf '#!/bin/sh\nfor a; do last=$a; done; [ "$last" = Broken ] && exit 1; echo "background $last"\n' > "$tmp/bin/kitten"
cp "$tmp/bin/kitten" "$tmp/bin/kitty"; printf '#!/bin/sh\necho "$@" >> "%s/reloads"\n' "$tmp" > "$tmp/bin/pkill"; cp "$tmp/bin/pkill" "$tmp/bin/hyprctl"; chmod +x "$tmp"/bin/*
echo 'include mine.conf' > "$k/kitty.conf"; echo 'theme = mine' > "$g/config"; echo '?import "island-theme.rasi"' > "$r/config.rasi"
fail=0; check() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fail=1; fi; }
themed() { grep -qx "background $1" "$k/dark-theme.auto.conf" && grep -qx "background $1" "$k/light-theme.auto.conf" && grep -qx "background $1" "$k/no-preference-theme.auto.conf"; } 2>/dev/null
readable() { rofi -config "$r/config.rasi" -dump-theme > "$tmp/look" 2>&1; grep -q "rgba ( 17, 17, 17, 100 % )" "$tmp/look" && grep -q "fullscreen: true" "$tmp/look" && ! grep -q WARNING "$tmp/look"; }

"$here/apply-theme.sh" Nord "Nord Ghost" $one 2>/dev/null
check "picking a theme reaches kitty"               'themed Nord'
check "picking a theme reaches ghostty"             'grep -qx "theme = Nord Ghost" "$g/island-theme"'
check "picking a theme reaches rofi"                'grep -q "bg: #111111; glass: #111111f0; surface: #222222; fg: #333333; muted: #444444; accent: #555555; here: #55555533; edge: #33333317;" "$r/island-theme.rasi"'
if command -v rofi >/dev/null; then check "rofi can read the look and the colors" readable; fi
check "picking a theme reaches the bar"             'grep -qx "{ \"bg\": \"#111111\", \"surface\": \"#222222\", \"fg\": \"#333333\", \"muted\": \"#444444\", \"accent\": \"#555555\" }" "$q.json"'
check "picking a theme reaches the window borders"  'grep -q "active_border = \"rgb(555555)\", inactive_border = \"rgba(33333317)\"" "$q.lua" && grep -qF "eval $(cat "$q.lua")" "$tmp/reloads"'
check "picking a theme reaches the lock screen"     '[ "$(cat "$q.conf")" = "\$accent = rgb(555555)
\$bg = rgb(111111)
\$fg = rgb(333333)
\$clock = rgb(333333)" ]'
check "rofi has the shape of the island"            'grep -qx "@theme \"$here/rofi.rasi\"" "$r/island-theme.rasi"'
"$here/apply-theme.sh" --bar Nord Nord $two 2>/dev/null
check "picked in the bar, rofi keeps the bar's"     '! grep -q "@theme" "$r/island-theme.rasi" && grep -q "bg: #666666;.*accent: #aaaaaa" "$r/island-theme.rasi" && themed Nord'
if command -v rofi >/dev/null; then check "and can still read the colors" 'rofi -config "$r/config.rasi" -dump-theme > "$tmp/look" 2>&1 && grep -qi "accent:.*170, 170, 170" "$tmp/look"'; fi
"$here/apply-theme.sh" Gruvbox Gruvbox $two 2>/dev/null
check "picking another one replaces it"             'themed Gruvbox && grep -q "bg: #666666" "$r/island-theme.rasi"'
"$here/apply-theme.sh" Broken Gruvbox $two 2>/dev/null
check "an unknown kitty theme keeps the last one"   'themed Gruvbox'
echo "# Written by the dynamic island, which deletes it when you switch to another shell." > "$k/dark-theme.auto.conf"
"$here/apply-theme.sh" Nord Nord $one 2>/dev/null
check "files of an older version are still ours"    'themed Nord'
"$here/apply-theme.sh" off 2>/dev/null
check "off gives kitty back"                        '[ "$(ls "$k")" = kitty.conf ]'
check "off gives ghostty back"                      '[ "$(ls "$g")" = config ]'
check "off gives rofi back"                         '[ "$(ls "$r")" = config.rasi ]'
check "off gives the bar and the borders back"      '[ ! -e "$q.json" ] && [ ! -e "$q.lua" ] && grep -q "reload config-only" "$tmp/reloads"'
check "off leaves the lock screen a file to read"   '[ -e "$q.conf" ] && [ ! -s "$q.conf" ]'
check "both terminals were told to reload"          'grep -q "USR1 -x kitty" "$tmp/reloads" && grep -q "USR2 -x ghostty" "$tmp/reloads"'
check "your own configs were never edited"          '[ "$(cat "$k/kitty.conf" "$g/config" "$r/config.rasi")" = "include mine.conf
theme = mine
?import \"island-theme.rasi\"" ]'
echo 'background mine' > "$k/dark-theme.auto.conf"
"$here/apply-theme.sh" Nord Nord $one 2>/dev/null; "$here/apply-theme.sh" off 2>/dev/null
check "an auto theme you made yourself is not touched" 'grep -qx "background mine" "$k/dark-theme.auto.conf"'
exit $fail
