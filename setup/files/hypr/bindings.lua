-- Keep only your personal keybinding overrides here. Add new bindings or
-- unbind defaults before replacing them.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding by unbinding it first, then binding the key again.
-- This example changes SUPER+SPACE from the launcher to the Omarchy root menu.
-- hl.unbind("SUPER + SPACE")
-- o.bind("SUPER + SPACE", "Omarchy menu", "omarchy-menu toggle root")

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, "omarchy-shell shell toggle omarchy.emojis")

-- Light/dark: swaps between the last dark theme and Catppuccin Latte.
-- OMARCHY_THEME_SKIP_BACKGROUND=1 re-themes everything but leaves the wallpaper alone.
o.bind("ALT + D", "Toggle light/dark theme", "env OMARCHY_THEME_SKIP_BACKGROUND=1 omarchy-theme-toggle-light-dark")

-- Night light (hyprsunset) on/off.
o.bind_toggle("ALT + C", "Toggle nightlight", "nightlight")

-- Lock the screen and turn off the display.
o.bind("ALT + L", "Lock screen", "omarchy system lock")

-- macOS-style dock: show/hide it.
o.bind("ALT + Z", "Toggle dock", "quickshell ipc -p " .. os.getenv("HOME") .. "/.config/quickshell/classic-dock call dock toggle")

-- Top bar: show/hide it.
o.bind("ALT + A", "Toggle top bar", "omarchy toggle bar")

-- Top bar: move it to any screen edge.
o.bind("CTRL + SHIFT + UP", "Bar to top", "omarchy bar position top")
o.bind("CTRL + SHIFT + DOWN", "Bar to bottom", "omarchy bar position bottom")
o.bind("CTRL + SHIFT + LEFT", "Bar to left", "omarchy bar position left")
o.bind("CTRL + SHIFT + RIGHT", "Bar to right", "omarchy bar position right")

-- Spotlight-style launcher (OmarchyLight plugin): apps, files, actions and
-- clipboard in one search capsule. SUPER + SPACE opens the same menu.
o.bind("ALT + SPACE", "OmarchyLight", "omarchy-menu toggle")

-- macOS-style minimize.
-- Hyprland has no native minimize and no genie warp, so windows are parked on
-- the hidden "minimized" special workspace (the same pattern used by Omarchy's
-- scratchpad). Restoring slides them back in from the edge.
local MINIMIZED_WORKSPACE = "special:minimized"

-- LIFO stack of minimized windows, so Alt+Shift+Q brings back what you just hid.
local minimized_stack = {}

local function minimized_windows()
  return hl.get_workspace_windows(MINIMIZED_WORKSPACE) or {}
end

-- Minimize the active window.
hl.bind("ALT + Q", function()
  local window = hl.get_active_window()
  if not window or window.workspace.name == MINIMIZED_WORKSPACE then
    return
  end

  table.insert(minimized_stack, window.address)
  hl.dispatch(hl.dsp.window.move({
    window = "address:" .. window.address,
    workspace = MINIMIZED_WORKSPACE,
    follow = false,
  }))
end, { description = "Minimize window" })

-- Restore the most recently minimized window to the current workspace.
hl.bind("ALT + SHIFT + Q", function()
  local available = {}
  for _, window in ipairs(minimized_windows()) do
    available[window.address] = window
  end

  local target = nil
  while #minimized_stack > 0 do
    local address = table.remove(minimized_stack)
    if available[address] then
      target = available[address]
      break
    end
  end

  -- Fallback when the stack was lost (e.g. after a Hyprland restart).
  if not target then
    local windows = minimized_windows()
    target = windows[#windows]
  end

  if not target then
    return
  end

  local workspace = hl.get_active_workspace()
  if workspace.name:find("^special:") then
    workspace = hl.get_last_workspace() or workspace
  end
  local address = target.address

  -- Reveal the minimized workspace so the window slides up from the edge,
  -- then pull it back out once the slide-in has played.
  hl.dispatch(hl.dsp.workspace.toggle_special("minimized"))
  hl.timer(function()
    hl.dispatch(hl.dsp.window.move({
      window = "address:" .. address,
      workspace = workspace.name,
      follow = true,
    }))
    hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))
  end, { timeout = 170, type = "oneshot" })
end, { description = "Restore minimized window" })

-- BEGIN OmarchyLight
hl.unbind("SUPER + SPACE")
o.bind("SUPER + SPACE", "OmarchyLight", "omarchy-menu toggle")
-- END OmarchyLight
