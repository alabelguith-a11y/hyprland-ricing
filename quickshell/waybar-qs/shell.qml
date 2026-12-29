//@ pragma UseQApplication
import Quickshell

ShellRoot {
    Clipboard { id: clipboard }
    NotificationPopups {}
    Wallpaper { id: wallpaper }
    SettingsWindow { id: settings; wallpaper: wallpaper }
    Bar { clipboard: clipboard; settings: settings }
}
