# classic-dock

A macOS-style dock for Omarchy / Hyprland, built as a standalone
[Quickshell](https://quickshell.org/) configuration: pinned + running apps,
hover magnification, frosted glass, reserved screen space, and a layout that
keeps windows clear of the dock.

This repo is the source of truth for `~/.config/quickshell/classic-dock`, and it
also carries the rest of my macOS-style Omarchy desktop as an installable
snapshot under `setup/`: top bar, widgets, Hyprland wiring, themes, helper
scripts and hooks. One command sets a fresh Omarchy up the same way.

## Requirements

- Omarchy on Hyprland 0.56+ (Lua config)
- `quickshell` (Omarchy ships it)
- `python3` (used at runtime for icon lookup)
- `rsync` (installer only)

## Install

### Full setup (recommended)

```bash
gh repo clone tajammalrehman32-collab/classic-dock ~/Projects/classic-dock
~/Projects/classic-dock/setup/install.sh
```

The installer is idempotent: every file it replaces is first copied to
`~/.config/omarchy/.setup-backup-<timestamp>/`, so it is safe to re-run.

| Installed | Destination |
| --- | --- |
| Dock | `~/.config/quickshell/classic-dock/` |
| Top bar, tray, active-app, OmarchyLight menu, `thriller.*` widgets | `~/.config/omarchy/plugins/` |
| Bar layout and shell settings | `~/.config/omarchy/shell.json` |
| Menu extensions | `~/.config/omarchy/extensions/omarchy-menu.jsonc` |
| Custom themes (`catppuccin` overlay, `catppuccin-latte`, `vantablack`) | `~/.config/omarchy/themes/` |
| Autostart, keybinds, blur/layer rules | `~/.config/hypr/{autostart,bindings,looknfeel}.lua` |
| Theme toggle, wallpaper-palette watcher, agent usage, live wallpaper | `~/.local/bin/` and `~/.local/share/live-wallpaper/` |
| Wallpaper-colour hook | `~/.config/omarchy/hooks/post-boot.d/` |

Options: `--dry-run` (show the plan, change nothing), `--no-restart` (do not
reload Hyprland or restart the shell).

Monitors (`~/.config/hypr/monitors.lua`) and input devices are deliberately not
installed — they are machine-specific.

To undo:

```bash
~/Projects/classic-dock/setup/uninstall.sh
```

It removes what the installer added and restores the newest backup snapshot.
Hyprland config files are only restored from a snapshot, never deleted.

### Dock only

Clone directly into the Quickshell config directory:

```bash
mv ~/.config/quickshell/classic-dock ~/.config/quickshell/classic-dock.bak 2>/dev/null
git clone <this-repo-url> ~/.config/quickshell/classic-dock
```

Pins in `settings.json` reference desktop-entry IDs that exist on the machine
where the file was saved. On a new machine, adjust them from
**Hyprland Settings → Dock** or by editing `settings.json`.

## Wire it into Hyprland

Ready-to-paste snippets for Omarchy's Lua config live in `hypr/`. Append each
one to the matching file under `~/.config/hypr/`:

| Snippet | Paste into | Adds |
| --- | --- | --- |
| `hypr/autostart.lua` | `~/.config/hypr/autostart.lua` | Starts the dock at login |
| `hypr/bindings.lua` | `~/.config/hypr/bindings.lua` | `ALT + Z` dock toggle, `ALT + A` bar toggle |
| `hypr/looknfeel.lua` | `~/.config/hypr/looknfeel.lua` | Blur layer rules for the dock, top bar and OmarchyLight menu |

Hyprland reloads bindings and look-and-feel when the files are saved. The
autostart line only runs on the next login; to start the dock immediately:

```bash
quickshell -n -p ~/.config/quickshell/classic-dock &
```

## Settings

`settings.json` is read live and written by the dock when you change things
from **Hyprland Settings → Dock**:

| Key | Meaning |
| --- | --- |
| `pins` | Desktop-entry IDs shown in the dock (pinned first) |
| `iconBase` | Resting icon size (px) |
| `iconPeak` | Hovered icon size (px) |
| `slotWidth` | Horizontal pitch between icons (px) |
| `dockHeight` | Glass shelf height (px) |
| `padding` | Space between outer icons and the glass edge (px) |
| `radius` | Corner radius of the glass shelf (px) |
| `showTooltips` | Show app names on hover |
| `showIndicator` | Marker under icons whose app has open windows |
| `indicatorStyle` | Indicator shape: `dot` or `bar` |
| `indicatorSize` | Dot diameter in px (2–16); bars scale from it |
| `indicatorColor` | Indicator colour, e.g. `#ffffff` |
| `bottomGap` | Gap between the dock and the bottom screen edge (px) |
| `topGap` | Headroom above the dock for magnification (px) |

## Files

| File | Role |
| --- | --- |
| `shell.qml` | Dock window, layout, magnification, menus, IPC |
| `DockLayout.js` | Pure functions for icon pitch/lens math |
| `icon-index.py` | Runtime: resolve installed app artwork |
| `prepare-icons.py` | Runtime: prepare/scaled icon files on demand |
| `settings.json` | Live user configuration |
| `hypr/` | Hyprland wiring snippets (autostart, binds, blur rules) |
| `bar/` | macOS-style top bar plugin |
| `setup/` | Full-desktop installer payload + `install.sh` / `uninstall.sh` |

The dock's main layer surface sits on the Wayland **Top** layer so fullscreen
windows cover it; its menus/popups use **Overlay** so they float above
everything.

## Top bar (`macos.bar`)

The macOS-style top bar lives in `bar/`; the widget plugins its layout uses
(`macos.active-app`, `macos.tray`, `omarchylight.menu`, `thriller.*`) live in
`setup/files/omarchy/plugins/` and are installed by `setup/install.sh`:

```
bar/                                   →  ~/.config/omarchy/plugins/macos.bar/
setup/files/omarchy/plugins/<id>/      →  ~/.config/omarchy/plugins/<id>/
setup/files/omarchy/shell.json         →  ~/.config/omarchy/shell.json
```

The installed bar layout wires these widgets left to right:

   `omarchylight.menu`, `omarchy.spacer`, `macos.active-app`,
   `omarchy.workspaces`, `thriller.running-apps`, `macos.tray`,
   `omarchy.agents`, `thriller.temps`, `thriller.netactivity`,
   `thriller.templimit`, `omarchy.bluetooth`, `thriller.network`,
   `omarchy.audio`, `omarchy.monitor`, `omarchy.power`.

The `omarchy.*` widgets ship with Omarchy. The `macos.*`, `omarchylight.menu`
and `thriller.*` widgets are the bundled copies under `setup/files/`.

`bar/shell-bar.example.json` is the standalone example of the `bar` block if
you only want to merge the layout into an existing `shell.json`.

Apply with:

```bash
omarchy restart shell
```

Like the dock, the bar's main surface is on the Wayland **Top** layer, so
fullscreen windows cover it. Its menu popups remain on **Overlay**.
