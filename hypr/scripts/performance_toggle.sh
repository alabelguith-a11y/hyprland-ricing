#!/bin/bash

# Cycle platform profile: performance -> quiet -> balanced -> performance
# Shows ONE notification that gets replaced in place on every toggle.
# Requires: libnotify (notify-send)
# Optional: notify-send.py (pip install --user notify-send.py)

PROFILE_FILE="/sys/firmware/acpi/platform_profile"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
LOCK_FILE="$RUNTIME_DIR/performance-toggle.lock"
ID_FILE="$RUNTIME_DIR/performance-toggle-notif-id"
REPLACE_TAG="power-profile-panel"

# Serialize rapid keypresses so two runs can't both read the old profile
# or both create a fresh notification.
exec 9>"$LOCK_FILE"
flock -w 2 9 || exit 0

notify() {
    local heading="$1" body="$2"

    if command -v notify-send.py >/dev/null 2>&1; then
        notify-send.py "$heading" "$body" \
            --app-name PowerProfile \
            --hint boolean:transient:true \
            --replaces-process "$REPLACE_TAG"
        return
    fi

    # Plain notify-send: always capture the id (-p), reuse it (-r) when we
    # have one. If the old notification is gone, the server returns a new
    # id and we adopt it.
    local args=(-a PowerProfile -p -h boolean:transient:true)
    local prev_id=""
    [ -f "$ID_FILE" ] && prev_id="$(cat "$ID_FILE" 2>/dev/null)"
    [ -n "$prev_id" ] && args+=(-r "$prev_id")

    local new_id
    new_id=$(notify-send "${args[@]}" "$heading" "$body" 2>/dev/null)
    [ -n "$new_id" ] && echo "$new_id" > "$ID_FILE"
}

CURRENT=$(cat "$PROFILE_FILE")

case "$CURRENT" in
    performance) NEXT="quiet" ;;
    quiet)       NEXT="balanced" ;;
    *)           NEXT="performance" ;;
esac

echo "$NEXT" | sudo tee "$PROFILE_FILE" >/dev/null

# Report what the firmware actually accepted, not what we asked for.
ACTUAL=$(cat "$PROFILE_FILE")
notify "Power Profile" "Switched to ${ACTUAL^}"
