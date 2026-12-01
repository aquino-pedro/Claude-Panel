# Claude Panel

A Wayland overlay panel for [Claude Code](https://docs.anthropic.com/en/docs/claude-code): real `claude` sessions in tabs and split columns, a sessions sidebar with groups, plan usage at a glance, light/dark themes that can follow your wallpaper, and a Waybar icon that shows what Claude is doing.

This is a fork of [lukpednoi/Claude-Panel](https://github.com/lukpednoi/Claude-Panel) (see [What this fork changes](#what-this-fork-changes)).

![Claude Panel: sessions sidebar, three open tabs and plan usage](docs/screenshots/main-dark.png)

<sub>Screenshots use made-up sessions.</sub>

## Highlights

- **Tabs and split columns** — open as many Claude sessions as you like, side by side in VS Code-style editor groups. Every tab is a real `claude` running in its own terminal.
- **Sessions sidebar** — every conversation of every folder, your open tabs on top, your own groups (rename, reorder, right-click to move sessions), one click to resume.
- **Usage at a glance** — the 5-hour session and weekly limits, context window and Claude's task checklist for the active tab.
- **Waybar icon** — Clawd tells you whether Claude is working, waiting for you, or done, across all tabs.
- **Themes** — dark, light, and an option to follow your wallpaper's colors through [matugen](https://github.com/InioX/matugen). Claude's own screen switches theme too.
- **Starts empty** — no `claude` process runs until you open a session.

| Split columns | Light theme |
|---|---|
| ![Two editor groups side by side](docs/screenshots/split.png) | ![The panel in the light theme](docs/screenshots/light.png) |

| Session groups | Waybar module states |
|---|---|
| ![Right-click menu on a session: add to group](docs/screenshots/context-menu.png) | ![Clawd icon: panel closed, idle, open, working, done, needs you](docs/screenshots/waybar-states.png) |

## Requirements

- [`quickshell`](https://quickshell.outfoxxed.me/) (Qt 6) on a compositor with `wlr-layer-shell` (Hyprland, Niri, Sway, River, Wayfire, Labwc, KDE Plasma Wayland; not GNOME)
- [`claude`](https://docs.anthropic.com/en/docs/claude-code), signed in (or sign in from the panel)
- `qmltermwidget` (Qt 6 build) for the terminals
- `python3`
- Optional: `waybar` (status icon), `matugen` (wallpaper colors), `pipewire-utils` (`pw-play`, sound effects), `notify-send`
- Fonts (optional, fall back gracefully): JetBrainsMono Nerd Font, Google Sans

Arch:

```bash
sudo pacman -S quickshell qmltermwidget python pipewire
```

Fedora: install `quickshell` from the `errornointernet/quickshell` COPR and build a Qt 6 `qmltermwidget` (see the upstream README).

## Install

```bash
git clone https://github.com/aquino-pedro/Claude-Panel.git ~/.local/share/claude-panel
chmod +x ~/.local/share/claude-panel/bin/claude-panel ~/.local/share/claude-panel/scripts/*.sh ~/.local/share/claude-panel/scripts/bridge.py
ln -sf ~/.local/share/claude-panel/bin/claude-panel ~/.local/bin/claude-panel
```

```bash
claude-panel            # open, hide, or bring the panel to the focused monitor
claude-panel daemon     # start it hidden (for autostart)
claude-panel stop       # end every session and quit
claude-panel update     # pull the latest version
```

Bind `claude-panel toggle` to a key in your compositor, for example Hyprland:

```ini
bind = SUPER SHIFT, C, exec, ~/.local/share/claude-panel/bin/claude-panel toggle
```

The panel opens on the monitor that has the focus and below your bar.

## Waybar module

Add the module from [`extras/waybar/config.jsonc`](extras/waybar/config.jsonc) to your Waybar config and the rules from [`extras/waybar/style.css`](extras/waybar/style.css) to your `style.css` (replace `/home/YOU`). Clicking it opens or hides the panel.

| State | Meaning |
|---|---|
| gray | the panel is closed (click to open) |
| idle | no tab is busy |
| underline | the panel is open |
| walking, pulsing background | Claude is working in some tab |
| green | a tab finished and you have not looked at it yet |
| blinking red | Claude is waiting for you (permission or question) |

The tooltip lists every tab and what it is doing.

## Themes and matugen

**Settings › Appearance** has **Dark / Light** and **Follow wallpaper colors (matugen)**. With matugen on, the panel uses the light or dark palette of your wallpaper and updates live when it changes.

To enable it, copy the templates in [`extras/matugen`](extras/matugen) to `~/.config/matugen/templates/` and append [`extras/matugen/config.toml`](extras/matugen/config.toml) to your matugen config. The same templates recolor the Waybar icon (point the CSS at `~/.cache/claude-panel/waybar/`).

Each tab starts Claude in the panel's theme through its own `--settings`, so your other terminals keep theirs. Claude reads its theme only at start: when you switch between light and dark, idle tabs reopen in the new theme with `--resume` (busy ones once they finish). Only a draft you have not sent is lost.

## Using it

**Sessions sidebar**
- **Open** lists your tabs, each with its group and state. Then your groups, then **Ungrouped**.
- Right-click a session: resume, new group from it, add to a group, remove from its group. Right-click a group: new session in it, rename, move, delete.
- **Settings › Session groups**: manage groups, or **Import from VS Code** (read-only copy of the Claude Code extension's groups).
- **Settings › Favorite folders**: shown first in the **+** menu.
- **↻** in the sidebar header: the 5 sessions with the latest activity.

**Tabs and columns**
- **+** opens a session in a folder you pick; drag a tab to reorder it or move it to another column.
- Right-click a tab: **Split right**, **Join groups**, close tab / others / all.
- Middle click closes a tab.

**Bottom of the activity bar**: Settings, and **⏻** to stop the panel (asks first when tabs are open).

### Keys

| Key | Action |
|---|---|
| `Ctrl+T` | new session in your home folder |
| `Ctrl+W` | close the tab |
| `Ctrl+PgUp` / `Ctrl+PgDn` | previous / next tab of the column |
| `Ctrl+\` | split the tab to the right |
| `Ctrl+B` | collapse / expand the left sidebar |
| `Shift+Enter` | new line in the prompt |
| `Ctrl+Backspace` | delete the previous word |

The panel takes these keys before Claude does, so inside the panel Claude's own `Ctrl+B` (background a task), `Ctrl+T` (task list; the right sidebar shows it) and `Ctrl+W` (delete word; use `Ctrl+Backspace`) are not available.

## Configuration

Environment variables:
- `CLAUDE_PANEL_CWD` — default folder for new sessions (default: `$HOME`)
- `CLAUDE_PANEL_RUN` — runtime folder for hook/status files (default: `$XDG_RUNTIME_DIR/claude-panel`)
- `CLAUDE_PANEL_MUTE=1` / `CLAUDE_PANEL_VOLUME=0.8` — sound effects

Files:
- `~/.local/state/claude-panel/prefs.json` — pinned commands, pane toggles, favorite folders, session groups
- `~/.local/state/claude-panel/theme.json` — theme
- `~/.cache/claude-panel/rate-limits.json` — last known plan usage (account-wide, shared by every tab)

Notes:
- The launch animation starts from a fixed point under the Waybar icon (`startX` in `qml/ClaudeWelcomeOverlay.qml`); move it if your bar layout differs.
- Code changes apply on `claude-panel restart` (live reload is off so edits never restart running sessions).

## Recompiling the shader (optional)

```bash
/usr/lib/qt6/bin/qsb --qt6 -o assets/shaders/claude_box_wipe.frag.qsb assets/shaders/claude_box_wipe.frag
```

## What this fork changes

Compared with upstream [`cc033b2`](https://github.com/lukpednoi/Claude-Panel/commit/cc033b2) (modified by aquino-pedro, November–December 2026; details in the commit history):

- The corner dome became a Waybar module; the panel follows the focused monitor, sizes itself to the screen and stays below the bar.
- Multiple sessions in tabs and VS Code-style editor groups, with an empty start screen.
- Sessions sidebar: open tabs, session groups (with VS Code import), favorite folders, recent sessions.
- Usage panel shaped like the VS Code extension's, shared across tabs.
- Theme system (dark, light, matugen), terminal theme per session.
- Keyboard shortcuts, collapsible sidebars, stop button, hover hints.

## Credits & License

Claude Panel was created by **lukpednoi**, extracted from [Anserin](https://github.com/lukpednoi/Anserin). This fork is modified by **aquino-pedro**.
Licensed under the **GNU Affero General Public License v3.0** — see [LICENSE.md](LICENSE.md).

Claude and Claude Code are products of Anthropic. This project is not affiliated with Anthropic.
