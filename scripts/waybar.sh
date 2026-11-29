#!/bin/sh
# Waybar custom module for Claude Panel: prints the panel's state (written by ClaudeExperience.qml),
# or "off" when the panel is closed or its daemon is not running (a stale file after a crash counts as off).
ROOT="$(cd "$(dirname "$(realpath "$0")")/.." && pwd)"
f="${CLAUDE_PANEL_RUN:-${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/claude-panel}/waybar.json"
if [ -s "$f" ] && pgrep -f "$ROOT/qml/shell.qml" >/dev/null; then
    cat "$f"
else
    printf '%s\n' '{"text":"off","alt":"off","class":"off","tooltip":"Claude Panel fechado\nClique para abrir"}'
fi
