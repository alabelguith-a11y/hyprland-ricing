pragma Singleton

import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import QtQuick

// The notification daemon (fails quietly if another daemon owns the bus name).
Singleton {
    id: root
    readonly property var list: server.trackedNotifications.values.filter(n => !n.transient).reverse()   // newest first
    property bool dnd: false   // do not disturb: only what is urgent pops up, everything is still listed
    property var seen: []      // ids of what was listed when you last looked
    readonly property var urgent: list.find(n => n.urgency === NotificationUrgency.Critical && !seen.includes(n.id)) ?? null   // waits in the pill until you dismiss it or look at the list
    signal arrived(var n)
    signal brightness(real v)

    function see() { seen = list.map(n => n.id) }
    function clear() { for (const n of list) n.dismiss() }
    function open(n) { const a = n.actions.find(a => a.identifier === "default"); if (a) a.invoke(); else n.dismiss() }   // invoking closes it too

    // plugged in: a message that asked for the charger has its answer
    Connections { target: UPower; function onOnBatteryChanged() { if (!UPower.onBattery) for (const n of root.list) if ((n.image + n.appIcon).includes("battery-caution")) n.dismiss() } }

    NotificationServer {
        id: server
        bodySupported: true
        imageSupported: true
        actionsSupported: true
        onNotification: n => {
            // The volume/brightness keys and now-playing.sh report through notifications,
            // but the island already shows the volume and the track, and draws brightness as a gauge.
            if (n.appName === "VolumeOSD" || n.appName === "NowPlaying") return
            if (n.appName === "BrightnessOSD") { root.brightness(parseInt(n.body) / 100); return }
            for (const old of server.trackedNotifications.values.slice()) if (old.transient && old !== n) old.expire()
            n.tracked = true
            root.seen = root.seen.filter(id => id !== n.id)   // it may replace an older one
            if (!root.dnd || n.urgency === NotificationUrgency.Critical) root.arrived(n)
        }
    }
}
