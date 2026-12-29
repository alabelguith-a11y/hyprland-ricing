// Self-check for monitors.js:  node monitors.test.js
const fs = require("fs");
const assert = require("assert");
const src = fs.readFileSync(__dirname + "/monitors.js", "utf8").replace(".pragma library", "");
const M = new Function(src + "; return { mirrorSource, currentMode, specOf, updateSpecs, buildLua, restoreLua, rescueLua, activeOutputs, splitEvenly, allOn, workspaceLua, barWorkspaces };")();

const edp = { id: 0, name: "eDP-1", width: 1920, height: 1080, refreshRate: 120.035, scale: 1.2, x: 0, y: 0, disabled: false, mirrorOf: "none" };
const hdmi = { id: 1, name: "HDMI-A-1", width: 2560, height: 1440, refreshRate: 59.951, scale: 1, x: 1600, y: 0, disabled: false, mirrorOf: "none" };
const specs = M.updateSpecs([edp, hdmi], {});

// modes are detected from hyprctl state, mirror source given by id or by name
assert.strictEqual(M.currentMode([edp, hdmi]), "extend");
assert.strictEqual(M.currentMode([edp, { ...hdmi, mirrorOf: "0" }]), "mirror");
assert.strictEqual(M.mirrorSource([edp, hdmi], { ...hdmi, mirrorOf: "eDP-1" }), "eDP-1");
assert.strictEqual(M.currentMode([edp, { ...hdmi, disabled: true }]), "single");

// specs keep the real mode/scale; disabled and mirroring monitors don't overwrite them
assert.deepStrictEqual(specs["eDP-1"], { mode: "1920x1080@120.035", scale: 1.2 });
assert.deepStrictEqual(M.updateSpecs([edp, { ...hdmi, disabled: true, width: 0 }], specs)["HDMI-A-1"], specs["HDMI-A-1"]);

assert.strictEqual(M.buildLua([edp, hdmi], "extend", "eDP-1", specs, "right"),
    'hl.monitor({output="eDP-1", disabled=false, mode="1920x1080@120.035", scale=1.2, mirror="", position="0x0"}); ' +
    'hl.monitor({output="HDMI-A-1", disabled=false, mode="2560x1440@59.951", scale=1, mirror="", position="auto-right"})');
assert.ok(M.buildLua([edp, hdmi], "extend", "eDP-1", specs, "left").includes('position="auto-left"'));
assert.ok(M.buildLua([edp, hdmi], "mirror", "eDP-1", specs).includes('output="HDMI-A-1", disabled=false, mode="2560x1440@59.951", scale=1, mirror="eDP-1"'));
// "only main" keeps the main display on and switches the other off; works with the external as main too
assert.strictEqual(M.buildLua([edp, hdmi], "single", "HDMI-A-1", specs),
    'hl.monitor({output="HDMI-A-1", disabled=false, mode="2560x1440@59.951", scale=1, mirror="", position="0x0"}); ' +
    'hl.monitor({output="eDP-1", disabled=true})');
// unknown monitor: preferred mode at scale 1 (never Hyprland's "auto" scale)
assert.ok(M.buildLua([edp, { ...hdmi, name: "DP-2" }], "extend", "eDP-1", specs).includes('output="DP-2", disabled=false, mode="preferred", scale=1'));
// a projector Hyprland put at scale 2 is remembered at 1.2 at most
assert.strictEqual(M.specOf({ ...hdmi, width: 1024, height: 768, scale: 2 }).scale, 1.2);

// revert restores positions, mirrors and disabled outputs
assert.strictEqual(M.restoreLua([edp, hdmi], specs),
    'hl.monitor({output="eDP-1", disabled=false, mode="1920x1080@120.035", scale=1.2, mirror="", position="0x0"}); ' +
    'hl.monitor({output="HDMI-A-1", disabled=false, mode="2560x1440@59.951", scale=1, mirror="", position="1600x0"})');
assert.ok(M.restoreLua([edp, { ...hdmi, mirrorOf: "0" }], specs).includes('mirror="eDP-1"'));
assert.ok(M.restoreLua([{ ...edp, disabled: true }, hdmi], specs).startsWith('hl.monitor({output="eDP-1", disabled=true})'));

// rescue only when nothing is on
assert.strictEqual(M.rescueLua([edp, { ...hdmi, disabled: true }], specs), "");
assert.ok(M.rescueLua([{ ...edp, disabled: true }], specs).includes('output="eDP-1", disabled=false'));
assert.strictEqual(M.rescueLua([], specs), "");

// ---- workspaces per monitor ----
// outputs: main first, disabled and mirroring monitors left out
assert.deepStrictEqual(M.activeOutputs([edp, hdmi], "HDMI-A-1"), ["HDMI-A-1", "eDP-1"]);
assert.deepStrictEqual(M.activeOutputs([edp, { ...hdmi, mirrorOf: "0" }], "eDP-1"), ["eDP-1"]);
assert.deepStrictEqual(M.activeOutputs([{ ...edp, disabled: true }, hdmi], "eDP-1"), ["HDMI-A-1"]);

const split = M.splitEvenly(["eDP-1", "HDMI-A-1"], 10);
assert.deepStrictEqual(Object.keys(split).filter(k => split[k] === "eDP-1"), ["1", "2", "3", "4", "5"]);
assert.deepStrictEqual(Object.keys(split).filter(k => split[k] === "HDMI-A-1"), ["6", "7", "8", "9", "10"]);
const three = M.splitEvenly(["a", "b", "c"], 10);   // remainder goes to the first (main) output
assert.deepStrictEqual(["a", "b", "c"].map(o => Object.values(three).filter(v => v === o).length), [4, 3, 3]);
assert.deepStrictEqual(M.splitEvenly([], 10), {});
assert.strictEqual(Object.values(M.allOn("eDP-1", 10)).length, 10);

// rules for every assignment on a connected output; move only workspaces on the wrong monitor
const live = [{ id: 1, monitor: "eDP-1" }, { id: 6, monitor: "eDP-1" }];
assert.strictEqual(M.workspaceLua({ "1": "eDP-1", "6": "HDMI-A-1" }, ["eDP-1", "HDMI-A-1"], live),
    'hl.workspace_rule({workspace="1", monitor="eDP-1"}); ' +
    'hl.workspace_rule({workspace="6", monitor="HDMI-A-1"}); ' +
    'hl.dispatch(hl.dsp.workspace.move({workspace="6", monitor="HDMI-A-1"}))');
assert.strictEqual(M.workspaceLua({ "6": "HDMI-A-1" }, ["eDP-1"], live), "");   // HDMI unplugged: leave it alone

// bars: own block + live workspaces there; unplugged output's block falls back to main
assert.deepStrictEqual(M.barWorkspaces(split, "eDP-1", ["eDP-1", "HDMI-A-1"], [], 10, "eDP-1"), [1, 2, 3, 4, 5]);
assert.deepStrictEqual(M.barWorkspaces(split, "HDMI-A-1", ["eDP-1", "HDMI-A-1"], [{ id: 2, monitor: "HDMI-A-1" }], 10, "eDP-1"), [2, 6, 7, 8, 9, 10]);
assert.deepStrictEqual(M.barWorkspaces(split, "eDP-1", ["eDP-1"], [], 10, "eDP-1"), [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
assert.deepStrictEqual(M.barWorkspaces({}, "eDP-1", ["eDP-1"], [{ id: 12, monitor: "eDP-1" }, { id: -98, monitor: "eDP-1" }], 10, "eDP-1"),
    [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12]);   // extra workspaces show up, special ones (negative id) don't


// leaving mirror: the mirroring monitor is switched off first so Hyprland re-advertises it (0.57 bug)
const mirrored = [edp, { ...hdmi, mirrorOf: "0" }];
assert.ok(M.buildLua(mirrored, "extend", "eDP-1", specs, "right").includes('hl.monitor({output="HDMI-A-1", disabled=true}); hl.monitor({output="HDMI-A-1", disabled=false'));
assert.ok(!M.buildLua([edp, hdmi], "extend", "eDP-1", specs, "right").includes("disabled=true"));
assert.ok(M.restoreLua([edp, hdmi], specs, mirrored).includes('hl.monitor({output="HDMI-A-1", disabled=true}); '));
assert.ok(!M.restoreLua([edp, hdmi], specs).includes("disabled=true"));
console.log("monitors.js: all checks passed");
