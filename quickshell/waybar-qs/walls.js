.pragma library
// Which wallpaper to show. Self-check: node walls.test.js

// `paths` are the images in the folder `dir`. Your pick comes first, as long as it exists, then the one on the screen,
// then the first one, or a random one. null: wait, right after a switch the files of the last theme are still listed.
function choose(paths, dir, pick, shown, random) {
    if (paths.length > 0 && !paths[0].startsWith(dir + "/")) return null;
    if (paths.includes(pick)) return pick;
    if (paths.includes(shown)) return shown;
    return paths[random ? Math.floor(Math.random() * paths.length) : 0] ?? "";
}
