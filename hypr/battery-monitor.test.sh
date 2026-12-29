#!/bin/sh
# Checks battery-monitor.sh with a made-up battery: ./battery-monitor.test.sh
here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d); export tmp PATH="$tmp/bin:$PATH" SUPPLY="$tmp/ps" INTERVAL=0.05
trap 'kill $pid 2>/dev/null; rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$SUPPLY/BAT0"
# stand-ins: every message is written down and gets the number 7, and the shell is up once a file is there
printf '#!/bin/sh\nuntil [ -e "$tmp/shell" ]; do sleep 0.02; done\n' > "$tmp/bin/gdbus"
printf '#!/bin/sh\necho "$*" >> "$tmp/said"; echo 7\n' > "$tmp/bin/notify-send"
printf '#!/bin/sh\n[ "$1" = get ] && echo "${profile:-balanced}" || echo "$*" >> "$tmp/profile"\n' > "$tmp/bin/powerprofilesctl"; chmod +x "$tmp"/bin/*
fail=0; check() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: got '$2'"; fail=1; fi; }
battery() { : > "$tmp/said"; echo "$1" > "$SUPPLY/BAT0/capacity"; echo "$2" > "$SUPPLY/BAT0/status"; sleep 0.4; said=$(cat "$tmp/said"); }
low="-a Battery -u critical -i battery-caution -p Battery low Battery at 19%. Please plug in the charger."
last="Battery almost empty Battery at"

battery 19 Discharging; "$here/battery-monitor.sh" & pid=$!
battery 19 Discharging; check "at login it waits for the shell"            "$said" ""
battery 20 Discharging; touch "$tmp/shell"
battery 20 Discharging; check "20% is still fine"                          "$said" ""
battery 19 Discharging; check "below that it warns, once"                  "$said" "$low"
battery 11 Discharging; check "then it keeps quiet"                        "$said" ""
battery 10 Discharging; check "at 10% it warns again, in the same place"   "$said" "-a Battery -u critical -i battery-caution -p -r 7 $last 10%. Plug in the charger now, or the laptop switches off."
battery 9 Discharging;  check "and keeps quiet again"                      "$said" ""
battery 9 Charging;     check "plugged in, it says nothing"                "$said" ""
battery 9 Discharging;  check "unplugged too early, one warning, not two"  "$(echo "$said" | grep -c "$last 9%") of $(echo "$said" | grep -c .)" "1 of 1"
exit $fail
