-- Paste these into ~/.config/hypr/looknfeel.lua.
-- Frosted blur behind the dock, the top bar and the OmarchyLight menu.

-- BEGIN Omarchy-MacOS-Dock
hl.layer_rule({ match = { namespace = "^classic-dock(-popup)?$" }, blur = true, blur_popups = true, ignore_alpha = 0.2, no_anim = true })
-- END Omarchy-MacOS-Dock

-- BEGIN Omarchy-MacOS-MenuBar
hl.layer_rule({ match = { namespace = "^(omarchy-bar|omarchy-keyboard-panel)$" }, blur = true, blur_popups = true, ignore_alpha = 0.2, no_anim = true })
-- END Omarchy-MacOS-MenuBar

-- BEGIN OmarchyLight
hl.layer_rule({ match = { namespace = "^omarchylight$" }, blur = true, blur_popups = true, ignore_alpha = 0.2, no_anim = true })
-- END OmarchyLight
