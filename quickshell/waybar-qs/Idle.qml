pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// hypridle state (autostarted from hyprland.conf); the shell only observes and toggles it.
Singleton {
    id: idle

    property bool active: true

    function toggle() {
        Quickshell.execDetached(active ? ["pkill", "-x", "hypridle"] : ["hypridle"]);
        recheck.restart();
    }

    Process {
        id: proc
        command: ["pgrep", "-x", "hypridle"]
        onExited: exitCode => idle.active = (exitCode === 0)
    }
    // quick re-check right after a toggle so the icon flips immediately
    Timer { id: recheck; interval: 300; onTriggered: proc.running = true }
    // also notices hypridle being started/stopped outside the shell
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: proc.running = true }
}
