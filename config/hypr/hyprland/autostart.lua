hl.on("hyprland.start", function()
	local home = os.getenv("HOME") or ""
	hl.exec_cmd("awww-daemon") -- start wallpaper daemon
	-- Restore last image, or matugen/sample path (avoids gray first launch).
	hl.exec_cmd("bash " .. home .. "/.config/hypr/scripts/restore-wallpaper.sh")
	hl.exec_cmd("qs") -- start quickshell
	hl.exec_cmd("hypridle") -- idle daemon
	hl.exec_cmd("hyprsunset") -- Required
end)
