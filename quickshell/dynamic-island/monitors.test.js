// Self-check for monitors.js:  node monitors.test.js
const fs = require("fs");
const assert = require("assert");
const src = fs.readFileSync(__dirname + "/monitors.js", "utf8").replace(".pragma library", "");
const M = new Function(src + "; return { mirrorSource, currentMode, specOf, updateSpecs, buildLua, restoreLua, rescueLua, activeOutputs, splitEvenly, allOn, workspaceLua, barWorkspaces, resolutions, scales, nearest, changed, savedRule };")();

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
// the scale you picked is remembered as it is, and undo brings it back
assert.strictEqual(M.specOf({ ...hdmi, scale: 1.5 }).scale, 1.5);
assert.ok(M.restoreLua([{ ...edp, scale: 1.5 }, hdmi], specs).includes('output="eDP-1", disabled=false, mode="1920x1080@120.035", scale=1.5'));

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

// ---- resolution, refresh rate, scale ----
const tv = { ...hdmi, width: 1920, height: 1080, refreshRate: 60, description: "SKYDATA S.P.A. TV Monitor",
    availableModes: ["1366x768@59.79Hz", "1920x1080@59.94Hz", "1920x1080@60.00Hz", "1920x1080@60.00Hz", "1280x720@60.00Hz"] };
// largest and fastest first, nothing twice; a monitor that lists nothing has nothing to choose
assert.deepStrictEqual(M.resolutions(tv), [{ width: 1920, height: 1080, rates: [60, 59.94] }, { width: 1366, height: 768, rates: [59.79] }, { width: 1280, height: 720, rates: [60] }]);
assert.deepStrictEqual(M.resolutions(edp), []);

// only scales that give whole pixels and leave room for the island, but always 1
assert.deepStrictEqual(M.scales(1920, 1080).map(s => Math.round(s * 100)), [100, 120, 125, 133, 150, 160, 167]);
assert.deepStrictEqual(M.scales(1366, 768), [1]);
assert.deepStrictEqual(M.scales(640, 480), [1]);
assert.strictEqual(M.nearest(M.scales(2560, 1440), 1.2), 1.25);

// a display that gets larger or smaller on the desktop moves what is to its right or below, and nothing else
const at = (mons, name) => { const m = mons.find(o => o.name === name); return [m.x, m.y]; };
assert.deepStrictEqual(at(M.changed([edp, hdmi], "eDP-1", { scale: 1 }), "HDMI-A-1"), [1920, 0]);
assert.deepStrictEqual(at(M.changed([edp, hdmi], "HDMI-A-1", { width: 1280, height: 720 }), "eDP-1"), [0, 0]);
assert.deepStrictEqual(at(M.changed([edp, { ...hdmi, x: 0, y: 900 }], "eDP-1", { scale: 1.5 }), "HDMI-A-1"), [0, 720]);
assert.deepStrictEqual(at(M.changed([{ ...edp, transform: 1 }, { ...hdmi, x: 900 }], "eDP-1", { scale: 1 }), "HDMI-A-1"), [1080, 0]);   // on its side
assert.strictEqual(edp.scale, 1.2);   // what undo goes back to is left alone

// ---- the rule in HyprMod's file ----
const gui = `-- Generated by HyprMod

-- Monitors
hl.monitor({
    output = "eDP-1",
    disabled = false,
    mode = "1920x1080@120.03Hz",
    position = "0x0",
    scale = 1.2,
    cm = "srgb",
})

-- Workspaces
hl.workspace_rule({
    workspace = "1",
    layout = "monocle",
})
`;
// a display that has a rule keeps everything else in it
assert.strictEqual(M.savedRule(gui, edp), gui);
assert.strictEqual(M.savedRule(gui, { ...edp, refreshRate: 60.008, scale: 4 / 3 }), gui.replace("@120.03Hz", "@60.01Hz").replace("scale = 1.2,", "scale = 1.333333,"));
// one that has none gets one, named by what it is and not by the port, and is found there again
const both = M.savedRule(gui, tv);
assert.strictEqual(both, gui.replace('    cm = "srgb",\n})\n', `    cm = "srgb",
})
hl.monitor({
    output = "desc:SKYDATA S.P.A. TV Monitor",
    disabled = false,
    mode = "1920x1080@60.00Hz",
    position = "auto",
    scale = 1,
})
`));
assert.strictEqual(M.savedRule(both, { ...tv, width: 1280, height: 720 }), both.replace("1920x1080@60.00Hz", "1280x720@60.00Hz"));
assert.strictEqual(M.savedRule(gui.replace("eDP-1", "HDMI-A-1"), tv), gui.replace("eDP-1", "HDMI-A-1").replace("@120.03Hz", "@60.00Hz").replace("scale = 1.2,", "scale = 1,"));
// the later of two rules is the one that counts; a rule without a scale gets one; a file without monitors too
assert.ok(M.savedRule(gui + gui, { ...edp, scale: 1.5 }).startsWith(gui));
assert.ok(M.savedRule('hl.monitor({\n    output = "eDP-1",\n    mode = "preferred"\n})\n', edp).includes('mode = "1920x1080@120.03Hz",\n    scale = 1.2,\n})'));
assert.ok(M.savedRule("-- Generated by HyprMod\n", edp).startsWith('-- Generated by HyprMod\n\n-- Monitors\nhl.monitor({\n    output = "eDP-1",'));
// HyprMod reads such a name only up to a comma, and so does this
assert.ok(M.savedRule(gui, { ...tv, description: 'Acme Co., Ltd. "X" 1' }).includes('output = "desc:Acme Co."'));
console.log("monitors.js: all checks passed");
