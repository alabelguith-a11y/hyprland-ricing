import Qt.labs.folderlistmodel

// The images in one theme's folder, and the one that theme shows: your pick while it exists, else the first.
FolderListModel {
    property string dir
    property string pick
    readonly property string current: {
        const first = status === FolderListModel.Ready && count > 0 ? get(0, "filePath") : ""
        if (!first.startsWith(dir + "/")) return pick   // still reading: right after a switch the old folder's files are listed
        return indexOf(Theme.url(pick)) >= 0 ? pick : first
    }
    function other() { return get((indexOf(Theme.url(current)) + 1 + Math.floor(Math.random() * (count - 1))) % count, "filePath") }   // any but the current one
    folder: "file://" + dir
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.bmp"]
    caseSensitive: false
    showDirs: false
}
