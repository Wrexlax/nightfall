extends SceneTree

# What spoken clips count as which voice command (Steam Frame voice typing).

func _expect(said: String, id: String, arg: int = -1, prefix: bool = false) -> void:
	var m: Dictionary = VoiceCommands.match_command(said, prefix)
	assert(m.get("id", "") == id, "'%s' should be %s, got %s" % [said, id if id != "" else "typed text", str(m)])
	if id != "":
		assert(m["arg"] == arg, "'%s' should carry %d, got %d" % [said, arg, m["arg"]])

# Commands made from the menu's own buttons (VoiceMenu): which button a clip
# names, and whether a button's value answers to what was said.
func _menu_commands() -> void:
	var menu := []
	for label in ["Bezel", "Cursor Type", "Cursor Steady", "FPS", "Reconnect Stream", "Quality", "Menu & Keyboard Follow", "Color"]:
		menu.append({"label": label, "names": VoiceMenu.names_for(label)})
	var cases := [
		["bezel off", "Bezel", "off"], ["off bezel", "Bezel", "off"],
		["cursor type pointer", "Cursor Type", "pointer"], ["cursor steady high", "Cursor Steady", "high"],
		["frame rate 90", "FPS", "90"], ["fps to 120", "FPS", "120"],
		["next fps", "FPS", "next"], ["reconnect audio", "Reconnect Stream", ""], ["reconnect stream", "Reconnect Stream", ""],
		["depth model meteor", "Quality", "meteor"], ["model meteor", "Quality", "meteor"],
		["menu and keyboard follow off", "Menu & Keyboard Follow", "off"],
		["glow colour red", "Color", "red"],
	]
	for c in cases:
		var key: String = VoiceCommands.command_key(c[0], false)["key"]
		var hit: Dictionary = VoiceMenu.parse(key, menu)
		assert(not hit.is_empty() and hit["entry"]["label"] == c[1] and hit["rest"] == c[2],
			"'%s' should be %s / '%s', got %s" % [c[0], c[1], c[2], str(hit)])
	assert(VoiceMenu.parse("please save the file", menu).is_empty())
	for v in [["90", "90"], ["+10%", "10"], ["+10%", "plus 10"], ["-10%", "minus 10"], ["20hz", "20"],
			["50 Mbps", "50"], ["PC Cursor", "pc cursor"], ["3D Scene", "3d scene"], ["One Euro", "1 euro"],
			["Clicks + Hover", "clicks and hover"], ["Keyboard+Mouse", "keyboard and mouse"], ["Keyboard+Mouse", "keyboard mouse"], ["Meteor", "meteor"]]:
		assert(VoiceMenu.says(v[0], v[1]), "'%s' should answer to '%s'" % [v[0], v[1]])
	for v in [["90", "120"], ["+10%", "minus 10"], ["3D Scene", "3"], ["High", "low"], ["100%", "10"]]:
		assert(not VoiceMenu.says(v[0], v[1]), "'%s' should not answer to '%s'" % [v[0], v[1]])

# Screens tab, sizes, menu pages, more keys, media.
func _newer_commands() -> void:
	_expect("Screen size 3", "screen_size_n", 3)
	_expect("screen size three meters", "screen_size_n", 3)
	_expect("Make the screen bigger.", "screen_bigger")
	_expect("smaller screen", "screen_smaller")
	_expect("Start distance 6 metres", "start_distance_n", 6)
	_expect("start distance 4m", "start_distance_n", 4)
	_expect("Screen distance 5", "start_distance_n", 5)
	_expect("Full screen.", "k_full_screen")
	_expect("Cursor size 120%", "cursor_size_n", 120)
	_expect("bigger cursor", "cursor_bigger")
	_expect("Reset positions.", "reset_positions")
	_expect("Open picture.", "open_picture")
	_expect("AI 3D tab", "open_ai3d")
	_expect("Advanced settings", "open_settings")
	_expect("Headset page", "open_headset")
	_expect("connection page", "open_connection")
	_expect("What can I say?", "open_voice_list")
	_expect("Licences", "open_licenses")
	_expect("Language", "open_language")
	_expect("Language Spanish.", "language_set", VoiceCommands.LANGUAGE_CODES.find("es"))
	_expect("language to German", "language_set", VoiceCommands.LANGUAGE_CODES.find("de"))
	_expect("Language español", "language_set", VoiceCommands.LANGUAGE_CODES.find("es"))
	_expect("language Klingon", "")
	_expect("Apply layout", "layout_apply")
	_expect("save layout", "layout_save")
	_expect("Next layout.", "layout_next")
	_expect("Layout two", "layout_n", 2)
	_expect("Arrow up", "k_up")
	_expect("press left", "k_left")
	_expect("Space.", "k_space")
	_expect("Caps lock", "k_caps")
	_expect("cap slock", "k_caps")
	_expect("Control alt delete", "k_security")
	_expect("Snap left", "k_snap_left")
	_expect("Maximise.", "k_maximize")
	_expect("Minimize", "k_minimize")
	_expect("Move to left monitor", "k_monitor_left")
	_expect("Task view", "k_task_view")
	_expect("Clipboard history", "k_clipboard")
	_expect("Emojis", "k_emoji")
	_expect("Play pause", "media_play")
	_expect("Pause.", "media_play")
	_expect("Next track", "media_next")
	_expect("previous song", "media_prev")
	_expect("PC volume up", "pc_vol_up")
	_expect("P.C. volume down", "pc_vol_down")
	_expect("Mute PC", "pc_mute")
	# The stream's own volume keeps its words.
	_expect("Volume up", "vol_up")
	_expect("Mute", "mute_on")
	# Every key command has its keys, and every media command its key name.
	for group in VoiceCommands.GROUPS:
		for entry in group[1]:
			var id: String = entry[0]
			if id.begins_with("k_") and id != "k_f":
				assert(VoiceCommands.KEYS.has(id), "%s has no keys" % id)
			if id.begins_with("media_") or id.begins_with("pc_"):
				assert(VoiceCommands.MEDIA_KEYS.has(id), "%s has no media key" % id)
	for code in VoiceCommands.LANGUAGE_NAMES.values():
		assert(code in VoiceCommands.LANGUAGE_CODES, code)
	# The Screens tab's buttons by their names (VoiceMenu).
	var menu := []
	for label in ["Monitors", "Virtual", "Grid Mode"]:
		menu.append({"label": label, "names": VoiceMenu.names_for(label)})
	for c in [["monitors 2", "Monitors", "2"], ["virtual monitors 1", "Virtual", "1"], ["grid mode off", "Grid Mode", "off"], ["great mode off", "Grid Mode", "off"]]:
		var key: String = VoiceCommands.command_key(c[0], false)["key"]
		var hit: Dictionary = VoiceMenu.parse(key, menu)
		assert(not hit.is_empty() and hit["entry"]["label"] == c[1] and hit["rest"] == c[2], "'%s' -> %s" % [c[0], str(hit)])

func _init():
	# Plain commands and everyday wording around them.
	_expect("Select all.", "k_select_all")
	_expect("Head-lock on!", "headlock_on")
	_expect("Turn on 3D", "ai3d_on")
	_expect("Nightfall, recenter", "recenter", -1, true)
	_expect("recenter", "", -1, true) # "Require 'Nightfall'" is on and it wasn't said
	# Numbers: digits, words, percent, "set ... to".
	_expect("Curve fifty percent", "curve_n", 50)
	_expect("set glow to 70", "glow_strength_n", 70)
	_expect("Pass through fade 50.", "pt_fade_n", 50)
	_expect("PTFADE 50percent.", "pt_fade_n", 50)
	_expect("F5", "k_f", 5)
	# Volume, as a percentage and in the slider's decibels.
	_expect("Volume 80", "volume_n", 80)
	_expect("Volume negative 20 decibels.", "volume_db_minus", 20)
	_expect("Volume negative eight decibels", "volume_db_minus", 8)
	_expect("Volume -20 dB.", "volume_db_minus", 20)
	_expect("volume minus 12db", "volume_db_minus", 12)
	_expect("Set the volume to minus 9 decibels", "volume_db_minus", 9)
	_expect("Volume +6 dB", "volume_db_plus", 6)
	_expect("volume plus six decibels", "volume_db_plus", 6)
	_expect("Volume 3 decibels", "volume_db_plus", 3)
	_expect("Volume normal.", "volume_normal")
	_expect("Volume mute", "mute_on")
	_expect("Mute.", "mute_on")
	_expect("Volume unmute", "mute_off")
	_expect("Unmute", "mute_off")
	_expect("Increase volume", "vol_up")
	_expect("Decrease volume.", "vol_down")
	_expect("Turn the volume up", "vol_up")
	_expect("turn down the volume", "vol_down")
	# Either word order.
	_expect("Normal volume", "volume_normal")
	_expect("50 curve", "curve_n", 50)
	_expect("On head lock", "headlock_on")
	_expect("minus 12 decibels volume", "volume_db_minus", 12)
	# AI 3D strength and the Buttons tab's switch.
	_expect("Separation 150", "separation_n", 150)
	_expect("separation 400 percent", "separation_n", 400)
	_expect("Convergence thirty", "convergence_n", 30)
	_expect("Custom buttons off", "buttons_off")
	_menu_commands()
	_newer_commands()
	# Sentences are typed, not run.
	_expect("I turned the volume up to 80 yesterday", "")
	_expect("please select all of the files", "")
	print("All voice_commands tests passed")
	quit()
