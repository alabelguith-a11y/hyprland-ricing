import QtQuick

// The menu of an app in the background, in the look of the island.
SubPage {
    id: page
    title: island.nameOf(island.app)
    AppMenu { handle: page.island.app?.menu ?? null; onDone: page.island.expanded = false }
}
