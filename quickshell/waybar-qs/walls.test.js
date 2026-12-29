// Self-check for walls.js: node walls.test.js
const fs = require("fs"), path = require("path"), assert = require("assert");
const src = fs.readFileSync(path.join(__dirname, "walls.js"), "utf8").replace(".pragma library", "");
const { choose } = new Function(src + "; return { choose };")();

const dir = "/w/Nord", paths = ["/w/Nord/1.jpg", "/w/Nord/2.jpg", "/w/Nord/3.jpg"];
assert.equal(choose(paths, dir, "/w/Nord/2.jpg", "", false), "/w/Nord/2.jpg", "your pick");
assert.equal(choose(paths, dir, "/w/Nord/2.jpg", "/w/Nord/3.jpg", false), "/w/Nord/2.jpg", "your pick, not what is on the screen");
assert.equal(choose(paths, dir, "", "", false), "/w/Nord/1.jpg", "nothing picked: the first one");
assert.equal(choose(paths, dir, "/w/Nord/gone.jpg", "", false), "/w/Nord/1.jpg", "the pick was deleted: the first one");
assert.equal(choose(paths, dir, "", "/w/Nord/3.jpg", true), "/w/Nord/3.jpg", "a random one stays, whatever else changes");
assert.ok(paths.includes(choose(paths, dir, "", "", true)), "a random one is one of them");
assert.equal(choose([], dir, "/w/Nord/2.jpg", "/w/Dracula/1.jpg", false), "", "an empty folder: none");
assert.equal(choose(["/w/Dracula/1.jpg"], dir, "", "/w/Dracula/1.jpg", false), null, "still the last theme's files: wait");
console.log("walls.js: all checks passed");
