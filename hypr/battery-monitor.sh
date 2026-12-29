#!/usr/bin/env bash
# battery-monitor.sh
# - Warns when battery < 20% and not charging, and once more at 10%
# - Switches power profile from "performance" to "balanced" when battery < 15% and not charging
#
# Requires: libnotify (notify-send), glib2 (gdbus), power-profiles-daemon (powerprofilesctl)

LOW_THRESHOLD=20
CRITICAL_THRESHOLD=15
LAST_THRESHOLD=10
INTERVAL=${INTERVAL:-60}   # seconds between checks
SUPPLY=${SUPPLY:-/sys/class/power_supply}

# Find the first battery device
BAT=$(find "$SUPPLY" -maxdepth 1 -name 'BAT*' | head -n1)

if [[ -z "$BAT" ]]; then
    echo "No battery found." >&2
    exit 1
fi

low_notified=0
last_notified=0
profile_notified=0

# Urgent, so the island keeps it until you plug in or dismiss it. The last warning takes the place of the first.
warn() { id=$(notify-send -a Battery -u critical -i battery-caution -p ${id:+-r "$id"} "$1" "Battery at ${capacity}%. $2"); }

# At login this starts before the shell. A message sent that early is lost, or starts mako, which then keeps the job.
gdbus wait --session --timeout 30 org.freedesktop.Notifications

while true; do
    capacity=$(<"$BAT/capacity")
    status=$(<"$BAT/status")   # Charging, Discharging, Full, Not charging

    if [[ "$status" == "Discharging" ]]; then

        # Low battery notifications (each only once per discharge cycle)
        if (( capacity <= LAST_THRESHOLD )); then
            (( last_notified )) || warn "Battery almost empty" "Plug in the charger now, or the laptop switches off."
            last_notified=1
            low_notified=1
        elif (( capacity < LOW_THRESHOLD )) && (( low_notified == 0 )); then
            warn "Battery low" "Please plug in the charger."
            low_notified=1
        fi

        # Switch from performance to balanced below 15%
        if (( capacity < CRITICAL_THRESHOLD )); then
            current=$(powerprofilesctl get 2>/dev/null)
            if [[ "$current" == "performance" ]]; then
                powerprofilesctl set balanced
                if (( profile_notified == 0 )); then
                    notify-send -u normal -i battery-low \
                        "Power profile changed" "Battery at ${capacity}%. Switched from performance to balanced."
                    profile_notified=1
                fi
            fi
        fi

    else
        # Charging or full: reset flags so notifications work next time
        low_notified=0
        last_notified=0
        profile_notified=0
    fi

    # Reset the flags if battery recovered above threshold while still discharging
    (( capacity >= LOW_THRESHOLD )) && low_notified=0
    (( capacity > LAST_THRESHOLD )) && last_notified=0
    (( capacity >= CRITICAL_THRESHOLD )) && profile_notified=0

    sleep "$INTERVAL"
done
