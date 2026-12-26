extends SceneTree

# Steam Frame 9o: the signal icon and the Connection page, the build's name at
# the foot of Advanced Settings, and Game Mode Ray.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# Bars from a signal.
	assert(FrameConnection.signal_bars(0) == 0 and FrameConnection.signal_bars(-50) == 4)
	assert(FrameConnection.signal_bars(-51) == 3 and FrameConnection.signal_bars(-55) == 3 and FrameConnection.signal_bars(-56) == 2 and FrameConnection.signal_bars(-60) == 2 and FrameConnection.signal_bars(-61) == 1)
	# Which link carries the stream.
	assert(FrameConnection.carrier(false, 900, 0, "both") == "wifi")
	assert(FrameConnection.carrier(true, 900, 900, "wifi") == "both")
	assert(FrameConnection.carrier(true, 0, 900, "wifi") == "adapter")
	assert(FrameConnection.carrier(true, 0, 0, "adapter") == "adapter")
	# No stream: the Wi-Fi's own signal, dimmed.
	var idle := FrameConnection.icon({"streaming": false, "wifi_up": true, "wifi_dbm": -58})
	assert(idle == {"bars": 2, "tone": FrameConnection.TONE_IDLE})
	assert(FrameConnection.icon({"streaming": false, "wifi_up": false})["bars"] == 0)
	# Multi-Link: weak Wi-Fi, strong adapter, nothing lost: full bars.
	var multi := {"streaming": true, "wifi_up": true, "wifi_dbm": -80, "adapter_dbm": -50, "carrier": "both", "wants_adapter": true, "lost_10s": 0}
	assert(FrameConnection.icon(multi) == {"bars": 4, "tone": FrameConnection.TONE_OK})
	# The same with frames going missing: fewer bars, then red.
	multi["lost_10s"] = 4
	assert(FrameConnection.icon(multi) == {"bars": 3, "tone": FrameConnection.TONE_OK})
	multi["lost_10s"] = 9
	assert(FrameConnection.icon(multi) == {"bars": 2, "tone": FrameConnection.TONE_OK})
	# 9q: the page says why the bars are low beside a strong signal.
	assert(FrameConnection.icon_reason(multi, FrameConnection.icon(multi)) == "Signal icon: 2 of 4 bars, because 9 frames were lost in the last 10 seconds")
	multi["lost_10s"] = 25
	assert(FrameConnection.icon(multi) == {"bars": 1, "tone": FrameConnection.TONE_BAD})
	# The adapter is wanted and only Wi-Fi is carrying: amber, Wi-Fi's bars.
	var fallen := {"streaming": true, "wifi_up": true, "wifi_dbm": -53, "adapter_dbm": 0, "carrier": "wifi", "wants_adapter": true, "lost_10s": 0}
	assert(FrameConnection.icon(fallen) == {"bars": 3, "tone": FrameConnection.TONE_WARN})
	# Wi-Fi only by choice is not a warning.
	fallen["wants_adapter"] = false
	assert(FrameConnection.icon(fallen)["tone"] == FrameConnection.TONE_OK)

	# The page's four panels: no address and no network name in them.
	var info := {"streaming": true, "host": "Den PC", "through_meteor": true, "wants_adapter": true, "carrier": "both",
		"video": "1920x1080 90 fps 80 Mbps", "delay_ms": 3, "lost_60s": 2, "wifi_up": true, "wifi_dbm": -52, "wifi_mhz": 5180,
		"wifi_mbit": 866, "adapter_known": true, "adapter_joined": true, "adapter_dbm": -48, "adapter_mbit": 1200}
	info["link_mode"] = "Multi-Link"
	info["lost_10s"] = 0
	info["late_10s"] = 36
	info["late_60s"] = 40
	var panels := FrameConnection.sections(info)
	assert(panels["pc"] == PackedStringArray(["Den PC", "Through Nightfall Frame Meteor: yes", "Stream Connection: Multi-Link"]))
	assert(panels["stream"] == PackedStringArray(["1920x1080 90 fps 80 Mbps", "Network delay: 3 ms", "Frames lost: 0 in the last 10 s, 2 in the last minute", "Frames late: 36 in the last 10 s, 40 in the last minute"]))
	assert(panels["carried"].begins_with("Carried by: Wi-Fi and the adapter together (each packet goes over both"))
	assert(panels["wifi"] == PackedStringArray(["Connected, carrying the stream", "Band: 5 GHz", "Signal: -52 dBm (good)", "Speed: 866 Mbit/s"]))
	assert(panels["adapter"] == PackedStringArray(["Connected, carrying the stream", "Signal: -48 dBm (strong)", "Speed: 1200 Mbit/s"]))
	# 9p: each link says what it is doing, so "connected" is never read as "in use".
	info["wants_adapter"] = false
	info["carrier"] = "wifi"
	assert(FrameConnection.wifi_use(info) == "Connected, carrying the stream")
	assert(FrameConnection.adapter_use(info) == "Connected, not used (Stream Connection is Wi-Fi only)")
	info["wants_adapter"] = true
	assert(FrameConnection.adapter_use(info) == "Connected, but nothing is arriving over it")
	info["carrier"] = "adapter"
	assert(FrameConnection.wifi_use(info) == "Connected, on standby")
	info["adapter_joined"] = false
	assert(FrameConnection.adapter_use(info) == "The PC's adapter is not connected to the headset")
	var idle_page := FrameConnection.sections({"streaming": false, "host": "Den PC", "link_mode": "Wi-Fi only"})
	assert(idle_page["pc"] == PackedStringArray(["Not streaming", "Last PC: Den PC", "Stream Connection: Wi-Fi only"]) and idle_page["carried"] == "")
	# The private line, and where the network's name comes from.
	var iw := "Connected to aa:bb:cc:dd:ee:ff (on wlan0)\n\tSSID: Home Net\n\tfreq: 5180\n\tsignal: -52 dBm\n\ttx bitrate: 866.7 MBit/s"
	assert(FrameConnection.network_name(iw) == "Home Net" and FrameConnection.network_name("Not connected.") == "")
	assert(FrameConnection.private_line("10.0.0.2", "Home Net") == "PC address: 10.0.0.2  •  Wi-Fi network: Home Net")
	# 9p: the Wi-Fi's link is the stream's route, or the first wireless link that isn't the adapter's.
	assert(FrameConnection.wifi_iface("wlan0", PackedStringArray(["wlanap", "wlan0"])) == "wlan0")
	assert(FrameConnection.wifi_iface("", PackedStringArray(["wlanap", "wlan0"])) == "wlan0")
	assert(FrameConnection.wifi_iface("wlanap", PackedStringArray(["wlanap", "wlan1"])) == "wlan1")
	assert(FrameConnection.wifi_iface("", PackedStringArray(["wlanap"])) == "")
	# Neither is ever written to the log by these files.
	for path in ["res://src/frame_connection.gd", "res://src/frame_connection_panel.gd"]:
		assert(not FileAccess.get_file_as_string(path).contains("_log("), path)
	# A PC known only by its address has no name to show.
	assert(SavedHosts.name_only({"hostname": "10.0.0.2", "localaddress": "10.0.0.2"}) == "")
	assert(SavedHosts.name_only({"hostname": "DEN", "localaddress": "10.0.0.2"}) == "DEN")

	# Frames lost: a rolling minute.
	var lost := FrameConnection.LostWindow.new()
	for total in [5, 5, 7, 7, 10]:
		lost.add(total)
	assert(lost.lost_in(60) == 5 and lost.lost_in(1) == 3 and lost.lost_in(2) == 3)
	lost.reset()
	lost.add(40)
	assert(lost.lost_in(60) == 0)

	# Pauses as frames: 60 fps, then half a second without a picture.
	var gaps := FrameConnection.GapCount.new()
	gaps.stream_started(false)
	var at := [1000]
	var run := func(ms: int, every: int, lost: int) -> void:
		for i in ms / every:
			at[0] += every
			gaps.tick(at[0], true, lost)
	var hold := func(ms: int) -> void:
		for i in ms / 10:
			at[0] += 10
			gaps.tick(at[0], false, 0)
	run.call(1000, 16, 0)
	assert(gaps.take().is_empty())
	hold.call(480)
	run.call(16, 16, 0)
	var found := gaps.take()
	assert(found.size() == 1 and not found[0]["lost"] and found[0]["frames"] == 30, str(found))
	# 10 of them never came: 20 were late.
	run.call(480, 16, 0)
	hold.call(480)
	run.call(16, 16, 10)
	assert(gaps.take()[0]["frames"] == 20)
	# The app itself stood still for half a second.
	at[0] += 500
	run.call(320, 16, 10)
	assert(gaps.take().is_empty())
	# A still desktop at 15 pictures a second has none.
	run.call(4000, 66, 10)
	assert(gaps.take().is_empty())
	# The connection was down for 5 s: lost, also when the stream is
	# restarted once more before its first picture.
	run.call(480, 16, 10)
	gaps.take()
	at[0] += 4984
	gaps.stream_started(true)
	gaps.stream_started(false)
	run.call(16, 16, 0)
	found = gaps.take()
	assert(found.size() == 1 and found[0]["lost"] and absi(found[0]["frames"] - 312) <= 1, str(found))
	# A stream started by hand has no earlier picture.
	at[0] += 60000
	gaps.stream_started(false)
	run.call(320, 16, 0)
	assert(gaps.take().is_empty())
	# Spread over the seconds it lasted.
	lost.reset()
	for second in 20:
		lost.skip(0)
	lost.add_over(300, 15.0)
	assert(lost.lost_in(60) == 300 and lost.lost_in(10) == 200 and lost.lost_in(1) == 20)
	lost.reset()
	lost.skip(0)
	lost.add_over(300, 3.0)
	assert(lost.lost_in(60) == 100, "only what lies inside the window")

	# The build's name.
	var main_script = load("res://main.gd")
	assert(main_script.frame_version_line("9o") == "Nightfall (Unofficial Steam Frame Port)  •  Build 9o")
	assert(main_script.frame_version_line("").ends_with("Build not known"))
	assert(FileAccess.get_file_as_string("res://src/ui_controller.gd").contains('version_label.text = main.frame_version_line(main.frame_build_name())'))

	# Game Mode Ray.
	assert(SettingsController.ray_shown(true, false, true, false), "off by default: nothing changes")
	assert(not SettingsController.ray_shown(true, true, true, false), "hidden in a game mode")
	assert(not SettingsController.ray_shown(true, true, true, true), "hidden with the menu open too")
	assert(SettingsController.ray_shown(true, true, false, false), "back on leaving the mode")
	assert(not SettingsController.ray_shown(false, false, false, true), "Pointer Ray: Off still wins")
	assert(AppSettings.new().frame_pad_hides_ray == false)
	# 9p: Stick Click Shortcut is on unless switched off; PC VR's option is not shown on the Frame.
	assert(AppSettings.new().frame_pad_stick_shortcut == true)
	# 9q: the grab bar hides itself unless told not to; no Alt+Tab advice in the mode's notice.
	assert(AppSettings.new().frame_bar_show == 0 and SettingsController.BAR_SHOW_LABELS == ["Auto-Hide", "Bar Shown", "Bar and Icons"])
	assert(FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd").contains("(controls_are_revealed(screen) or icons_always(screen))"))
	# 9t: the gamepad icon of a Game Controller mode can be kept up.
	assert(AppSettings.new().frame_pad_icon_always == false)
	# 9x: screen widths snap to round numbers; Windows Dictation is in the Windows list; no Runtime sharpening on the Frame.
	assert(is_equal_approx(SettingsController.snap_screen_width(9.93), 10.0) and is_equal_approx(SettingsController.snap_screen_width(8.93), 9.0))
	assert(is_equal_approx(SettingsController.snap_screen_width(1.34), 1.3))
	var reachable := {}
	for v in 101:
		reachable[snappedf(SettingsController.screen_width_from_slider(v, 6.0), 0.01)] = true
	for w in [6.0, 7.5, 9.0, 9.25, 10.0, 12.0]:
		assert(reachable.has(w), "%.1f m reachable at 6 m" % w)
	assert(ButtonBindings.ACTIONS["dictation"][3] == "windows")
	var frame_defaults := AppSettings.new()
	FrameDefaults.apply(frame_defaults, false, false)
	assert(frame_defaults.frame_pad_hides_ray, "Game Mode Ray: Hidden on a new install")
	# 9w: Hide PC Cursor, off unless chosen; put in force at every stream start.
	assert(AppSettings.new().frame_hide_pc_cursor == false)
	var main_code := FileAccess.get_file_as_string("res://main.gd")
	assert(main_code.contains("settings_controller.pc_cursor_stream_started()"), "Off at every stream start")
	assert(main_code.count("settings_controller.restore_pc_cursor()") == 5, "the cursor back before leaving a stream (Exit, Disconnect, closed from outside, SteamVR asking, Exit Game)")
	var saved := ConfigFile.new()
	var hid := AppSettings.new()
	hid.frame_hide_pc_cursor = true
	SettingsPersistence.write_app(saved, hid)
	assert(saved.get_value("controller", "frame_hide_pc_cursor") == true, "9y: saved again")
	assert(SettingsController.CURSOR_SHORTCUT == [KEY_CTRL, KEY_ALT, KEY_SHIFT, KEY_N])
	assert(ButtonBindings.ACTIONS.has("hidepccursor"))
	for action in ["passthrough", "microphone", "streamlink", "stats", "reconnect", "connection"]:
		assert(ButtonBindings.ACTIONS[action][3] == "nightfall", action)
	assert(SettingsController.CURSOR_RESTORE_SECONDS == 12 * 3600) # Was 600
	# 9x: more Windows shortcuts, each a real key chord.
	for action in ["win_v", "win_period", "win_r", "win_i", "win_m", "win_down", "win_left", "win_right",
			"win_ctrl_right", "win_ctrl_left", "win_plus", "win_minus"]:
		assert(ButtonBindings.ACTIONS[action][3] == "windows", action)
		assert(ButtonBindings.ACTIONS[action][1][0] == KEY_META, action)
	for action in ["ctrl_shift_t", "alt_left", "alt_right"]:
		assert(ButtonBindings.ACTIONS[action][3] == "editing", action)
	# 9w: the padlock look of 9u and 9v is withdrawn; the ordinary icon again.
	assert(not FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd").contains("PAD_LOCKED_ICON"))
	assert(FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd").contains("if locked and action == ACTION_PAD and main.settings.frame_pad_icon_always and screen == main.primary_screen:"))
	# 9s: an adapter the system still lists but has not heard from is not called connected.
	var gone := {"streaming": true, "through_meteor": true, "wants_adapter": true, "carrier": "wifi", "adapter_known": true, "adapter_joined": true, "adapter_quiet_ms": 12400}
	assert(FrameConnection.adapter_use(gone) == "Not heard from for 12 s (unplugged or out of range?)")
	assert(FrameConnection.carrier_text(gone) == "Carried by: Wi-Fi alone (the PC's adapter is not connected)")
	gone["adapter_quiet_ms"] = 300
	assert(FrameConnection.adapter_use(gone) == "Connected, but nothing is arriving over it")
	# 9r: Always Shown reaches all three places the bar is hidden or dimmed; the keyboard's Task Mgr key is Task View on the Frame.
	var bar_src := FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd")
	# Every screen's bar (bar_kept_shown), and another screen's on pointing near (extra_bar_revealed).
	assert(bar_src.count("(show or extra_bar_revealed(screen) or bar_kept_shown(screen) or main.grabbed_node == screen) and not locked") == 2)
	assert(FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("main.screen_shortcuts.idle_bar_alpha(s)"))
	var kb_src := FileAccess.get_file_as_string("res://src/virtual_keyboard.gd")
	assert(kb_src.contains("if main.device_is_steam_frame:\n\t\t_task_view_for_task_manager()"))
	assert(FrameConnection.carrier_text({"streaming": true, "through_meteor": true, "carrier": "wifi"}) == "Carried by: Wi-Fi (Stream Connection is set to Wi-Fi only)")
	var sh := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(sh.contains("Nightfall (Unofficial Steam Frame Port), build $BUILD, is installed.") and not sh.contains('"Nightfall installed"'))
	assert(not FileAccess.get_file_as_string("res://src/controller_mapper.gd").contains("Alt+Tab to it"))
	assert(not FileAccess.get_file_as_string("res://steam-frame/package/install.sh").contains("RESTART_MSG=\"The headset's volume"))
	assert(FileAccess.get_file_as_string("res://src/controller_mapper.gd").contains("if main.device_is_steam_frame and not main.settings.frame_pad_stick_shortcut:"))
	assert(FileAccess.get_file_as_string("res://src/ui_controller.gd").contains("section.visible = not MenuSchema._IS_FRAME"))
	await _panel()
	print("All frame 9o tests passed")
	quit()

class FakeBackend:
	var dropped := 0
	var wifi_only := false
	var _first := 0
	var _second := 0
	func get_frames_dropped() -> int: return dropped
	func get_network_frames_lost() -> int: return 0
	func second_link_stats() -> Dictionary:
		_first += 100
		_second += 0 if wifi_only else 100
		return {"first_link": _first, "second_link": _second}
	func get_video_width() -> int: return 1920
	func get_video_height() -> int: return 1080
	func get_network_latency_ms() -> int: return 4
	func get_hosts() -> Array: return [{"id": 0, "localaddress": "10.0.0.2", "http_port": 47989}]

class FakeManager:
	var stream_host_address := "10.0.0.2"
	var bitrate := 80000
	func through_meteor() -> bool: return true
	func effective_stream_fps() -> int: return 90

class FakeSettingsController:
	var main
	func cycle_link_mode() -> void: main.settings.frame_link_mode = (main.settings.frame_link_mode + 1) % 3

class FakeMain:
	var is_streaming := false
	var ui_visible := false
	var _last_hostname := "Den PC"
	var _second_link_address := "x"
	var current_host_id := 0
	var settings := AppSettings.new()
	var stream_backend := FakeBackend.new()
	var session_lifecycle := SessionLifecycle.new()
	var frame_gaps := FrameConnection.GapCount.new()
	var stream_manager := FakeManager.new()
	var settings_controller := FakeSettingsController.new()
	var search := "Find Stronger Node"
	var asked := 0
	func find_stronger_node() -> void: asked += 1
	func node_search_text() -> String: return Localization.t(search)
	func cycle_node_level() -> void: settings.node_switch_level = (settings.node_switch_level + 1) % 3

class FakeUi:
	func make_action_btn(text: String) -> Button:
		var b := Button.new()
		b.text = text
		# As UIController.make_action_btn.
		b.add_theme_font_size_override("font_size", 20)
		var style := StyleBoxFlat.new()
		style.set_content_margin_all(8)
		for state in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(state, style)
		return b
	func _set_button_tooltip(b: Button, tip: String) -> Button:
		b.set_meta("tip", tip)
		b.set_meta(UIController.TOOLTIP_META, tip)
		return b

## Both links' panels as full as they get: use, band, signal and speed.
func _fill_links(panel: FrameConnectionPanel) -> void:
	var full := FrameConnection.sections({"streaming": true, "wifi_up": true, "wifi_mhz": 5240, "wifi_dbm": -50, "wifi_mbit": 865,
		"adapter_known": true, "adapter_joined": true, "adapter_dbm": -40, "adapter_mbit": 1200, "wants_adapter": true, "carrier": "both", "through_meteor": true})
	assert(full["wifi"].size() == 4)
	for key in ["wifi", "adapter"]:
		panel._bodies[key].text = "\n".join(full[key])

# The panel itself, with stand-ins for the app: built, opened, a stream run
# through it for a few seconds (the menu closed, so no program is run).
func _panel() -> void:
	var main := FakeMain.new()
	main.settings_controller.main = main
	assert(main.settings.node_switch_level == FrameConnection.NODE_STEAMOS)  # as it comes
	main.settings.node_switch_level = 0
	var panel := FrameConnectionPanel.new(FakeUi.new(), main)
	var button := panel.build_button()
	var page := panel.build_page()
	root.add_child(button)
	root.add_child(page)
	panel.set_active(true)
	assert(page.visible and panel._bodies.size() == 4 and panel._bodies["pc"].text.begins_with("Not streaming\nLast PC: Den PC"))
	assert(panel._link_btn.text == "Stream Connection: Multi-Link" and panel._private_label.text.begins_with("Signal icon: "))
	# The node controls; the button only with a stream.
	assert(panel._level_btn.text == "Switch Nodes: When Very Weak" and panel._find_btn.disabled)
	panel._level_btn.pressed.emit()
	assert(panel._level_btn.text == "Switch Nodes: When Weak", panel._level_btn.text)
	main.is_streaming = true
	panel._refresh_nodes()
	assert(not panel._find_btn.disabled and panel._find_btn.text == "Find Stronger Node")
	panel._find_btn.pressed.emit()
	assert(main.asked == 1)
	# Frames lost while the stream settles in (5 s) are not counted.
	for second in 5:
		main.stream_backend.dropped = second * 50
		panel.process(1.01)
	assert(panel._lost.lost_in(60) == 0)
	for second in 3:
		main.stream_backend.dropped = 200 + (second + 1) * 2
		panel.process(1.01)
	panel.refresh()
	assert(panel._carrier == "both" and panel._lost.lost_in(60) == 6)
	assert(panel._bodies["pc"].text.begins_with("Den PC") and panel._bodies["stream"].text.begins_with("1920x1080 90 fps 80 Mbps"))
	for body in panel._bodies.values():
		assert(not body.text.contains("10.0.0.2"), "the address is not on the page")
	assert(panel._shown["bars"] == 3, "six frames lost in ten seconds: three bars")
	assert(panel._private_label.text.begins_with("Signal icon: 3 of 4 bars, because 6 frames"), "the notes line says why")
	# 9q: the fullest page fits the menu (1352 by 480 px) and no line of a panel wraps.
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.position = Vector2.ZERO
	page.size = Vector2(1352, 480)
	await process_frame
	await process_frame
	_fill_links(panel)
	await process_frame
	await process_frame
	assert(page.get_combined_minimum_size().y <= 480.0, "page needs %d px of 480" % int(page.get_combined_minimum_size().y))
	for key in panel._bodies:
		var body: Label = panel._bodies[key]
		assert(body.get_line_count() == body.text.count("\n") + 1, "%s wraps: %s" % [key, body.text])
	var last := page.get_child(page.get_child_count() - 1) as Control
	assert(last == panel._link_btn.get_parent(), "the buttons are the last row")
	var foot: float = last.position.y + last.size.y
	assert(foot <= 480.0, "the buttons end at %d px" % int(foot))
	# The page in every language: still fits, no panel line wraps.
	Localization.load_translations()
	for language in Localization.LANGUAGES:
		var code: String = language["code"]
		Localization.apply(code)
		panel.refresh()
		assert(code == "en" or not panel._bodies["wifi"].text.begins_with("Connected"), "%s: translated" % code)
		_fill_links(panel)
		await process_frame
		await process_frame
		assert(page.get_combined_minimum_size().y <= 480.0, "%s: page needs %d px of 480" % [code, int(page.get_combined_minimum_size().y)])
		for key in panel._bodies:
			var body: Label = panel._bodies[key]
			assert(body.get_line_count() == body.text.count("\n") + 1, "%s: %s wraps: %s" % [code, key, body.text])
		# Every node setting too: the buttons keep their places and sizes.
		for level in FrameConnection.NODE_LEVELS.size():
			main.settings.node_switch_level = level
			panel._refresh_nodes()
			# The choice and its tooltip are translated, and the tooltip fits its bar
			# (two lines, as test_localization.gd lays them out).
			var label: String = FrameConnection.NODE_LABELS[level]
			assert(code == "en" or not panel._level_btn.text.ends_with(label), "%s: %s translated" % [code, label])
			var tip: String = panel._level_btn.get_meta(UIController.TOOLTIP_META)
			assert(tip == FrameConnection.node_level_tip(level) and not tip.contains("%s"), tip)
			assert(code == "en" or not (tip.begins_with("Experimental: looks") or tip.begins_with("Holds") or tip.begins_with("Nightfall leaves")), "%s: tip translated: %s" % [code, tip])
			var laid := TextParagraph.new()
			laid.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			laid.width = UIController.TOOLTIP_VIEWPORT_SIZE.x - 48
			laid.add_string(tip, ThemeDB.fallback_font, 24)
			assert(laid.get_line_count() <= 2, "%s: %d lines: %s" % [code, laid.get_line_count(), tip])
			for b in [panel._link_btn, panel._hold_btn, panel._level_btn, panel._find_btn]:
				assert(b.get_combined_minimum_size() == FrameConnectionPanel.BUTTON_SIZE, "%s: %s is %s" % [code, b.text, b.get_combined_minimum_size()])
				var text_w: float = b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
				assert(text_w <= 312.0, "%s: %d px of 312: %s" % [code, int(text_w), b.text])
		print("PAGE %s: %d px of 480, buttons %d px, font %d" % [code, int(page.get_combined_minimum_size().y), int(panel._find_btn.get_parent().get_combined_minimum_size().x), panel._find_btn.get_theme_font_size("font_size")])
		# The four buttons fit side by side, whatever the last one reads.
		for words in ["Find Stronger Node", "Looking for nodes...", "Switching nodes...", "Switched to a stronger node", "No stronger node found", "Couldn't switch nodes"]:
			main.search = words
			panel._refresh_nodes()
			assert(code == "en" or panel._find_btn.text != words, "%s: %s translated" % [code, words])
			var wide_row: float = panel._find_btn.get_parent().get_combined_minimum_size().x
			assert(wide_row <= 1352.0, "%s: the buttons need %d px of 1352: %s" % [code, int(wide_row), panel._find_btn.text])
		main.search = "Find Stronger Node"
		# Every line a panel can show, at its longest, on one line of a panel.
		var body: Label = panel._bodies["adapter"]
		for line in _longest_panel_lines():
			body.text = line
			assert(body.get_line_count() == 1, "%s: wraps in a panel: %s" % [code, line])
		# The line across the page and the notes line stay on one line too.
		var wide: Label = panel._carried_label
		var font: Font = wide.get_theme_font("font")
		var size := wide.get_theme_font_size("font_size")
		for line in _longest_wide_lines():
			var need := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			assert(need <= wide.size.x, "%s: %d px of %d across the page: %s" % [code, int(need), int(wide.size.x), line])
	Localization.apply("en")
	panel.refresh()
	# Only Wi-Fi arriving where the adapter is wanted: amber after three seconds, not at once.
	main.stream_backend.wifi_only = true
	panel.process(1.01)
	panel.process(1.01)
	panel.refresh()
	assert(panel._carrier == "wifi" and panel._shown["tone"] != FrameConnection.TONE_WARN)
	panel.process(1.01)
	panel.process(1.01)
	panel.refresh()
	assert(panel._shown["tone"] == FrameConnection.TONE_WARN)
	main.stream_backend.wifi_only = false
	panel.process(1.01)
	# Held half a second: the address shows, then goes.
	panel._hold_since = Time.get_ticks_msec() - 600
	panel.process(0.01)
	assert(panel._private_label.text.begins_with("PC address: 10.0.0.2:47989"), "with its port")
	panel.process(FrameConnectionPanel.PRIVATE_SECONDS)
	assert(not panel._private_label.text.contains("10.0.0.2"))
	# The connection drops for three seconds and comes back by itself: what was
	# lost before stays, what the pause stood for is added.
	var before: int = panel.info()["lost_60s"]
	main.session_lifecycle.reconnect_scheduled()
	main.is_streaming = false
	for second in 3:
		panel.process(1.01)
	main.is_streaming = true
	main.stream_backend.dropped = 0
	main.frame_gaps._found.append({"lost": true, "frames": 216, "seconds": 3.0})
	main.session_lifecycle.stream_started()
	panel.process(1.01)
	assert(before > 0 and panel.info()["lost_60s"] == before + 216 and panel.info()["late_60s"] == 0, str(panel.info()))
	for second in 5:
		panel.process(1.01)
	main.frame_gaps._found.append({"lost": false, "frames": 36, "seconds": 0.5})
	panel.process(1.01)
	assert(panel.info()["late_10s"] == 36 and panel.info()["lost_60s"] == before + 216)
	# Ended by hand: nothing is kept.
	main.session_lifecycle.show_server_selection()
	main.is_streaming = false
	panel.process(1.01)
	assert(panel.info()["lost_60s"] == 0 and panel.info()["late_60s"] == 0)
	main.is_streaming = true
	var main_text := FileAccess.get_file_as_string("res://main.gd")
	assert(main_text.contains("if not was_restarting and not came_back:"), "the menu stays open")
	panel._cycle_link()
	assert(panel._link_btn.text == "Stream Connection: Wi-Fi only")
	panel.set_active(false)
	assert(not page.visible)

static func _longest_panel_lines() -> Array:
	var out := []
	for key in ["Not connected", "Connected, on standby", "Connected, carrying the stream", "No figures yet",
			"The PC's adapter is not connected to the headset", "Connected, not used (this stream isn't through Meteor)",
			"Connected, not used (Stream Connection is Wi-Fi only)", "Connected, but nothing is arriving over it",
			"Name not known", "No PC used yet", "Not streaming", "No stream is running"]:
		out.append(Localization.t(key))
	out.append(Localization.t("Not heard from for %d s (unplugged or out of range?)") % 28)
	out.append(Localization.t("Through Nightfall Frame Meteor: %s") % Localization.t("yes"))
	out.append(Localization.t("Last PC: %s") % "DESKTOP-WWWWWWW")
	out.append(Localization.t("Stream Connection: %s") % "Adapter first")
	out.append(Localization.t("Network delay: %s") % Localization.t("not known"))
	out.append(Localization.t("Frames lost: %d in the last 10 s, %d in the last minute") % [888, 8888])
	out.append(Localization.t("Frames late: %d in the last 10 s, %d in the last minute") % [888, 8888])
	out.append(Localization.t("Band: %s") % Localization.t("not reported"))
	out.append(Localization.t("Signal: %s") % ("-88 dBm (%s)" % Localization.t("weak")))
	out.append(Localization.t("Speed: %s") % "2882 Mbit/s")
	return out

static func _longest_wide_lines() -> Array:
	var out := []
	for key in ["Carried by: Wi-Fi (the adapter's link needs Nightfall Frame Meteor on the PC)",
			"Carried by: Wi-Fi and the adapter together (each packet goes over both; the first copy to arrive is used)",
			"Carried by: the wireless adapter (Wi-Fi takes over if it falters)",
			"Carried by: Wi-Fi alone (the PC's adapter is not connected)",
			"Carried by: Wi-Fi alone (nothing is arriving over the adapter)",
			"Carried by: Wi-Fi (Stream Connection is set to Wi-Fi only)"]:
		out.append(Localization.t(key))
	var icon := Localization.t("Signal icon: %d of %d bars") % [1, 4]
	out.append(icon + Localization.t(", because %d frames were lost in the last 10 seconds") % 888)
	out.append(icon + Localization.t(", amber because only Wi-Fi is carrying the stream"))
	out.append(icon + Localization.t(", from the signal of the link carrying the stream"))
	out.append(Localization.t("PC address: %s") % "x.x.x.888:47989" + "  •  " + Localization.t("Wi-Fi network: %s") % "WWWWWWWWWWWWWWWWWWWWWWWW")
	return out

