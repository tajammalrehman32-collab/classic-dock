-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- BEGIN Omarchy-MacOS-Dock
o.launch_on_start("quickshell -n -p " .. os.getenv("HOME") .. "/.config/quickshell/classic-dock")
-- END Omarchy-MacOS-Dock

-- Live Wallpaper settings app (enable automatic playback inside its GUI).
o.launch_on_start(os.getenv("HOME") .. "/.local/bin/live-wallpaper --start")
