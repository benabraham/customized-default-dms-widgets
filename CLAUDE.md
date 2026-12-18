# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Custom QML plugins for Dux Modular Shell (DMS, a Quickshell-based desktop shell). These are modified copies of DMS built-in widgets with specific customizations applied.

**Upstream:** https://github.com/duxlabs-dev/dux-shell
**Original widgets path:** `quickshell/Modules/DBar/Widgets/` (`DankBar` until 2026-10-05)

**Where it lives:** this repo is `~/code/_private/dms-plugins` (moved from `~/.config/dms/plugins` on 2026-12-18). DMS loads plugins from `~/.config/dms/plugins`, where each plugin folder here, and `.monitor-common`, is a symlink back to this repo. The links are declared in `~/nixos/home.nix` (`ownDmsPlugin`): **a new plugin folder needs its line there**, then a rebuild (or the same `ln -s` by hand until then). Plugins installed from the DMS store (`dockerManager`) and `.repos` stay real folders in `~/.config/dms/plugins`, outside this repo.

## Development

No build/lint/test commands - QML plugins are loaded directly by DMS at runtime.

**Testing changes:**
1. Edit QML files
2. Restart the shell to pick up the changes. Agents do this themselves after every plugin edit
   (and after an upstream sync), using the detached procedure below, not plain `dms restart`
3. Read the new quickshell log (path below) after ~30 s: no `ReferenceError`/`TypeError`/
   `Unable to assign` and no `plugins/Custom*` lines. Then ask the user to check the bar by eye

**Never run `dms restart` from an agent tool call.** The respawned daemon inherits the tool's
transient stdio and process group, so the shell dies the moment the call returns — leaving the user
with no bar. Ask the user to run it, or start it fully detached:
`setsid nohup ~/.local/bin/dms -c ~/code/_forks/dux-shell/dux-shell/quickshell run -d > /tmp/dms-shell.log 2>&1 < /dev/null & disown`.
The `-c` is required: without it the wrapper runs the Nix store copy of the shell, not the fork
working tree (`qs -p /nix/store/…` instead of `qs -p ~/code/_forks/…`).
Wrapping `dms restart` itself in `setsid nohup … & disown` does **not** work: it signals the
running daemon (`SIGUSR1`) and the shell still dies with no respawn (seen 2026-09-26). If a shell
is already running, stop it first: `kill` the PID of the `run -d --daemon-child` process
(`pgrep -f '^\S*/dms .*run -d --daemon-child'`) and wait for its `qs -p` child to exit. The `^\S*/dms `
anchor is required: an unanchored pattern also matches the agent's own `bash -c` wrapper, whose
command line contains the pattern text, so `kill` hits the tool's shell (exit 144, seen
2026-11-27). Never `pkill -f`, and don't match `'dms run -d'` — the daemon's command line has
`-c …` between `dms` and `run`.
That log only carries the Go daemon's lines; `quickshell`'s stderr goes to a pipe the daemon owns,
so QML warnings (binding loops included) are not readable this way. Quickshell keeps its own
plain-text log of them instead, per instance: the newest
`/run/user/$UID/quickshell/by-id/*/log.log` (`ls -t` it) belongs to the running shell.

**Checking QML syntax without a restart:** `qmlformat <file> >/dev/null` parses the file and fails
loudly on syntax errors. `qmllint` also works but floods the output with unresolved-import warnings,
since `qs.*` imports only resolve inside the running DMS.

One file is a **false positive** for `qmlformat`: `CustomRunningApps.qml` exits 1 with a bare
`Failed to parse` even on an untouched checkout (`git show HEAD:<file>` reproduces it), for
reasons unrelated to syntax — `qmllint` parses it fine and emits line-accurate diagnostics
throughout. For that one, use `qmllint <file> 2>&1 | grep '^Error:'` instead and compare the
error set before and after an edit; it has 6 pre-existing errors, all `syntax.duplicate-ids`
from the two delegate branches, which upstream's `RunningApps.qml` has as well.
(`CustomWorkspaceSwitcher.qml` used to fail the same way; the 2026-09-19 sync rewrite cleared
it, and it now passes `qmlformat` and reports 0 `qmllint` errors.)

## Code Conventions

- **Follow upstream DMS style, not personal/global style rules.** These plugins are modified copies of DMS widgets and must stay diff-friendly against upstream. In particular: **use semicolons** in QML JavaScript (DMS style), even though the global personal style guide says no semicolons — the global rule does NOT apply here.
- JavaScript in QML: semicolons, arrow functions, template literals, single quotes (matching DMS)
- Property bindings for reactive state propagation
- Event-driven updates with debouncing where needed

## Architecture

**Plugin structure:** Each plugin has `PluginName.qml` + `plugin.json` metadata. `plugin.json`'s
`type` field is `widget` for bar widgets and `daemon` for headless plugins (only `Screensaver`).

**Key services:**
- `PluginService` - Plugin data persistence (`loadPluginData`, `savePluginData`)
- `SessionData` - DMS-owned per-session state (tray order, hidden tray IDs) — shared with built-in widgets, unlike `PluginService`
- `SettingsData` - User-facing DMS settings (scroll modes, visualizer toggle, workspace options)
- `CompositorService` - Window/workspace management; `NiriService` for niri-specific calls (`focusWindow`)
- `Theme` - Theming system (colors, spacing, fonts)
- `DesktopEntries` - Application metadata

**PluginService key ≠ directory name.** Every plugin keys its data by its own directory name
*except* `CustomSystemTrayBar`, which uses `"SortedSystemTray"` (a leftover from when it did regex
sorting). Changing that string orphans the user's saved icon size and spacing.

**`PluginService.pluginDataChanged` carries only the plugin id.** The signal is
`pluginDataChanged(string pluginId)` — there is no `key` or `value` argument. A handler written as
`onPluginDataChanged(pluginId, key)` gets `key === undefined` and silently never applies anything;
reload every value when the id matches.

**Settings that used to be `SettingsData` globals now live per widget.** Since DMS config
version 18, read them with `SettingsData.widgetOption("<widgetType>", widgetData, "<key>")`
(types and defaults in `quickshell/Common/settings/BarWidgetDefaults.js`). `SurfaceWidgetHost`
binds `widgetData` onto any plugin item that declares `property var widgetData`. Our plugins'
bar entries carry no option keys, so `widgetOption` falls back to the DMS defaults — where that
default is wrong for us, the plugin keeps its own `optionDefaults` map.

**Use the `D*` names, not `Dank*`.** Since 2026-10-05 upstream calls its widgets `DIcon`,
`DRipple`, `DPopout`, `DContextMenu`, … and the bar module is `qs.Modules.DBar`. Shared widgets
live in `qs.DCommon.Widgets`; `DPopout`/`DTooltip`/`DContextMenu` stay in `qs.Widgets`, so
plugins import both. The old `Dank*` names in `qs.Widgets` are deprecation shims that log an
error per plugin, and some (`DankContextMenu`, `DankIconButton`) are gone. `qs.Modules.DankBar`
no longer exports `BarMetrics` or `BarPillSurface` at all.

**Bar flex sizing.** A widget that declares `naturalPrimarySize` and `minimumPrimarySize` gets
`allottedPrimarySize` bound by `SurfaceWidgetHost`, plugins included. The bar's resolver
(`Modules/DBar/OverflowLayout.js`, always on) shrinks such widgets toward their minimum when
sections collide, before moving anything to overflow. CustomFocusedApp and CustomMedia use it.

**Data flow:**
```
DBar (parent) → Plugin Widget → Local state + Services → Reactive UI
```

## Upstream Sync

Use `/sync-with-upstream` slash command to sync with upstream DMS changes.

Key customizations to preserve are documented in README.md and `.claude/commands/sync-with-upstream.md`.

## Plugin-Specific Notes

- **CustomRunningApps** - Most complex; has scroll switching, middle-click close, context menu, dynamic title width with a root-level debounce cache that survives delegate recreation. `Theme.warning` vs `Theme.primary` distinguishes tabbed from normal column frames.
- **CustomSystemTrayBar** - Long-press drag-and-drop icon reordering, persisted to `SessionData.trayItemOrder` via `setTrayItemOrder()`. Icon size and spacing come from `PluginService` under the `"SortedSystemTray"` key; hide/show uses `SessionData.hideTrayId`/`showTrayId`. Upstream's auto-overflow / "Keep in Bar" is disabled by pinning `useAutomaticOverflow: false` — don't re-enable it, and don't delete the upstream code it makes dead.
- **CustomWorkspaceSwitcher** - Individual app icons (no grouping — see the `// Custom:` markers), click-to-focus via `CompositorService.focusWindow`. Workspace data comes from `CompositorService`'s workspace API (`workspacesForScreen`, `currentWorkspaceKey`, `windowsOnWorkspace`, …), not from per-compositor branches.
- **System monitor pills** - CustomCpuMonitor, CustomCpuTemperature, CustomRamMonitor, CustomGpuTemperature, CustomGpuUsage, CustomGpuVram share `.monitor-common/CustomMonitorPill.qml` (imported as `"../.monitor-common"`; hidden so PluginService does not scan it). The base is a `BasePill` drawing values with upstream's `SysmonBarItem` (`MonitorPill` and the per-metric widgets were removed upstream in #4377). Upstream syncs touching `BasePill`/`SysmonBarItem`/`Ref` or `SurfaceWidgetFactory.openWidgetPopout` must be checked against them.
- **SayMute** - Our own widget, not an upstream copy: toggles `~/.local/bin/say-mute` (source `~/nixos/scripts/say-mute.sh`) and shows its state by watching `$XDG_RUNTIME_DIR/say-mute` ("1" muted). The file is the only state; the plugin keeps none.
- **Screensaver** - Daemon plugin; multi-stage DDC brightness dimming for OLED burn-in protection (not a bar widget)
- **dockerManager** - Third-party plugin, not ours: a git clone of
  `LuckShiba/DmsDockerManager`, ignored by this repo. Never modify its files, deprecated
  `Dank*` names included; report problems upstream. Updating means a fast-forward pull of the
  clone. See `dockerManager/CLAUDE.md` for its architecture.
