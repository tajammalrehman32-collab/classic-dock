-- macOS-style dock: start Quickshell at login.
-- Paste this line into ~/.config/hypr/autostart.lua.

-- BEGIN Omarchy-MacOS-Dock
o.launch_on_start("quickshell -n -p " .. os.getenv("HOME") .. "/.config/quickshell/classic-dock")
-- END Omarchy-MacOS-Dock
