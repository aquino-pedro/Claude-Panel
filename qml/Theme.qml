pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The panel's colors. Every color in the QML is written as its value in the original dark design and goes
// through Theme.c("#…"):
// - dark, not following matugen: returned unchanged (the original design, exactly)
// - otherwise it is mapped by kind, keeping its alpha:
//     neutrals (backgrounds, text, white overlays) → the theme's ramp, from base0 (background) to base1 (text),
//       at the same place their lightness had in the dark design;
//     the orange accent, the greens and the reds → the theme's accent / success / danger, lighter or darker as
//       they were next to the design's base hue (flipped in light themes, where text needs darker tints).
// Light/dark and "follow matugen" are kept in ~/.local/state/claude-panel/theme.json; the matugen palettes come
// from the claude-panel matugen template (~/.cache/claude-panel/matugen.json) and follow wallpaper changes live.
Singleton {
    id: theme

    property string mode: "dark"              // "dark" | "light"
    property bool followMatugen: false
    readonly property bool light: mode === "light"
    property var matugen: null                // { dark: {base0, surface, base1, accent, danger}, light: {…} }
    readonly property bool matugenReady: matugen !== null && matugen.dark !== undefined && matugen.light !== undefined
    readonly property bool identity: !light && !(followMatugen && matugenReady)

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string prefsPath: home + "/.local/state/claude-panel/theme.json"
    readonly property string matugenPath: home + "/.cache/claude-panel/matugen.json"

    // the palette the mapping aims at
    readonly property var pal: {
        const m = followMatugen && matugenReady ? matugen[light ? "light" : "dark"] : null;
        if (m) return { base0: m.base0, base1: m.base1, accent: m.accent, danger: m.danger,
                        success: light ? "#2E7D46" : "#7DD18A" };
        return light
            ? { base0: "#FBF8F5", base1: "#1C1714", accent: "#C4562A", danger: "#C0392B", success: "#2E7D46" }
            : { base0: "#050403", base1: "#FFF8F0", accent: "#E2774A", danger: "#FF7A66", success: "#7DD18A" };
    }
    // a terminal's background and text, for a session started in a light or dark theme (Claude's own screen
    // follows that theme too: launch.sh passes it to claude): the matugen surface when following it
    function terminal(isLight) {
        const m = followMatugen && matugenReady ? matugen[isLight ? "light" : "dark"] : null;
        if (m) return { bg: m.surface, fg: m.base1 };
        return isLight ? { bg: "#FBF8F5", fg: "#1C1714" } : { bg: "#161412", fg: "#EFE6DC" };
    }

    // bindings that call c() depend on `version`, bumped (and the cache emptied) whenever the palette changes
    property int version: 0
    property var cache: ({})
    onPalChanged: { cache = ({}); version += 1; }
    onIdentityChanged: { cache = ({}); version += 1; }

    // the design's base hues: a mapped color keeps its lightness difference from these
    readonly property var designBase: ({ accent: 0.59, success: 0.65, danger: 0.70 })

    function c(lit) {
        const v = version;                  // the dependency (read even when cached)
        if (identity) return lit;
        const hit = cache[lit];
        if (hit !== undefined) return hit;
        const out = mapColor(lit);
        cache[lit] = out;
        return out;
    }

    function mapColor(lit) {
        const col = Qt.darker(lit, 1.0);
        const r = col.r, g = col.g, b = col.b, a = col.a;
        const max = Math.max(r, g, b), min = Math.min(r, g, b);
        const chroma = max - min, l = (max + min) / 2;
        if (chroma < 0.18) {
            // neutral: its place between the design's black and white, on the theme's ramp
            const p0 = Qt.darker(pal.base0, 1.0), p1 = Qt.darker(pal.base1, 1.0);
            return Qt.rgba(p0.r + (p1.r - p0.r) * l, p0.g + (p1.g - p0.g) * l, p0.b + (p1.b - p0.b) * l, a);
        }
        const hue = col.hslHue * 360;
        const fam = (hue >= 70 && hue <= 175) ? "success" : (hue < 8 || hue > 330) ? "danger" : "accent";
        const base = Qt.darker(pal[fam], 1.0);
        const delta = (l - designBase[fam]) * (light ? -1 : 1);
        return Qt.hsla(base.hslHue < 0 ? 0 : base.hslHue, base.hslSaturation,
                       Math.max(0.08, Math.min(0.96, base.hslLightness + delta)), a);
    }

    function setMode(m) { mode = m; save(); }
    function setFollowMatugen(on) { followMatugen = on; save(); }
    function save() {
        if (!prefsLoaded) return;
        prefsFile.setText(JSON.stringify({ mode: mode, followMatugen: followMatugen }, null, 2) + "\n");
    }

    property bool prefsLoaded: false
    FileView {
        id: prefsFile
        path: theme.prefsPath
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (d.mode === "light" || d.mode === "dark") theme.mode = d.mode;
                if (typeof d.followMatugen === "boolean") theme.followMatugen = d.followMatugen;
            } catch (e) {}
            theme.prefsLoaded = true;
        }
        onLoadFailed: theme.prefsLoaded = true
    }
    FileView {
        id: matugenFile
        path: theme.matugenPath
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { theme.matugen = JSON.parse(text()); } catch (e) {} }
        onLoadFailed: theme.matugen = null
    }
}
