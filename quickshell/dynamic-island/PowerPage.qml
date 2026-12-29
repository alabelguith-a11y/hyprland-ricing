import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts

// Battery, power profile, and whether the computer locks and sleeps by itself.
SubPage {
    id: page
    title: "Power"
    readonly property var bat: UPower.displayDevice
    readonly property bool charging: bat.state === UPowerDeviceState.Charging
    property bool idles: false   // hypridle runs

    function time(s) { const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60); return (h ? h + " h " : "") + m + " min" }

    Process { id: check; command: ["pgrep", "-x", "hypridle"]; onExited: code => page.idles = code === 0 }
    Timer { id: watch; interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: check.running = true }

    Level { visible: page.bat.isLaptopBattery; Layout.fillWidth: true; enabled: false; value: page.bat.percentage; icon: page.charging ? "battery_charging_full" : "battery_full" }
    T {
        visible: page.bat.isLaptopBattery && text !== ""
        text: page.charging ? "Charging" + (page.bat.timeToFull > 0 ? ", full in " + page.time(page.bat.timeToFull) : "") : page.bat.state === UPowerDeviceState.FullyCharged ? "Fully charged"
            : page.bat.timeToEmpty > 0 ? page.time(page.bat.timeToEmpty) + " left" : ""
        color: Theme.muted; tabular: true; Layout.leftMargin: 14
    }
    Choice {
        Layout.fillWidth: true; Layout.topMargin: 4; Layout.bottomMargin: 4
        model: [["PowerSaver", "Power saver"], ["Balanced", "Balanced"]].concat(PowerProfiles.hasPerformanceProfile ? [["Performance", "Performance"]] : [])
        current: ({ [PowerProfile.PowerSaver]: "PowerSaver", [PowerProfile.Balanced]: "Balanced", [PowerProfile.Performance]: "Performance" })[PowerProfiles.profile]
        onPicked: key => PowerProfiles.profile = PowerProfile[key]
    }
    Line {
        icon: "lock_clock"; name: "Lock and sleep when idle"; end: "switch"; on: page.idles
        onClicked: { Quickshell.execDetached(on ? ["pkill", "-x", "hypridle"] : ["hypridle"]); page.idles = !page.idles; watch.restart() }
    }
}
