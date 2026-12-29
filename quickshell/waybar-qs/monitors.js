.pragma library
// Pure helpers for the display-layout control in SettingsWindow.qml.
// Input is the parsed output of `hyprctl monitors all -j`; output is Lua for `hyprctl eval`.
// Self-check: node monitors.test.js

// Name of the monitor `m` mirrors, or "" (hyprctl reports the source by id, older builds by name).
function mirrorSource(mons, m) {
    if (!m.mirrorOf || m.mirrorOf === "none") return "";
    const src = mons.find(o => String(o.id) === String(m.mirrorOf) || o.name === m.mirrorOf);
    return src ? src.name : String(m.mirrorOf);
}

// Layout in effect: "single" if any monitor is off, "mirror" if any mirrors, else "extend".
function currentMode(mons) {
    if (mons.some(m => m.disabled)) return "single";
    if (mons.some(m => mirrorSource(mons, m) !== "")) return "mirror";
    return "extend";
}

// Mode + scale of a monitor that is on and showing its own image.
// Scale capped at 1.2: Hyprland's "auto" gave a 1024x768 projector scale 2 (512x384 usable).
function specOf(m) {
    return { mode: m.width + "x" + m.height + "@" + m.refreshRate.toFixed(3), scale: Math.min(m.scale, 1.2) };
}

// Remember mode/scale of monitors that are on, so they come back the same after being switched off.
function updateSpecs(mons, specs) {
    const out = Object.assign({}, specs);
    for (const m of mons)
        if (!m.disabled && mirrorSource(mons, m) === "") out[m.name] = specOf(m);
    return out;
}

function monitorLua(fields) {
    // JSON string literals are valid Lua strings for plain ASCII output names
    const parts = Object.keys(fields).map(k => k + "=" + (typeof fields[k] === "string" ? JSON.stringify(fields[k]) : fields[k]));
    return "hl.monitor({" + parts.join(", ") + "})";
}

function enabledLua(name, spec, extra) {
    // mirror="" must be explicit: Hyprland merges rules, so a monitor that once mirrored keeps mirroring otherwise
    return monitorLua(Object.assign({ output: name, disabled: false, mode: spec.mode, scale: spec.scale, mirror: "" }, extra));
}

// enabledLua for a monitor that should show its own image. If it mirrors now (per `live`), switch it off first:
// Hyprland 0.57 doesn't re-advertise the wl_output of an unmirrored monitor, so bars/wallpaper never appear on it.
function ownImageLua(live, name, spec, extra) {
    const m = live.find(o => o.name === name);
    const on = enabledLua(name, spec, extra);
    return m && !m.disabled && mirrorSource(live, m) !== "" ? monitorLua({ output: name, disabled: true }) + "; " + on : on;
}

// Lua that puts every monitor into `mode` ("extend" | "mirror" | "single") around `main`.
// specs: remembered { name: {mode, scale} }; side: "left" | "right" (extend only).
function buildLua(mons, mode, main, specs, side) {
    const spec = n => specs[n] || { mode: "preferred", scale: 1 };
    const out = [ownImageLua(mons, main, spec(main), { position: "0x0" })];
    for (const m of mons) {
        if (m.name === main) continue;
        if (mode === "single") out.push(monitorLua({ output: m.name, disabled: true }));
        else if (mode === "mirror") out.push(enabledLua(m.name, spec(m.name), { mirror: main }));
        else out.push(ownImageLua(mons, m.name, spec(m.name), { position: side === "left" ? "auto-left" : "auto-right" }));
    }
    return out.join("; ");
}

// Lua that restores exactly the layout of a `hyprctl monitors all -j` snapshot (used to revert).
// live: the current monitors, to know which ones mirror now.
function restoreLua(mons, specs, live) {
    return mons.map(m => {
        if (m.disabled) return monitorLua({ output: m.name, disabled: true });
        const src = mirrorSource(mons, m);
        if (src !== "") return enabledLua(m.name, specs[m.name] || specOf(m), { mirror: src });
        return ownImageLua(live || [], m.name, specOf(m), { position: m.x + "x" + m.y });
    }).join("; ");
}

// Lua that switches every monitor back on side by side, or "" if at least one is already on.
// Safety net for when the only enabled display is unplugged.
function rescueLua(mons, specs) {
    if (mons.length === 0 || mons.some(m => !m.disabled)) return "";
    return buildLua(mons, "extend", mons[0].name, specs, "right");
}

// ---------------- workspaces per monitor ----------------
// map: { "1": "eDP-1", "6": "HDMI-A-1", ... } saved by the settings window.

// Monitors that show their own image (on and not mirroring), main first.
function activeOutputs(mons, main) {
    const on = mons.filter(m => !m.disabled && mirrorSource(mons, m) === "").map(m => m.name);
    return on.includes(main) ? [main].concat(on.filter(n => n !== main)) : on;
}

// Workspaces 1..total split into consecutive blocks, one per output (first output gets the remainder).
function splitEvenly(outputs, total) {
    const map = {};
    if (outputs.length === 0) return map;
    const per = Math.floor(total / outputs.length);
    let id = 1;
    outputs.forEach((o, i) => {
        const n = per + (i === 0 ? total - per * outputs.length : 0);
        for (let k = 0; k < n; k++) map[String(id++)] = o;
    });
    return map;
}

function allOn(output, total) {
    const map = {};
    for (let id = 1; id <= total; id++) map[String(id)] = output;
    return map;
}

// Lua for `hyprctl eval`: a rule per assigned workspace (so keybinds open it on its monitor) plus
// moving workspaces that already exist on the wrong monitor. Assignments to absent outputs are skipped.
// workspaces: parsed `hyprctl workspaces -j` ({ id, monitor }).
function workspaceLua(map, outputs, workspaces) {
    const out = [];
    for (const ws of Object.keys(map)) {
        const mon = map[ws];
        if (!outputs.includes(mon)) continue;
        out.push("hl.workspace_rule({workspace=" + JSON.stringify(ws) + ", monitor=" + JSON.stringify(mon) + "})");
        const live = workspaces.find(w => String(w.id) === ws);
        if (live && live.monitor !== mon)
            out.push("hl.dispatch(hl.dsp.workspace.move({workspace=" + JSON.stringify(ws) + ", monitor=" + JSON.stringify(mon) + "}))");
    }
    return out.join("; ");
}

// Workspace ids the bar on `output` shows: those assigned to it, those assigned to an absent output
// (they land on `fallback`), and any other workspace currently living there. Sorted.
function barWorkspaces(map, output, outputs, workspaces, total, fallback) {
    const owner = id => {
        const m = map[String(id)];
        return m && outputs.includes(m) ? m : (outputs.includes(fallback) ? fallback : outputs[0]);
    };
    const ids = new Set();
    for (let id = 1; id <= total; id++) if (owner(id) === output) ids.add(id);
    for (const w of workspaces) if (w.id > 0 && w.monitor === output) ids.add(w.id);
    return Array.from(ids).sort((a, b) => a - b);
}
