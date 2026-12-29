.pragma library
// Pure helpers for Displays.qml. Began as a copy of the bar's monitors.js, so the island also works without the bar.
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
function specOf(m) {
    return { mode: m.width + "x" + m.height + "@" + m.refreshRate.toFixed(3), scale: m.scale };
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

// ---------------- resolution, refresh rate, scale ----------------

// What a monitor says it can show: [{ width, height, rates }], largest and fastest first.
function resolutions(m) {
    const out = [];
    for (const mode of m.availableModes || []) {   // "1920x1080@59.94Hz"
        const [width, height, rate] = mode.split(/[x@]/).map(parseFloat);
        let r = out.find(o => o.width === width && o.height === height);
        if (!r) out.push(r = { width, height, rates: [] });
        if (!r.rates.includes(rate)) r.rates.push(rate);
    }
    out.forEach(r => r.rates.sort((a, b) => b - a));
    return out.sort((a, b) => b.width * b.height - a.width * a.height);
}

// Scales for a mode: Hyprland only takes steps of 1/120 that come out at whole pixels, and the island's own window needs 640 of them.
function scales(width, height) {
    const out = [];
    for (let n = 120; n === 120 || Math.min(width, height) * 120 / n >= 640; n++)
        if (width * 120 % n === 0 && height * 120 % n === 0) out.push(n / 120);
    return out;
}

function nearest(list, x) { return list.reduce((a, b) => Math.abs(b - x) < Math.abs(a - x) ? b : a); }

// The snapshot with other values ({ width, height, refreshRate, scale }, or some of them) for one monitor.
// What stands to its right or below moves along, so no gap opens and nothing overlaps.
function changed(mons, name, to) {
    const room = m => {   // on the desktop
        const size = [m.width, m.height].map(px => Math.round(px / m.scale));
        return m.transform % 2 ? size.reverse() : size;
    };
    const was = mons.find(m => m.name === name), now = Object.assign({}, was, to);
    const [w, h] = room(was), [w2, h2] = room(now);
    return mons.map(m => m === was ? now : Object.assign({}, m, {
        x: m.x + (m.x >= was.x + w ? w2 - w : 0),
        y: m.y + (m.y >= was.y + h ? h2 - h : 0)
    }));
}

// HyprMod's hyprland-gui.lua with the mode and scale this monitor has now. Hyprland follows the last rule that fits a monitor, so that is the one to change.
function savedRule(text, m) {
    const quoted = s => JSON.stringify(s).slice(1, -1);
    const fits = o => o === m.name || (o.startsWith("desc:") && quoted(m.description || "").startsWith(o.slice(5).trim()));
    const fields = { mode: '"' + m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2) + 'Hz"', scale: +m.scale.toFixed(6) };
    const rules = /^hl\.monitor\(\{\n[^]*?^\}\)\n/gm;
    let rule, own, end = 0;
    while ((rule = rules.exec(text))) {
        end = rules.lastIndex;
        const output = /^ *output = "(.*)"/m.exec(rule[0]);
        if (output && fits(output[1])) own = rule;
    }
    if (!own) {
        // by what it is, not by the port it is in. HyprMod reads such a name only up to a comma
        const what = /^(eDP|LVDS|DSI)/.test(m.name) ? "" : quoted((m.description || "").split(",")[0].trim());
        const lines = ["hl.monitor({", 'output = "' + (what ? "desc:" + what : m.name) + '",', "disabled = false,", "mode = " + fields.mode + ",", 'position = "auto",', "scale = " + fields.scale + ","];
        return text.slice(0, end || text.length) + (end ? "" : "\n-- Monitors\n") + lines.join("\n    ") + "\n})\n" + text.slice(end || text.length);
    }
    let body = own[0];
    for (const key of ["mode", "scale"]) {
        const line = new RegExp("^( *)" + key + " = .*", "m");
        body = line.test(body) ? body.replace(line, "$1" + key + " = " + fields[key] + ",") : body.replace(/,?\n\}\)\n$/, ",\n    " + key + " = " + fields[key] + ",\n})\n");
    }
    return text.slice(0, own.index) + body + text.slice(own.index + own[0].length);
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
