# classic-dock

A macOS-style dock for Omarchy / Hyprland, built as a standalone
[Quickshell](https://quickshell.org/) configuration: pinned + running apps,
hover magnification, frosted glass, reserved screen space, and a layout that
keeps windows clear of the dock.

This repo is the source of truth for `~/.config/quickshell/classic-dock`, with
the matching Omarchy top bar stored under `bar/`.

## Requirements

- Omarchy on Hyprland 0.56+ (Lua config)
- `quickshell` (Omarchy ships it)
- `python3` (used at runtime for icon lookup)

## Install

Clone directly into the Quickshell config directory:

```bash
mv ~/.config/quickshell/classic-dock ~/.config/quickshell/classic-dock.bak 2>/dev/null
git clone <this-repo-url> ~/.config/quickshell/classic-dock
```

Pins in `settings.json` reference desktop-entry IDs that exist on the machine
where the file was saved. On a new machine, adjust them from
**Hyprland Settings → Dock** or by editing `settings.json`.

## Wire it into Hyprland

These snippets are Omarchy's Lua config style; merge them into the matching
file under `~/.config/hypr/`.

Autostart (`autostart.lua`):

```lua
o.launch_on_start("quickshell -n -p " .. os.getenv("HOME") .. "/.config/quickshell/classic-dock")
```

Toggle keybind (`bindings.lua`):

```lua
o.bind("ALT + Z", "Toggle dock", "quickshell ipc -p " .. os.getenv("HOME") .. "/.config/quickshell/classic-dock call dock toggle")
```

Frosted blur behind the dock and its popups (`looknfeel.lua`):

```lua
hl.layer_rule({ match = { namespace = "^classic-dock(-popup)?$" }, blur = true, blur_popups = true, ignore_alpha = 0.2, no_anim = true })
```

Then log out and back in, or start it once by hand:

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

The dock's main layer surface sits on the Wayland **Top** layer so fullscreen
windows cover it; its menus/popups use **Overlay** so they float above
everything.

## Top bar (`macos.bar`)

The macOS-style top bar is stored in `bar/`, together with the custom bar
widgets its layout uses:

```
bar/                      →  ~/.config/omarchy/plugins/macos.bar/
bar/plugins/<id>/         →  ~/.config/omarchy/plugins/<id>/
bar/shell-bar.example.json   the "bar" block for ~/.config/omarchy/shell.json
```

Install the plugin directories:

```bash
mkdir -p ~/.config/omarchy/plugins
cp -a bar/. ~/.config/omarchy/plugins/macos.bar/
cp -a bar/plugins/* ~/.config/omarchy/plugins/
```

Then edit `~/.config/omarchy/shell.json`:

1. Make sure the `plugins` array contains `{ "id": "macos.bar" }`.
2. Replace (or merge) the `bar` block with the contents of
   `bar/shell-bar.example.json`. It wires these widgets left to right:

   `omarchylight.menu`, `omarchy.spacer`, `macos.active-app`,
   `omarchy.workspaces`, `macos.tray`, `omarchy.agents`, `thriller.temps`,
   `thriller.netactivity`, `thriller.templimit`, `omarchy.bluetooth`,
   `thriller.network`, `omarchy.audio`, `omarchy.monitor`, `omarchy.power`.

The `omarchy.*` widgets ship with Omarchy. The `macos.*`, `omarchylight.menu`
and `thriller.*` widgets are the bundled copies under `bar/plugins/`.

Apply with:

```bash
omarchy restart shell
```

Like the dock, the bar's main surface is on the Wayland **Top** layer, so
fullscreen windows cover it. Its menu popups remain on **Overlay**.
