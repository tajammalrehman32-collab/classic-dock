-- Paste these into ~/.config/hypr/bindings.lua.

-- macOS-style dock: show/hide it.
o.bind("ALT + Z", "Toggle dock", "quickshell ipc -p " .. os.getenv("HOME") .. "/.config/quickshell/classic-dock call dock toggle")

-- Top bar: show/hide it.
o.bind("ALT + A", "Toggle top bar", "omarchy toggle bar")
