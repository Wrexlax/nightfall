extends SceneTree
# 9y: Hide PC Cursor remembered (never starting hidden with Cursor Type: PC
# Cursor) and its crash-safe note; the Buttons tab's rows of four; Screen
# Size and Start Distance steps; the Picture sliders.

func _initialize() -> void:
	# Hide PC Cursor: the saved choice for Circle and Pointer; with PC
	# Cursor a choice of its own, which starts Off.
	var pc := SettingsController.PC_CURSOR_MODE
	assert(SettingsController.hidden_for(0, true, false) and SettingsController.hidden_for(1, true, false))
	assert(not SettingsController.hidden_for(pc, true, false), "PC Cursor: not hidden by the saved choice")
	assert(SettingsController.hidden_for(pc, false, true), "PC Cursor: hidden when chosen during the stream")
	assert(not SettingsController.hidden_for(0, false, true))
	var note := "user://test_pc_cursor_note.json"
	SettingsController.write_cursor_note(note, true, 3, 1000)
	assert(SettingsController.cursor_note_says_hidden(note, 3, 1100))
	assert(not SettingsController.cursor_note_says_hidden(note, 4, 1100), "another PC")
	assert(not SettingsController.cursor_note_says_hidden(note, 3, 1000 + SettingsController.CURSOR_RESTORE_SECONDS), "too long ago")
	SettingsController.write_cursor_note(note, false, -1, 0)
	assert(not FileAccess.file_exists(note), "shown again: the note goes")
	var code := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(code.contains("	cursor_type_changed(old_mode)"), "a switch of Cursor Type puts the cursor the new type's way")
	assert(code.contains('if _cursor_hidden_by == "shortcut" and main.is_streaming and main.stream_backend:\n\t\t_press_cursor_shortcut(false)'), "shown again at once on leaving a stream")
	# The PC's media keys through Meteor; holding the Menu and Keyboard
	# buttons like their icons; no long press on the panels themselves.
	for id in ButtonBindings.PC_MEDIA_KEYS:
		assert(ButtonBindings.ACTIONS[id][2] == "pc_media" and ButtonBindings.ACTIONS[id][3] == "media", id)
	assert(ButtonBindings.action_tip("pc_mute").contains("Nightfall Frame Meteor") and ButtonBindings.action_tip("win") == "Use this.")
	assert(not FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("_grab_reset_done"))
	assert(FileAccess.get_file_as_string("res://src/button_bindings.gd").contains("XRInteraction.LONG_PRESS_MS / 1000.0"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("right_ray.target_position = Vector3(0, 0, -FRAME_RAY_LENGTH)"))
	# The Buttons tab: every action of a section once, rows of at most four.
	for category in ["windows", "editing", "nightfall", "keys", "fkeys", "media", "mouse", "all"]:
		var seen := {}
		for row in ButtonBindings.category_rows(category):
			assert(row.size() >= 1 and row.size() <= 4, category)
			for id in row:
				assert(ButtonBindings.ACTIONS.has(id), id)
				assert(not seen.has(id), "%s twice" % id)
				seen[id] = true
				if category != "all":
					assert(ButtonBindings.ACTIONS[id][3] == category, "%s is not %s" % [id, category])
		for id in ButtonBindings.ACTIONS:
			var c: String = ButtonBindings.ACTIONS[id][3]
			if c == category or (category == "all" and c != "" and not c in ButtonBindings.PICKER_CATEGORIES):
				assert(seen.has(id), "%s missing from %s" % [id, category])
	assert(not ButtonBindings.ACTIONS.has("win_g") and not ButtonBindings.ACTIONS.has("win_alt_g"), "Game Bar items out")
	assert(UIController.ACTION_BTN_WIDTH * 4 + 36 <= 1352, "four fit the menu")
	# Screen Size: quarter metres from 2 m; no quarter skipped at 6 m.
	assert(is_equal_approx(SettingsController.snap_screen_width(9.13), 9.25))
	var reachable := {}
	for v in 101:
		reachable[snappedf(SettingsController.screen_width_from_slider(v, 6.0), 0.01)] = true
	var w := 2.0
	while w <= 17.0:
		assert(reachable.has(snappedf(w, 0.01)), "%.2f m at 6 m" % w)
		w += 0.25
	assert(SettingsController.screen_width_text(9.0) == "9.0 m" and SettingsController.screen_width_text(9.25) == "9.25 m")
	# Start Distance up to 10 m.
	assert(is_equal_approx(AppSettings.SCREEN_START_DISTANCE_MAX, 10.0))
	assert(is_equal_approx(SettingsController.start_distance_from_slider(100), 10.0))
	# Picture sliders: every step of the slider is a value, neutral at the mark.
	assert(SettingsController.brightness_from_slider(50) == 0 and SettingsController.brightness_from_slider(0) == -20 and SettingsController.brightness_from_slider(100) == 20)
	for pct in range(-20, 21, 2):
		assert(SettingsController.brightness_from_slider(SettingsController.brightness_to_slider(pct)) == pct, str(pct))
	for pct in range(50, 151, 5):
		assert(SettingsController.scale_from_slider(SettingsController.scale_to_slider(pct)) == pct, str(pct))
	assert(SettingsController.scale_from_slider(50) == 100)
	var saved := ConfigFile.new()
	var s := AppSettings.new()
	s.brightness_pct = 6
	s.contrast_pct = 115
	SettingsPersistence.write_app(saved, s)
	var back := AppSettings.new()
	SettingsPersistence.read_app(saved, back, true, [0, 1, 2, 3, 4, 5])
	assert(back.brightness_pct == 6 and back.contrast_pct == 115, "slider steps survive a restart")
	# The cursor layer grows past the default distance.
	assert(is_equal_approx(CompositionPointerLayers.far_cursor_scale(3.0), 1.0))
	assert(is_equal_approx(CompositionPointerLayers.far_cursor_scale(6.0), 1.0))
	assert(is_equal_approx(CompositionPointerLayers.far_cursor_scale(12.0), 2.0))
	assert(is_equal_approx(CompositionPointerLayers.far_cursor_scale(100.0), CompositionPointerLayers.CURSOR_MAX_GROWTH))
	# Cursor Size, 50% to 250%, 100% at the mark, saved.
	assert(SettingsController.cursor_size_from_slider(MenuSchema.CURSOR_SIZE_DETENT) == 100)
	assert(SettingsController.cursor_size_from_slider(0) == 50 and SettingsController.cursor_size_from_slider(100) == 250)
	for pct in range(50, 251, 10):
		assert(SettingsController.cursor_size_from_slider(SettingsController.cursor_size_to_slider(pct)) == pct)
	var cs := AppSettings.new()
	cs.frame_cursor_size_pct = 170
	var cfg := ConfigFile.new()
	SettingsPersistence.write_app(cfg, cs)
	var cs2 := AppSettings.new()
	SettingsPersistence.read_app(cfg, cs2, true, [0])
	assert(cs2.frame_cursor_size_pct == 170)
	# The lamp on the controllers in their layers: SteamVR's level, Soft's glow with it.
	var light_main := _LightMain.new()
	light_main.xr_camera = Node3D.new()
	light_main.add_child(light_main.xr_camera)
	var lit := ControllerLayers.new()
	lit.main = light_main
	lit._light_reaches_layer()
	var lamp: DirectionalLight3D = light_main.xr_camera.get_child(0)
	assert(is_equal_approx(lamp.light_energy, 0.75) and is_zero_approx(lit._layer_env().ambient_light_energy))
	lit.set_model_finish(2)
	assert(is_equal_approx(lit._layer_env().ambient_light_energy, ControllerLayers.SOFT_GLOW * 0.75))
	lit.free()
	light_main.free()
	# The click slop is about a degree of the view on the Frame.
	assert(XRInteraction.slop_px_for(6.0, 7.5, 1920.0) > 24.0 and XRInteraction.slop_px_for(6.0, 7.5, 1920.0) < 40.0)
	assert(XRInteraction.slop_px_for(12.0, 7.5, 1920.0) > XRInteraction.slop_px_for(6.0, 7.5, 1920.0) * 1.9)
	assert(FileAccess.get_file_as_string("res://src/button_bindings.gd").contains("main.xr_interaction.hold_cursor_for("))
	assert(FileAccess.get_file_as_string("res://main.gd").contains('["Off", "Low", "Medium", "Adaptive", "High"] if MenuSchema._IS_FRAME'))
	# The cursors off the screen grow too; the installer can skip models.
	var xi := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(xi.contains("main.contact_dot.scale = Vector3.ONE * _cursor_scale_at(hit_point)") and xi.contains("main.pointer_cursor.scale = Vector3.ONE * k"))
	var cpl := FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd")
	assert(cpl.contains("distance_scale = off_screen_cursor_scale(camera_position.distance_to(hit_point)) * size_scale"), "off the screen, every Cursor Type")
	assert(cpl.contains("var arrow := cursor_mode == 1 and (on_screen or MenuSchema._IS_FRAME)"), "Pointer is the arrow everywhere")
	var inst := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(inst.contains("none \"$none\" $on_none") and inst.contains('if [ "$WASKED" = none ]; then WANT=none'))
	# The cursor near a screen it misses; off the screen a steady look.
	var main_script = load("res://main.gd")
	var sz := Vector2(7.5, 4.22)
	assert(main_script.screen_margin_contains(Vector3(0, -2.11 - 0.3, 0), sz), "the icon strip under the screen")
	assert(main_script.screen_margin_contains(Vector3(3.75 + 0.1, 0, 0), sz), "just beside it")
	assert(not main_script.screen_margin_contains(Vector3(0, -2.11 - 1.0, 0), sz), "well below: no cursor")
	assert(not main_script.screen_margin_contains(Vector3(4.5, 0, 0), sz))
	assert(is_equal_approx(CompositionPointerLayers.off_screen_cursor_scale(6.0), 1.0))
	assert(is_equal_approx(CompositionPointerLayers.off_screen_cursor_scale(1.0), 0.4), "at arm's length: not huge")
	assert(is_equal_approx(CompositionPointerLayers.off_screen_cursor_scale(12.0), 2.0))
	# Steadied around the screen; Fix PC Cursor; the dashboard icon.
	var m9 := FileAccess.get_file_as_string("res://main.gd")
	assert(m9.contains('near["point"] = _steady_on_screen(near["point"], near["screen"])')) # Back onto the curve
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("func fix_pc_cursor() -> void:"))
	assert(FileAccess.file_exists("res://steam-frame/overlay/nightfall_overlay.cpp"))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/nightfall.sh").contains("nightfall-dashboard-icon-watch.service"))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/install.sh").contains('pkill -u "$(id -u)" -x nightfall-overl'))
	assert(Licences.names().has("OpenVR SDK"))
	# Steadied then put on the plane; holding Hide PC Cursor fixes it.
	assert(m9.contains('if device_is_steam_frame and not (t.role in [&"screen", &"panel"]):'), "one steadied point near the screen")
	assert(m9.contains('if t.role == &"screen_tab" and not device_is_steam_frame:'), "icons steadied on the Frame")
	assert(m9.contains('best["screen"] = s'), "near-screen result names its screen")
	xi = FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(xi.contains('if not near.is_empty(): pointer_screen = near["screen"]'), "gaps count as on the screen")
	var sc9 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc9.contains("_hold_to_fix_cursor(not hide, _cursor_hidden_by)"))
	assert(FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains("hide_icon();"))
	# The launcher keeps the library entry's id; autolaunch asked until known.
	assert(FileAccess.get_file_as_string("res://steam-frame/package/nightfall.sh").contains('printf \'%s\\n\' "$SteamAppId" > "$HERE/.steam_entry"'))
	assert(FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains("IsApplicationInstalled(APP_KEY)"))
	# Asked at every install (keep or remove); the dashboard kept closed for an icon start.
	var inst13 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(inst13.contains('ICON_YES_TEXT="Keep the icon"; ICON_NO_TEXT="Remove the icon"'))
	# The setting trick is gone (only putting it back stays); a watcher
	# service keeps the helper running; one copy at a time; two small scripts.
	var ov15 := FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp")
	assert(not ov15.contains("dash_setting_off_for_a_while"))
	assert(ov15.contains("flock(lock_fd, LOCK_EX | LOCK_NB)"))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/overlay/icon-service.sh").contains("WantedBy=default.target"))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/dashboard-icon.sh").contains("--only=icon"))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/speech-models.sh").contains("--only=speech"))
	assert(inst13.contains('ICON_Q="Keep Nightfall\'s icon in SteamVR\'s dashboard, even when Nightfall isn\'t running?\nYou can turn it off later in Nightfall: Advanced Settings > Dashboard Icon."'))  # wording
	assert(inst13.contains('--yes-label "Delete them" --no-label "Keep them"'))
	# "Back: the previous question"; the icon is acted on once all questions are answered.
	assert(inst13.contains('BACK_TEXT="Back: return to the previous question"'))
	assert(inst13.contains("(it may take a few seconds to appear)"))
	assert(FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains('"/art/capsule.png"'), "game page picture")
	var ov19 := FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp")
	assert(ov19.contains('binary_path_linuxarm64'), "manifest SteamVR on the Frame accepts")
	assert(ov19.contains('app/image?app_key=steam.app." << appid'), "tall picture by SteamVR's own address")
	assert(FileAccess.get_file_as_string("res://steam-frame/package/collect-steamos-logs.sh").contains("nightfall-last-run.txt"))
	# The library entry is "Nightfall (Unofficial Port)", renamed in place.
	assert(inst13.contains('NAME="Nightfall (Unofficial Port)"'))
	# Exit takes two presses on the Frame; one SteamVR entry, no hidden second one.
	var uic21 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(uic21.contains("main._ui_exit_btn.button_down.connect(_exit_pressed)"))
	assert(uic21.contains('btn.text = "Exit?"'))
	assert(not FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains("CAPSULE_KEY"))
	# SteamVR's request to close is heard; the Connection page is translated.
	var main22 := FileAccess.get_file_as_string("res://main.gd")
	assert(main22.contains("interface.instance_exiting.connect(_on_xr_instance_exiting)"))
	# "Already connecting" only from the third press of Connect.
	var ws23 := FileAccess.get_file_as_string("res://src/welcome_screen.gd")
	assert(ws23.contains("if _presses_in_flight >= QUIET_CONNECT_PRESSES:"))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/install.sh").contains('if [ -z "$ONLY" ] && pgrep -u "$(id -u)" -x Nightfall.arm64'), "no install over a running Nightfall")
	var inst24 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(inst24.contains("ShowIconsOnPushButtons=false") and not inst24.contains("$(kdialog --") and inst24.contains('XDG_CONFIG_HOME="$KD_CONF" kdialog "$@"'), "installer buttons without icons")
	# Trigger and grip held, the stick moves the grab up/down/left/right.
	assert(XRInteraction.stick_shift(0.1) == 0.0 and XRInteraction.stick_shift(1.0) == 1.0 and XRInteraction.stick_shift(-1.0) == -1.0)
	assert(XRInteraction.stick_shift(0.625) > 0.2 and XRInteraction.stick_shift(0.625) < 0.3, "half a push moves at a quarter of the speed")
	# Up across the view, from the thing's own up (lying down: a panel
	# above you facing down, its top edge toward your head's top).
	var lying := XRInteraction.view_up(Vector3(0, 0, -1), Vector3(0, 1, 0))
	assert(lying.is_equal_approx(Vector3(0, 0, -1)), "lying down: up is along the panel, not toward the ceiling")
	var tilted := XRInteraction.view_up(Vector3(0, 0.8, 0.6).normalized(), Vector3(0, -0.6, -0.8).normalized())
	assert(absf(tilted.dot(Vector3(0, -0.6, -0.8).normalized())) < 0.001, "never toward or away")
	# Background "Night Sky" on the Frame, drawn by NightSky.
	var main27 := FileAccess.get_file_as_string("res://main.gd")
	assert(main27.contains('"Data", "Night Sky", "Clear Night", "Nightfall", "", "", "", "", "", "", "", "", "", "", "", "", "Artemis", "Artemis Bright", "SteamVR"] if MenuSchema._IS_FRAME') and not main27.contains("Starbright") and not main27.contains("(test)"), "no trials: the ready-made sky's trial")
	var ns45 := FileAccess.get_file_as_string("res://src/night_sky.gd")
	assert(ns45.contains("uniform float soft") and ns45.contains('bake.set_shader_parameter("soft", 1.0)') and not ns45.to_lower().contains("steamvr") and not ns45.contains("_load_local"), "soft stars: the local background experiment gone")
	var sky_of: Script = load("res://main.gd")
	assert(sky_of.sky_variant(4) == 0 and sky_of.sky_variant(5) == 2 and sky_of.sky_variant(6) == NightSky.NIGHTFALL and sky_of.sky_variant(1) == -1)
	for none in range(7, 24):
		assert(sky_of.sky_variant(none) == -1, "no drawn sky for %d" % none)
	# Every background offered has a name, and every name belongs to one that is offered or drawn.
	var app27: Node = sky_of.new()
	var names27: Array = app27.background_labels
	app27.free()
	for mode27 in names27.size():
		assert((names27[mode27] != "") == (mode27 in [0, 1, 2, 3, 4, 5, 6, 19, 20, 21]), "names of the backgrounds: %d" % mode27)
	# The pictures shipped in the source are Artemis's own.
	for file27 in DirAccess.get_files_at("res://src/assets/sky"):
		assert(file27.begins_with("artemis_schluter"), "a sky picture nothing uses: %s" % file27)
	assert(NightSky._bake_shader().code.contains("uniform float extras") and NightSky._meteor_shader().code.contains("blend_premul_alpha"), "nebula, galaxy, shooting stars")
	assert(FileAccess.get_file_as_string("res://src/night_sky.gd").contains('bake.set_shader_parameter("extras", 1.0 if picture() in [0, 3] else 0.0)') and FileAccess.get_file_as_string("res://src/night_sky.gd").contains('bake.set_shader_parameter("galaxy", 0.0 if picture() == 1 else 1.0)'), "lights and nebula on Night Sky only; Clear Night keeps the galaxy")
	# Recenter puts an open menu back on its spot (open = ui_visible on the Frame).
	var main31 := FileAccess.get_file_as_string("res://main.gd")
	assert(main31.contains("\tif ui_panel_3d:\n\t\tif ui_visible:\n\t\t\treset_ui_position()") and not main31.contains("if ui_panel_3d.visible:\n\t\t\treset_ui_position()"))
	assert(NightSky._bake_shader().code.contains("uniform float subtle"), "the calm skies")
	assert(NightSky._bake_shader().code.contains("float ridge(") and NightSky._show_shader().code.contains("cull_front"))
	# Northern lights instead of the rayed glow; skies kept once drawn; smaller eye pictures under a sky.
	assert(NightSky._bake_shader().code.contains("northern lights") and not NightSky._bake_shader().code.contains("ray_mod"))
	assert(FileAccess.get_file_as_string("res://src/night_sky.gd").contains("static var _baked := {}"))
	var vk38 := FileAccess.get_file_as_string("res://src/virtual_keyboard.gd")
	assert(vk38.contains("func _mic_press() -> void:\n\tif _mic_uses_windows():") and vk38.contains("main.voice_typing == null or main.voice_typing.typer == null"), "Mic key falls back to Windows dictation")
	var sc42 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc42.contains("func cycle_mic_key_mode():\n\tif needs_speech_model():") and sc42.contains("main._ui_voice_ease_btn, main._ui_mic_key_btn]"), "Mic Key stays on Windows without a model")
	var sb46 := FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd")
	assert(sb46.contains("const FRAME_LAYER_CONTROLS := false") and sb46.contains("m.transparency = want") and not sb46.contains("m.layers = 0") and sb46.contains("_hide_scene_controls(screen, main.comp != null and main.comp.in_use)"), "scene controls unseen on the Frame")
	assert(FileAccess.get_file_as_string("res://src/welcome_screen.gd").contains('Localization.t("Unofficial Steam Frame Port") if MenuSchema._IS_FRAME'), "welcome subtitle")
	var tg49 := FileAccess.get_file_as_string("res://src/controller_tracking_guard.gd")
	assert(tg49.contains("static func _direction_only(") and tg49.contains("and not _left_alone(side) and _direction_only(node):"), "low confidence keeps pointing")
	assert(FileAccess.get_file_as_string("res://src/night_sky.gd").contains("_mip_task = WorkerThreadPool.add_task(_make_mipmaps"), "mipmaps for our skies")
	var ms51 := FileAccess.get_file_as_string("res://src/menu_schema.gd")
	assert(ms51.contains('[&"_ui_pt_btn", &"_ui_pt_fade_btn", &"_ui_bg_btn"]') and ms51.contains('[&"_ui_bg_btn", &"picture", &"PictureRow2"]') and not ms51.contains("_ui_pt_fade_with_btn"), "Passthrough, PT Fade and Background together")
	assert(NightSky._see_through_shader().code.contains("blend_premul_alpha") and NightSky._see_through_shader().code.contains("ALPHA = 0.0;"), "the sky over the room")
	assert(NightSky._bake_shader().code.contains("uniform float relief") and NightSky._bake_shader().code.contains("vec3 relief_mountains("), "mountains trial")
	assert(FileAccess.get_file_as_string("res://src/night_sky.gd").contains('bake.set_shader_parameter("relief", 1.0 if picture() == 0 else 0.0)'), "Night Sky has the mountains")
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").contains("if settings.background_mode is int and settings.background_mode >= 24:\n\t\tsettings.background_mode = 4"), "a saved trial reads as Night Sky (7 and 8 are trials again: 10 is Artemis (Real Sky))")
	var xi36 := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(xi36.contains("\t\t\t\t\telif main.device_is_steam_frame:\n\t\t\t\t\t\t_hold_panels_in_place()") and xi36.contains("func _end_grab() -> void:\n\t_release_held_panels()"), "Follow Off keeps menu and keyboard put")
	assert(NightSky._bake_shader().code.contains("vec3 aurora(vec3 d, vec3 h, float jitter)") and NightSky._bake_shader().code.contains("float aurora_shape("), "curtains in a 3D layer")
	var sc34 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc34.contains("const BG_RES_WIDTHS := ") and sc34.contains("and not _screen_drawn_in_scene()") and sc34.contains("xr.render_target_size_multiplier = _eye_picture_scale()"))
	assert(FileAccess.get_file_as_string("res://src/frame_connection.gd").contains('Localization.t("Carried by: Wi-Fi alone (the PC\'s adapter is not connected)")'))
	assert(inst13.contains("shortcuts.find(a=>a.display_name==='$OLD_NAME')"))
	assert(inst13.contains('[ "$(cat "$DEST/.steam_name" 2>/dev/null)" = "$NAME" ]'))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/uninstall.sh").contains("a.display_name==='$old_name'"))
	assert(not inst13.contains('asks again which speech models you want'))
	assert(inst13.contains('if [ "$WASKED" = back ]; then ask_icon; continue; fi'))
	assert(inst13.find("\napply_icon\n") > inst13.find('WANT="$(model_choice "$WLAST")"'))
	assert(inst13.find("\napply_icon\n") < inst13.find('fetch_model "the voice typing model"'))
	# The four arrows from one font (the down one alone came from the CJK subset).
	assert(FileAccess.get_file_as_string("res://tools/i18n/build_cjk_fonts.py").contains("\\u25BC\\u25B2\\u25C0\\u25B6"))
	# No dialog question line longer than about 80 characters.
	for line in inst13.split("\n"):
		if line.begins_with("It listens") or line.begins_with("You can change") or line.begins_with("On-headset voice"):
			assert(line.length() <= 90, "wrap: " + line)
	# No speech model: None, dimmed rows, a notice; the cursor keys get time to arrive.
	assert(SettingsController.NO_SPEECH_MODEL.contains("speech-models.sh"))
	var main_code2 := FileAccess.get_file_as_string("res://main.gd")
	assert(main_code2.contains("if settings_controller and settings_controller.restore_pc_cursor():\n\t\t_leaving_stream = true"))
	assert(FileAccess.get_file_as_string("res://src/button_bindings.gd").contains("_repeat_media_key(action_id, _media_gen)"))
	# `iw` never on the main thread (it held a frame 40 to 140 ms once
	# a minute); its answers come back as lines of their own.
	var nw := FileAccess.get_file_as_string("res://src/frame_network_watch.gd")
	assert(nw.count("OS.execute") == 1 and nw.contains("WorkerThreadPool.add_task(_run_iw.bind("))
	assert(main_code2.contains("_log_network(_network_watch.take_finished())"))
	var watch := FrameNetworkWatch.new()
	watch.adapter_line("lead: ")
	var got := PackedStringArray()
	for i in 300:
		got.append_array(watch.take_finished())
		if not got.is_empty():
			break
		OS.delay_msec(10)
	assert(got.size() >= 1 and got[0].begins_with("lead: adapter link"), "an answer comes back with its lead")
	# Ash, Snow and Data over the room with PT Fade (premultiplied, alpha 0).
	for f in ["warp", "snow", "datastream"]:
		var own: Shader = load("res://src/shaders/%s.gdshader" % f)
		var over: Shader = BackgroundManager.over_room_shader(own)
		assert(over.code.contains("blend_premul_alpha") and over.code.contains("uniform float fade") and over.code.strip_edges().ends_with("ALPHA = 0.0;\n}"), f)
		assert(not own.code.contains("blend_premul_alpha"), "the ordinary shader is untouched")
	var sc60 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc60.contains("main.bg_manager.set_over_room(fade if on and idx >= 0") and sc60.contains("main.bg_manager.set_over_room(-1.0)"))
	# The Frame's tab order (a trial); every tab still there once.
	var order: Array = MenuSchema.FRAME_TAB_ORDER
	assert(order.size() == MenuSchema._tab_buttons_in_original_order().size())
	assert(order.slice(0, 7) == [&"_tab_btn_display", &"_tab_btn_picture", &"_tab_btn_stream", &"_tab_btn_ai3d", &"_tab_btn_control", &"_tab_btn_buttons", &"_tab_btn_monitors"])
	# Snow's visibility box takes in the head (the emitter is 10 m up).
	assert(FileAccess.get_file_as_string("res://src/background_manager.gd").contains("particles.visibility_aabb = AABB(Vector3(-30, -140, -30), Vector3(60, 150, 60))"))
	assert(AABB(Vector3(-30, -140, -30), Vector3(60, 150, 60)).has_point(-Vector3(0, 10, 0)), "the head is inside it")
	# Passthrough set up again after the eye pictures change size.
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("create_timer(1.0).timeout.connect(_reapply_passthrough_after_resize)"))
	# The pointer reaches the corners of the largest, farthest screen allowed.
	var far_d: float = XRInteraction.GRAB_FARTHEST_SCREEN
	var far_w: float = VRScreen.max_width_at(far_d)
	var corner := Vector3(far_w / 2.0, far_w / 2.0 * 9.0 / 16.0, far_d).length()
	assert(load("res://main.gd").FRAME_RAY_LENGTH > corner * 1.2, "corners at %.1f m" % corner)
	# Shooting stars of every kind; low ones look farther away.
	seed(5)
	var low := NightSky.meteor_look(NightSky.KIND_ORDINARY, NightSky.METEOR_LOWEST)
	seed(5)
	var high := NightSky.meteor_look(NightSky.KIND_ORDINARY, 70.0)
	assert(low["length"] < high["length"] and low["bright"] < high["bright"] and low["arc"] < high["arc"], "a low one: smaller, fainter, slower")
	var fire := NightSky.meteor_look(NightSky.KIND_FIREBALL, 40.0)
	assert(fire["train"] and fire["seconds"] > 1.2 and NightSky.meteor_brightness(fire, fire["flare"]) > NightSky.meteor_brightness(fire, 0.4), "a fireball flares")
	assert(NightSky.meteor_brightness(high, 0.0) == 0.0 and NightSky.meteor_brightness(high, 1.0) == 0.0)
	assert(NightSky._train_shader().code.contains("blend_premul_alpha"))
	# Nightfall, Night Sky's picture with a meteor shower.
	var ns66 := NightSky.new()
	ns66.variant = NightSky.NIGHTFALL
	assert(ns66.picture() == 0, "shares Night Sky's picture")
	ns66.free()
	assert(FileAccess.get_file_as_string("res://src/night_sky.gd").contains("var count := 7 if variant == NIGHTFALL else 1"))
	# The train forms while the meteor flies.
	assert(FileAccess.get_file_as_string("res://src/night_sky.gd").contains("if has_train and f.t > TRAIN_FROM:"))
	# The controls layer's centre is on the viewer's side, one radius away.
	assert(FileAccess.get_file_as_string("res://src/composition_screen_controls.gd").contains("layer.global_position = screen.global_position + toward_viewer * screen._comp_cyl_radius"))
	# The great fireball: long, pulsing, a blue-green head and orange tail.
	var great := NightSky.meteor_look(NightSky.KIND_GREAT, 50.0)
	assert(great["seconds"] >= 4.0 and great["train"] and great["tail"] != great["head"])
	assert(NightSky.meteor_brightness(great, great["flare"]) > NightSky.meteor_brightness(great, great["flare"] - 0.1), "flares as it breaks up")
	assert(NightSky._train_shader().code.contains("uniform float wiggle") and NightSky._train_shader().code.contains("vec3 late = vec3(1.0, 0.45, 0.3);"))
	# A flat screen's controls on a flat layer.
	var csc := FileAccess.get_file_as_string("res://src/composition_screen_controls.gd")
	assert(csc.contains("OpenXRCompositionLayerQuad.new()") and csc.contains("var flat: bool = quad != null and (not curved or not cyl_ok)"))
	assert(NightSky._train_shader().code.contains("uniform float flare_t"), "uneven trains")
	# Background steps Black, Ash, Snow, Data, Clear Night, Night Sky, Nightfall
	# (the ready-made sky's trial, 7, right after Clear Night).
	var seq := [0]
	for k in load("res://main.gd").FRAME_BACKGROUND_ORDER.size():
		seq.append(SettingsController.next_background(seq[-1], 16, true))
	assert(seq == [0, 19, 20, 21, 2, 1, 3, 0], str(seq))   #  Black, Artemis, Snow, Ash, Data;
	assert(SettingsController.next_background(5, 10, true) == 0 and SettingsController.next_background(7, 10, true) == 0, "from a sky no longer offered: to the start")   # The start was 13: 0 again
	assert(SettingsController.next_background(3, 4, false) == 0)
	# A curved screen is a curved layer (a trial).
	var clm := FileAccess.get_file_as_string("res://src/composition_layer_manager.gd")
	assert(clm.contains("const FRAME_CURVED_LAYER := false") and clm.contains("func _match_layer_kind(s: VRScreen) -> void:"))
	# The controls layer logs how it is shown; the icon's panel without its black background.
	assert(FileAccess.get_file_as_string("res://src/composition_screen_controls.gd").contains("[CONTROLS] %s: %s; the grab bar's copy in the 3D scene: %s"))
	assert(FileAccess.file_exists("res://steam-frame/package/overlay/panel.png"))
	assert(FileAccess.get_file_as_string("res://steam-frame/build-frame.sh").contains("mv \"$OUT/overlay/panel.png\" \"$OUT/overlay/panel-$BUILD.png\""), "a panel name per build")
	# One picture, one layer; scene copies hidden only while the layer shows.
	var csc74 := FileAccess.get_file_as_string("res://src/composition_screen_controls.gd")
	assert(not csc74.contains("quad.set_layer_viewport(screen.comp_corner_viewport)") and csc74.contains("other.set_layer_viewport(null)") and csc74.contains("_hide_scene_copies(screen, true, corners_3d)"))
	# No tab strip on the Frame; a handed-over picture is resized for a frame.
	var csc76 := FileAccess.get_file_as_string("res://src/composition_screen_controls.gd")
	assert(csc76.contains("func _tab_strip(screen: VRScreen):") and csc76.contains("screen.comp_corner_viewport.size += Vector2i(0, 1)"))
	assert(FileAccess.get_file_as_string("res://src/composition_screen_controls.gd").contains("var wanted := SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED"), "earlier undone")
	# Shooting stars and trains add light without boxing out the room.
	for sh in [NightSky._meteor_shader(), NightSky._train_shader()]:
		assert(sh.code.contains("blend_premul_alpha") and sh.code.contains("ALPHA = 0.0;") and not sh.code.contains("blend_add"))
	# The main screen's controls layer always submitted; Icon Backdrop on by default.
	assert(not FileAccess.get_file_as_string("res://main.gd").contains("		primary_screen if device_is_steam_frame else null)"), "an earlier build's always-on layer undone")
	assert(not FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("[REVEAL]"), "an earlier build's reveal log removed")
	# Pointing near the bar shows it; it stays up longer on the Frame;
	# curved screens use the flat controls layer (no cylinder layers in SteamVR),
	# with their corners kept in the 3D scene.
	var band := ScreenShortcutBar.reveal_band(Vector2(4.0, 2.25), -1.2)
	assert(band.has_point(Vector2(0.0, -1.2)) and band.has_point(Vector2(0.9, -1.15)) and band.has_point(Vector2(0.0, -1.14)))
	assert(not band.has_point(Vector2(0.0, -1.0)), "on the screen is the screen")
	assert(not band.has_point(Vector2(1.5, -1.2)) and not band.has_point(Vector2(0.0, -1.5)))
	assert(ScreenShortcutBar.FRAME_HIDE_DELAY_SECONDS > ScreenShortcutBar.HIDE_DELAY_SECONDS)
	var xi81 := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(xi81.contains("var band_screen := _screen_with_bar_near(get_active_raycast())"))
	var csc81 := FileAccess.get_file_as_string("res://src/composition_screen_controls.gd")
	assert(csc81.contains("var corners_3d: bool = frame and curved and not cyl_ok") and csc81.contains("rect.visible = artwork_visible and not corners_3d"))
	# Put Down Pointer (Hidden by default): with Stays the pointer
	# keeps working (with PC Cursor only the PC's cursor lets go); with Hidden no cursor.
	assert(AppSettings.new().put_down_pointer == AppSettings.PUT_DOWN_DIMMED) # Dim by default
	var cfg82 := ConfigFile.new()
	var st82 := AppSettings.new()
	st82.put_down_pointer = AppSettings.PUT_DOWN_STAYS
	SettingsPersistence.write_app(cfg82, st82)
	assert(cfg82.get_value("controller", "put_down_pointer", 0) == 2)
	var main82 := FileAccess.get_file_as_string("res://main.gd")
	assert(main82.contains("if put_down and settings.put_down_pointer != AppSettings.PUT_DOWN_STAYS:") and main82.contains("var asleep := pointer_put_down_hidden()"))
	assert(FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd").contains("func set_dimmed(on: bool) -> void:"))
	assert(FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("if main.settings.put_down_pointer == AppSettings.PUT_DOWN_STAYS and bool(main._hand_put_down.get(_active_hand, false)):"))
	assert(FileAccess.get_file_as_string("res://src/menu_schema.gd").contains("&\"toggle_put_down_pointer\", _IS_FRAME"))
	# Waking starts the cursor afresh where the controller points
	# (with Hide; Dimmed keeps Cursor Steady while asleep).
	var main83 := FileAccess.get_file_as_string("res://main.gd")
	assert(main83.contains("woken.force_raycast_update()") and main83.contains("		if not dimmed and not hidden_follows:\n			_reset_steady_filter()"))
	# Dimmed glides on when woken; a leap to another surface starts
	# Cursor Steady again; Cursor Follow Off holds with PC Cursor too.
	assert(main83.contains("if not resting and settings.put_down_pointer != AppSettings.PUT_DOWN_DIMMED:\n		_reset_steady_filter()"))
	assert(main83.contains("(raw - _steady_raw_hit).length() > STEADY_JUMP_M") and load("res://main.gd").STEADY_JUMP_M >= 0.2)
	assert(FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("	return main.settings.cursor_follow\n"))
	assert(main83.contains("and (xr_interaction == null or xr_interaction.is_cursor_following())"))
	# Gentler bend; a short, bright end where the meteor burned out.
	assert(NightSky.TRAIN_WIGGLE_GREAT < 0.1 and NightSky.TRAIN_WIGGLE_FIREBALL < NightSky.TRAIN_WIGGLE_GREAT)
	# Brightest at the flare, faint after it; the meteor goes on fainter and smaller.
	assert(NightSky._train_shader().code.contains("ends *= mix(1.0, 0.08, smoothstep(flare_t, flare_t + 0.025, p));"))
	var g85 := NightSky.meteor_look(NightSky.KIND_GREAT, 50.0)
	var after: float = minf(g85["flare"] + 0.1, 0.88)
	assert(NightSky.meteor_brightness(g85, after) < NightSky.meteor_brightness(g85, g85["flare"]) * 0.5)
	assert(NightSky.meteor_size(g85, after) < 0.75 and NightSky.meteor_size(g85, 0.2) == 1.0)
	# Touch VR Cursor; the cursor beside a screen is its on-screen size.
	assert(FileAccess.get_file_as_string("res://src/menu_schema.gd").contains("&\"_ui_put_down_btn\", \"Touch VR Cursor\", \"Dim\""))
	var cpl86 := FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd")
	assert(cpl86.contains("distance_scale = far_cursor_scale(size_screen_distance) * size_scale"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("				native_ai_cursor_offset,\n				size_screen_distance)"))
	# Curved Screen: Layer draws the curve sharp, each eye's view on a flat layer.
	assert(AppSettings.new().frame_curved_layer == false)
	var pts := FrameSharpCurve.outline_points(Vector2(4.0, 2.25), 7.0)
	assert(pts.size() == 10 and absf(pts[4].z) < 0.0001 and pts[0].z > 0.25, "edges come toward the viewer")
	# A point on the plane lands where it is.
	var on := FrameSharpCurve.onto_plane(Vector3(0.1, 0.0, 3.0), Vector3(1.0, 0.5, 0.0), Vector3.ZERO, Vector3(0, 0, 1))
	assert(on.distance_to(Vector3(1.0, 0.5, 0.0)) < 0.0001)
	# A point in front of the plane lands farther out, seen from the middle.
	var out := FrameSharpCurve.onto_plane(Vector3(0, 0, 3.0), Vector3(1.0, 0.0, 0.5), Vector3.ZERO, Vector3(0, 0, 1))
	assert(out.x > 1.15 and absf(out.z) < 0.0001)
	var fr := FrameSharpCurve.frustum_for(Vector3(0.5, -0.2, 2.0), 3.0, 0.05)
	assert(absf(fr[0] - 0.075) < 0.0001 and (fr[1] as Vector2).distance_to(Vector2(-0.0125, 0.005)) < 0.00001)
	assert(FileAccess.get_file_as_string("res://src/shaders/stereo_screen_core.gdshaderinc").contains("instance uniform int view_override = -1;"))
	# Fixed picture size; this frame's eyes; the sky's smaller pictures with the sharp curve.
	var fsc88 := FileAccess.get_file_as_string("res://src/frame_sharp_curve.gd")
	assert(fsc88.contains("var px_w := clampi(int(round(base.x * PICTURE_SCALE / 32.0)) * 32, 256, 4096)") and fsc88.contains("eyes.append(head * (_last_head.affine_inverse() * stale))"))
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("if main.get(\"frame_sharp_curve\") != null and main.frame_sharp_curve.active:"))
	assert(FrameSharpCurve.PICTURE_SCALE == 1.0, "smaller sharp-curve pictures")
	# Curved Resolution raised the eye pictures while curved: retired, Render Resolution alone decides.
	var sc90 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc90.contains("return base * (_sky_scale_now() if sky_scale_on else 1.0) * _scene_scale()") and not sc90.contains("CURVE_RES_WIDTHS"))
	# The sharp-layer trial not offered; the background in the log.
	assert(FrameSharpCurve.OFFERED == false)
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("main._log(\"[BACKGROUND] %s\""))
	assert(FileAccess.get_file_as_string("res://steam-frame/package/share_log.py").contains("follow(argv[2], argv[3:])"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("FileAccess.open(\"user://steam_app_id\", FileAccess.WRITE)"), "app number for the installer")
	assert(FileAccess.get_file_as_string("res://src/composition_layer_manager.gd").contains("[COMP] curved (cylinder) layers: %s by SteamVR"), "curved layer check logged")
	assert(FileAccess.get_file_as_string("res://src/composition_layer_manager.gd").contains("curved_layer = FRAME_CURVED_LAYER or curved_layers_offered"), "curved layers where offered")
	# No "Close desktop" at all, so nothing in the installer can restart Steam.
	var sh97 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(not sh97.contains("close_desktop") and not sh97.contains("steam.service") and sh97.contains("No \"Close desktop\" button:"))
	# The last window's list (Done, Resolution, Speech models, Dashboard icon), --only=resolution,
	# and the SteamVR settings readers' Python indented again (lost in an earlier build: always "not set").
	assert(sh97.contains('--default done --menu "$(kd_text "$text")" "${items[@]}"') and sh97.contains('items=(done "Done")') and not sh97.contains('items+=(resolution "Resolution")') and sh97.contains('items+=(icon "Dashboard icon")'))
	assert(sh97.contains("--only=icon|--only=speech|--only=resolution|--only=idle) ONLY=") and sh97.contains("--set-settings-bool power.pauseCompositorOnStandby") and sh97.contains("resolution|speech|icon|idle) bash") and sh97.find("idle_check() {") < sh97.find("# --only: a short window") and sh97.contains('elif [ "$ONLY" = resolution ]; then'))
	# The uninstaller mentions that setting when it is off, and never changes it.
	var un97 := FileAccess.get_file_as_string("res://steam-frame/package/uninstall.sh")
	assert(un97.contains('[ "$(idle_pause)" = off ] && idle_msg=') and un97.contains("under Startup / Shutdown.") and not un97.contains("set-settings"))
	assert(sh97.find("set_resolution() {") < sh97.find("# --only: a short window"), "the resolution helpers come before the --only window")
	assert(sh97.contains('try:\n    value = json.load(open(sys.argv[1]))') and sh97.contains('try:\n    block = json.load(open(sys.argv[1]))'))
	assert(not sh97.contains('try:\nvalue = ') and not sh97.contains('try:\nblock = '))
	# "Currently set resolution" only when there is one; the icon question has nothing preselected
	# until answered; Advanced Settings > Dashboard Icon does what the installer does.
	var sh98 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	# The resolution isn't asked any more (1728 on a first install, kept after).
	assert(not sh98.contains("Currently set resolution") and sh98.contains('[ -z "$RES_WANT" ] && RES_WANT=keep') and not sh98.contains("not set (the default of SteamVR)"))
	assert(sh98.contains('case "${ICON_ANSWER:-$ICON_LAST}" in yes) ICON_ON_YES=on ;; no) ICON_ON_NO=on ;; esac') and sh98.contains("Please choose one."))
	assert(sh98.contains("Advanced Settings > Dashboard Icon") and not sh98.contains("Run dashboard-icon.sh in Nightfall's folder"))
	var sc98 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc98.contains("func toggle_dashboard_icon()") and sc98.contains('path_join("overlay/icon-service.sh"), "on" if on else "off"'))
	var ms98 := FileAccess.get_file_as_string("res://src/menu_schema.gd")
	assert(ms98.contains('&"toggle_dashboard_icon", _IS_FRAME and SettingsController.dashboard_icon_offered()'))
	assert(not SettingsController.dashboard_icon_offered(), "no helper next to the test's Godot")
	# The Headset page (FrameHeadset works out what it says).
	# Colours by the nearest chip's room to its own limit (amber within 8, red within 2), white otherwise, also when cool.
	assert(FrameHeadset.tone(49.0, 46.0) == FrameHeadset.TONE_NORMAL and FrameHeadset.tone(81.0, 29.0) == FrameHeadset.TONE_NORMAL, "a 90 Hz run (processor 81 of 110) stays white")
	assert(FrameHeadset.tone(-1.0, 999.0) == FrameHeadset.TONE_NONE)
	# A colour once shown is kept 2 degrees past its edge, so a reading at an edge doesn't flicker.
	# White under the limits (the graphics chip at 87 or 93 C is ordinary running); amber while the
	# headset slows a chip for heat, or the graphics chip is at its slow-down point; red within 5 of where
	# the system steps in harder.
	var none := FrameHeadset.TONE_NONE
	assert(FrameHeadset.tone(87.0, 8.0) == FrameHeadset.TONE_NORMAL and FrameHeadset.tone(93.0, 2.0, none, false, 17.0) == FrameHeadset.TONE_NORMAL)
	assert(FrameHeadset.tone(88.0, 7.0, none, true, 22.0) == FrameHeadset.TONE_WARM, "slowed: amber whatever the number")
	var kept := FrameHeadset.TONE_NORMAL
	var seen := []
	for room in [0.4, -0.2, 0.6, 1.9, 2.3, 0.5]:
		kept = FrameHeadset.tone(95.0 - room, room, kept, false, room + 15.0)
		seen.append(kept == FrameHeadset.TONE_WARM)
	assert(seen == [false, true, true, true, false, false], "amber at the slow-down point, kept until 2 clear of it: %s" % [seen])
	assert(FrameHeadset.tone(105.5, 4.5, none, true, 4.5) == FrameHeadset.TONE_HOT and FrameHeadset.tone(96.0, 14.0, none, false, 14.0) == FrameHeadset.TONE_NORMAL, "a processor core at 96 of 110 is ordinary")
	assert(FrameHeadset.tone(104.0, 6.0, FrameHeadset.TONE_HOT, false, 6.0) == FrameHeadset.TONE_HOT and FrameHeadset.tone(102.0, 8.0, FrameHeadset.TONE_HOT, false, 8.0) == FrameHeadset.TONE_NORMAL)
	assert(FrameHeadset.tone(50.0, 45.0, none, true, 60.0) == FrameHeadset.TONE_WARM, "slowed while cool still shows amber")
	assert(FileAccess.get_file_as_string("res://src/frame_headset_panel.gd").contains('FrameHeadset.tone(hottest, room, _tone_was, bool(_now.get("slowed_shown", false)), float(_now.get("hard_room_c", 999.0)))'))
	assert(FileAccess.get_file_as_string("res://src/frame_headset.gd").contains('Localization.t("Processor usage: %d%%")'), "\"usage\", the usual word (it was \"busy\")")
	assert(FrameHeadset.nearest_limit([[80.0, 95], [92.0, 110], [-1.0, 110]]) == [80.0, 15.0], "graphics 80 (15 left) is nearer its limit than processor 92 (18 left)")
	assert(FrameHeadset.nearest_limit([[85.0, 95], [109.0, 110]]) == [109.0, 1.0] and FrameHeadset.nearest_limit([]) == [-1.0, 999.0])
	assert(is_equal_approx(FrameHeadset.fill(30.0), (95.0 - 30.0 - 30.0) / 70.0) and FrameHeadset.fill(999.0) == 0.0)
	# A straight line through the last 3 minutes, shown after 2 1/4; steady within 1 C a minute.
	# The last minute (was three), shown after 45 seconds, sooner when plain.
	assert(is_nan(FrameHeadset.trend_per_minute([[0.0, 50.0], [15.0, 50.5], [30.0, 51.0]])), "no trend before 45 s")
	assert(is_equal_approx(FrameHeadset.trend_per_minute([[0.0, 50.0], [15.0, 50.5], [30.0, 51.0], [45.0, 51.5]]), 2.0))
	assert(is_equal_approx(FrameHeadset.trend_per_minute([[0.0, 99.0], [20.0, 80.0], [40.0, 80.2], [60.0, 80.4], [80.0, 80.6]]), 0.6), "only the last minute counts")
	assert(FrameHeadset.trend_text(0.8) == "Steady" and FrameHeadset.trend_text(1.6) == "Rising 1.6 °C a minute" and FrameHeadset.trend_text(-1.6) == "Falling 1.6 °C a minute")
	assert(FrameHeadset.trend_text(1.4) == "Steady" and FrameHeadset.trend_text(1.4, FrameHeadset.trend_state(1.4, 1)) == "Rising 1.4 °C a minute", "a margin: rising from 1.5, kept down to 0.6")
	assert(FrameHeadset.trend_state(0.7, 1) == 1 and FrameHeadset.trend_state(0.5, 1) == 0 and FrameHeadset.trend_state(-0.7, -1) == -1 and FrameHeadset.trend_state(-1.4, 0) == 0)
	assert(FrameHeadset.trend_text(NAN) == "Rising or falling: shown after 45 seconds")
	# A real case: level at 71, then up to 79 in 20 seconds, one reading a second.
	var jump169: Array = []
	for i in 61:
		jump169.append([float(i), 71.0 if i < 40 else 71.0 + minf(8.0, (i - 40) * 0.4)])
	assert(FrameHeadset.trend_state(FrameHeadset.trend_per_minute(jump169)) == 1, "a quick climb reads as rising: %s" % FrameHeadset.trend_per_minute(jump169))
	# Sooner when it is plain. Readings every 5 seconds that jump
	# half a degree either way from one to the next (the 10-second
	# average is followed now, not the raw hottest sensor, which jumped 2).
	var warming: Array = []
	var level: Array = []
	var drifting: Array = []
	for i in 13:
		var jump := 0.5 if i % 2 == 0 else -0.5
		warming.append([i * 5.0, 45.0 + i * 5.0 * 7.0 / 60.0 + jump])
		level.append([i * 5.0, 60.0 + jump])
		drifting.append([i * 5.0, 60.0 + i * 5.0 * 1.5 / 60.0 + jump])
	var early := FrameHeadset.trend_per_minute(warming.slice(0, 8))
	assert(not is_nan(early) and absf(early - 7.0) < 2.5, "warming up 7 degrees a minute shows within 40 seconds: %s" % early)
	assert(is_nan(FrameHeadset.trend_per_minute(level.slice(0, 8))), "level but jumpy: not called steady or rising this early")
	assert(is_nan(FrameHeadset.trend_per_minute(drifting.slice(0, 8))), "a slow drift waits for the full time")
	assert(is_nan(FrameHeadset.trend_per_minute(warming.slice(0, 4))), "nothing before 20 seconds")
	assert(is_equal_approx(FrameHeadset.recent_mean([[0.0, 70.0], [5.0, 80.0], [10.0, 82.0], [12.0, 84.0]], 10.0), 82.0))
	assert(FrameHeadset.load_percent(PackedInt64Array([100, 0, 100, 700, 100]), PackedInt64Array([150, 0, 150, 790, 110])) == 50)
	assert(FrameHeadset.parse_stat_line("cpu  4705 0 1381 99 3").size() == 5 and FrameHeadset.parse_stat_line("cpu0 1 2 3").is_empty())
	var mem99 := FrameHeadset.memory_gb("MemTotal:       16777216 kB\nMemFree: 1 kB\nMemAvailable:   11534336 kB\n")
	assert(is_equal_approx(mem99[0], 5.0) and is_equal_approx(mem99[1], 16.0))
	assert(is_equal_approx(FrameHeadset.hours_left(true, 32.0, 16.0), 2.0) and FrameHeadset.hours_left(false, 32.0, 16.0) < 0.0)
	var sec99 := FrameHeadset.sections({"gpu_c": 78.4, "gpu_slows_c": 95, "cpu_c": 74.0, "cpu_limit_c": 110, "memory_c": 63.0, "trend": 1.6, "watts": 16.3, "percent": 87, "status": "discharging", "hours_left": 2.15, "ranges": {"gpu": [44.0, 78.4], "cpu": [49.0, 96.2], "battery": [23.0, 31.0]}})
	assert(sec99["temps"].has("Processor: 74 °C (limit 110 °C)") and sec99["temps"].has("Memory: 63 °C") and sec99["power"].has("Power draw: 16.3 W"))
	var plugged99 := FrameHeadset.sections({"watts": 0.7, "watts_minute": 0.8, "percent": 100, "status": "full"})
	assert(plugged99["power"] == ["Plugged in: power use is shown when unplugged", "Battery: 100%, full"], "no watts while plugged in")
	assert(not sec99.has("note"), "no note under the panels")
	assert(sec99["temps"][0] == "Graphics chip: 78 °C (slows down near 95 °C)" and sec99["temps"][-1] == "Rising 1.6 °C a minute")
	assert(sec99["power"].has("Battery: 87%, discharging") and sec99["power"].has("About 2 h 9 min left at this rate"))
	# The session's coolest and hottest for each part, a line each.
	assert(sec99["session"] == ["Graphics chip: 44–78 °C", "Processor: 49–96 °C", "Battery: 23–31 °C"] and sec99["chips"].is_empty(), str(sec99["session"]))
	var hp109 := FileAccess.get_file_as_string("res://src/frame_headset_panel.gd")
	assert(hp109.contains('for part in ["gpu", "cpu", "memory", "battery"]:') and hp109.contains("func _note_range(part: String, c: float)"))
	assert(FrameHeadset.sections({})["temps"] == ["No temperatures can be read"])
	var uic99 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(uic99.contains("const HEADSET_PAGE := 10") and uic99.contains("headset_btn.button_down.connect(toggle_headset_page)") and uic99.contains('HEADSET_PAGE: return "Headset"'))
	# List windows get left-aligned rich text; the last window is short; the resolution text redone.
	var sh100 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(sh100.contains("kd_text() {") and sh100.contains('--default done --menu "$(kd_text "$text")"'))
	assert(not sh100.contains('--radiolist "$text"') and not sh100.contains('--radiolist "$q"'), "every list window's text is given as rich text")
	assert(sh100.contains('local text="$LAST_TEXT"') and not sh100.contains('local text="$SUMMARY'))
	assert(FileAccess.get_file_as_string("res://src/menu_schema.gd").contains("How sharp the things Nightfall draws itself are, such as a 3D Scene screen."))  # 
	# Models checked once are remembered; a window for the steps after the questions; the PC note back on the last page.
	var sh101 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(sh101.contains("model_ok() {") and sh101.contains('model_ok "$WSMALL" "$WSMALL_SHA1" && HAVE_SMALL=true') and sh101.contains('model_remember "$file" "$sha1"'))
	assert(not sh101.contains('[ "$(sha1sum "$WSMALL" | cut'), "no slow check of an installed model at every install")
	assert(sh101.contains('progress_start "Finishing the install.') and sh101.contains("    progress_stop   # one window at a time"))
	# That window's bar only shows the installer is busy; it sat at 30 or 60.
	assert(sh101.count('Finishing the install. Please wait." 0') == 3 and not sh101.contains("carries on by itself") and not sh101.contains("progress_set 30") and not sh101.contains("progress_set 60") and sh101.contains('--progressbar "$1" "${2:-100}"'))
	assert(sh101.contains("Nightfall Frame Meteor on the PC is optional but highly recommended. It adds:") and sh101.rfind("On your PC, have a streaming host running") > sh101.find("LAST_TEXT="))
	# Power monitor rails, heat slowdown line, fan, heat popup, Heat Warning switch.
	var g102 := FramePowerWatch.group_rails({"vph": 14.8, "apc0": 1.0, "apc1": 1.5, "apc2": 0.6, "gfx": 2.4, "nsp1": 0.05, "nsp2": 0.05, "bob": 0.3})
	assert(is_equal_approx(g102["total"], 14.8) and is_equal_approx(g102["cpu"], 3.1) and is_equal_approx(g102["gpu"], 2.4) and is_equal_approx(g102["ai"], 0.1))
	assert(FramePowerWatch.group_rails({"vph": 10.0, "apc0": 1.0})["cpu"] < 0.0, "a missing cluster makes the processor's figure unknown")
	assert(FramePowerWatch.describe_rails(g102) == "headset 14.8 W (processor 3.1, graphics chip 2.4, AI chip 0.1)" and FramePowerWatch.describe_rails({"total": -1.0}) == "")
	var s102 := FrameHeadset.sections({"slowed_gpu": false, "slowed_cpu": false, "gpu_c": 70.0, "fan_rpm": 3120, "rail_now": g102, "rail_minute": 14.6, "percent": 100, "status": "full"})
	assert(s102["temps"][0] == "All systems nominal" and s102["temps"].has("Fan: 3120 rpm"))
	assert(s102["power"][0] == "Power draw: 14.8 W (plugged in: main power line only)" and s102["power"][1] == "Last minute: 14.6 W on average" and s102["power"][2] == "Processor 3.1 W, graphics chip 2.4 W, AI chip 0.1 W", "power use plugged in, from the rails")
	assert(not s102["power"].has("Plugged in: power use is shown when unplugged"))
	assert(FrameHeadset.sections({"slowed_gpu": true, "slowed_cpu": false})["temps"][0] == "Slowed down for heat: graphics chip")
	assert(FrameHeadset.slowed_parts(true, true) == "graphics chip and processor" and FrameHeadset.slowed_parts(true, false) == "processor")
	assert(FrameHeadset.heat_warning_text(true).contains("AI 3D quality") and FrameHeadset.heat_warning_text(false).contains("frame rate"))
	var pan102 := FileAccess.get_file_as_string("res://src/frame_headset_panel.gd")
	assert(pan102.contains("const WARN_REARM_SECONDS := 600.0") and pan102.contains('type.begins_with("cpufreq-cpu")') and pan102.contains('type.begins_with("devfreq-") and type.contains("gpu")'))
	assert(pan102.contains("if not _warned and _warning_on():"), "one popup a slowdown, and only with Heat Warning on")
	assert(AppSettings.new().frame_heat_warning == false, "off by default")
	# Unplugged, the battery's figure (the whole draw), with the power monitor's breakdown.
	var s103 := FrameHeadset.sections({"watts": 15.0, "watts_minute": 14.8, "rail_now": FramePowerWatch.group_rails({"vph": 12.0, "apc0": 0.7, "apc1": 0.7, "apc2": 0.6, "gfx": 1.9, "nsp1": 0.25, "nsp2": 0.25}), "percent": 40, "status": "discharging"})
	assert(s103["power"][0] == "Power draw: 15.0 W" and s103["power"][1] == "Last minute: 14.8 W on average" and s103["power"][2] == "Processor 2.0 W, graphics chip 1.9 W, AI chip 0.5 W")
	# The charge-based percentage beside the battery's own, to find which Steam's menu shows.
	assert(FramePowerWatch.describe({"percent": 64, "status": "discharging", "watts": 15.0, "charge_percent": 71.2}) == "battery 64%, discharging, 15.0 W")
	# The sensor files are read on a worker thread, never on the drawing
	# thread (an earlier reads held up frames).
	var pan103 := FileAccess.get_file_as_string("res://src/frame_headset_panel.gd")
	var drawing := ""
	for name in ["func _apply(raw", "func _apply_power(raw", "func _apply_all(raw"]:
		var at := pan103.find(name)
		drawing += pan103.substr(at, pan103.find("\nfunc ", at + 5) - at)
	assert(drawing.length() > 1500 and not drawing.contains("_read(") and not drawing.contains("file_text(") and not drawing.contains("_hottest_of(") and not drawing.contains("_energy_wh()"), "no file reads in _apply")
	var proc := pan103.substr(pan103.find("func process(delta"), 1200)
	assert(proc.contains("if not _take_readings():") and not proc.contains("_read_power()") and not proc.contains("_read_all()"))
	var p103 := FrameHeadsetPanel.new(null, null)
	p103._start_reading(true)
	while not WorkerThreadPool.is_task_completed(p103._task):
		OS.delay_msec(5)
	var raw103: Dictionary = p103._pending
	assert(raw103.get("full", false) and raw103.has("stat") and p103._looked, "the worker read this machine's files")
	assert(p103._take_readings() and p103._task == -1 and p103._pending.is_empty(), "taken on the drawing thread")
	p103._start_reading(false)
	p103.finish()
	assert(p103._task == -1)
	var pw103 := FramePowerWatch.new()
	pw103.sample()
	assert(pw103._task >= 0, "the power log's reading runs on a worker")
	pw103.finish()
	assert(not pw103.line().is_empty())
	var pws := FileAccess.get_file_as_string("res://src/frame_power_watch.gd")
	var add103 := pws.substr(pws.find("func _add(raw"), pws.find("## The line for the log") - pws.find("func _add(raw"))
	assert(not add103.contains("file_text(") and not pws.substr(pws.find("func line()"), 400).contains("read(_folder)"))
	# A silent adapter's last signal and speed are not shown (they read as current).
	var quiet104 := {"streaming": true, "adapter_known": true, "adapter_joined": true, "adapter_quiet_ms": 12400, "adapter_dbm": -48, "adapter_mbit": 1200}
	assert(FrameConnection.sections(quiet104)["adapter"].size() == 1, "only the not-heard line")
	quiet104["adapter_quiet_ms"] = 300
	assert(FrameConnection.sections(quiet104)["adapter"].size() == 3, "heard from: signal and speed")
	var order105: Array = load("res://main.gd").FRAME_BACKGROUND_ORDER
	assert(order105 == [0, 19, 20, 21, 2, 1, 3] and SettingsPersistence.FRAME_BACKGROUNDS_OFFERED == [0, 1, 2, 3, 19, 20, 21], "Black, Artemis, Snow, Ash, Data")
	assert(FileAccess.get_file_as_string("res://export_presets.cfg").contains("licences/*.txt,src/assets/sky/artemis_schluter*.bin\""), "only Schlüter's pictures go in the package")
	var was_frame114: bool = MenuSchema._IS_FRAME
	MenuSchema._IS_FRAME = true
	for saved114 in [[4, 0], [5, 0], [6, 0], [7, 0], [8, 0], [9, 19], [10, 19], [12, 19], [13, 19], [14, 19], [15, 19], [16, 19], [17, 19], [18, 19], [19, 19], [20, 20], [21, 21], [22, 20], [23, 20], [24, 0], [1, 1], [2, 2], [3, 3], [0, 0]]:   # Every moon sky reads as Artemis (19);
		var config114 := ConfigFile.new()
		var source114 := AppSettings.new()
		source114.background_mode = saved114[0]
		SettingsPersistence.write_app(config114, source114)
		var loaded114 := AppSettings.new()
		SettingsPersistence.read_app(config114, loaded114, true, [0, 6, 7])
		assert(loaded114.background_mode == saved114[1], "a saved sky that is held back reads as Black: %s gave %s" % [saved114, loaded114.background_mode])
	MenuSchema._IS_FRAME = was_frame114
	# Artemis, a ready-made sky: shipped pictures, read on a worker thread, never drawn on the headset.
	var artemis105 := NightSky.READY_ARTEMIS_SCHLUTER
	var ns105 := NightSky.new()
	var lines105: Array = []
	ns105.log_to = func(line: String) -> void: lines105.append(line)
	for store105 in [NightSky._baked, NightSky._bands, NightSky._caps]:
		store105.erase(artemis105)
	ns105.show_sky(artemis105)
	assert(ns105.picture() == artemis105 and ns105._viewport == null, "nothing is drawn for it")
	assert(ns105._sphere != null and not ns105._sphere.visible and ns105._mip_task >= 0, "hidden until the pictures are in")
	assert(ns105.get_child_count() == 1 and ns105.get_child(0) == ns105._sphere, "no shooting stars on the Moon: only the sky's sphere")
	assert(ns105._show_mat.shader.code == NightSky._show_shader(true, true, true).code, "shown with its band and its cap")
	for i in range(6000):
		if WorkerThreadPool.is_task_completed(ns105._mip_task):
			break
		OS.delay_msec(5)
	ns105._finish_mipmaps()
	assert(ns105._sphere.visible, "shown once read")
	for part in [["sky", NightSky._baked], ["band", NightSky._bands], ["cap", NightSky._caps]]:
		var tex105: ImageTexture = part[1].get(artemis105)
		assert(tex105 != null and ns105._show_mat.get_shader_parameter(part[0]) == tex105 and tex105.get_image().has_mipmaps(), "%s: on the sphere, with its smaller copies" % part[0])
	ns105.set_see_through(0.5)
	assert(ns105._show_mat.shader.code == NightSky._see_through_shader(true, true, true).code and ns105._show_mat.get_shader_parameter("band") != null and ns105._show_mat.get_shader_parameter("cap") != null, "the band and the cap stay when the sky goes over the room")
	ns105.set_see_through(-1.0)
	assert(lines105.size() == 1 and lines105[0].begins_with("[SKY] ready-made picture shown"), "one line for the log")
	ns105.hide_sky()
	ns105.show_sky(artemis105)
	assert(ns105._sphere.visible and ns105._mip_task < 0, "picked again: at once")
	ns105.hide_sky()
	ns105.free()
	var band105 := NightSky.read_ready_made(NightSky.READY_BANDS[artemis105])
	var cap105 := NightSky.read_ready_made(NightSky.READY_CAPS[artemis105])
	assert(band105 != null and band105.get_size() == Vector2i(8192, 384), "its horizon band reads: twice as sharp")
	assert(cap105 != null and cap105.get_size() == Vector2i(2048, 2048), "the picture of the sky overhead reads")
	assert(is_equal_approx((NightSky.BAND_BOTTOM - NightSky.BAND_TOP) * 4096.0, 384.0) and is_equal_approx(NightSky.BAND_TOP, 0.5 - 336.0 / 4096.0), "the band lies where it was cut from")
	var plain_show := NightSky._show_shader().code
	var band_show := NightSky._show_shader(true).code
	assert(not plain_show.contains("band") and not plain_show.contains("cap") and not plain_show.contains("vertex") and plain_show.contains("ALBEDO = texture(sky, UV).rgb;"), "the drawn skies are shown plain")
	assert(band_show.contains("uniform sampler2D band") and band_show.contains("ALBEDO = with_band(UV);") and band_show.contains("0.41796875"), "the band is laid over the sky")
	assert(NightSky._see_through_shader(true).code.contains("ALBEDO = with_band(UV) * fade;"), "over the room too")
	# The sky overhead as its own picture, so stars near the top stay points.
	var cap_show := NightSky._show_shader(false, true).code
	assert(cap_show.contains("uniform sampler2D cap") and cap_show.contains("dir = VERTEX;") and cap_show.contains("ALBEDO = with_cap(texture(sky, UV).rgb, dir);"), "laid over the sky by the direction looked in")
	assert(cap_show.contains("%.8f" % NightSky.CAP_ANGLE) and cap_show.contains("%.8f" % sin(deg_to_rad(52.0))) and cap_show.contains("%.8f" % sin(deg_to_rad(58.0))), "40 degrees from overhead, faded in from 52 to 58 degrees up")
	assert(NightSky._show_shader(true, true).code.contains("ALBEDO = with_cap(with_band(UV), dir);"), "over the band too")
	assert(NightSky._see_through_shader(false, true).code.contains("ALBEDO = with_cap(texture(sky, UV).rgb, dir) * fade;"), "and when the sky is over the room")
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").contains("settings.background_mode >= 24:"), "a saved 9 to 19 is kept")
	assert(FileAccess.get_file_as_string("res://steam-frame/package/NOTICE-earth.txt").contains("Credit: NASA/NOAA/GOES Project"), "the Earth's picture is credited")
	# The headset's depth model is chosen as a size (Quality) and a chip (Runs On).
	var SC := SettingsController
	assert(SC.frame_depth_size_of(2) == 512 and SC.frame_depth_size_of(3) == 512 and SC.frame_depth_size_of(4) == 256 and SC.frame_depth_size_of(7) == 384 and SC.frame_depth_size_of(8) == 672)
	assert(SC.frame_depth_size_of(0) == 512 and SC.frame_depth_size_of(1) == 256, "the old ZipDepth choices count as the EdgePad files of their size")
	assert(SC.frame_depth_model_on_graphics(2) and SC.frame_depth_model_on_graphics(6) and SC.frame_depth_model_on_graphics(8) and not SC.frame_depth_model_on_graphics(3) and not SC.frame_depth_model_on_graphics(5))
	var all113 := [2, 3, 4, 5, 6, 7, 8]
	assert(SC.frame_depth_sizes_offered(2, all113) == [6, 7, 2, 8], "the graphics chip: 256, 384, 512, 672")
	assert(SC.frame_depth_sizes_offered(3, all113) == [4, 5, 3], "the processor: 256, 384, 512")
	assert(SC.frame_depth_other_chip(2, all113) == 3 and SC.frame_depth_other_chip(3, all113) == 2 and SC.frame_depth_other_chip(4, all113) == 6 and SC.frame_depth_other_chip(7, all113) == 5)
	assert(SC.frame_depth_other_chip(8, all113) == 3, "672 is on the graphics chip only: the processor's nearest is 512")
	assert(SC.frame_depth_other_chip(3, [3, 4, 5]) == -1, "a build with no graphics-chip model: nothing to change to")
	assert(SC.frame_depth_other_chip(4, [2, 3, 4, 5]) == 2, "only the 512 on the graphics chip (as in an earlier build): the nearest there")
	assert(SC.next_frame_depth_choice(false, false, 2, [6, 7, 2, 8]) == 8 and SC.next_frame_depth_choice(false, false, 8, [6, 7, 2, 8]) == 6)
	assert(SC.next_frame_depth_choice(true, true, 2, [4, 5, 3]) == 4 and SC.next_frame_depth_choice(true, false, 3, [4, 5, 3]) == SC.MODEL_METEOR)
	var sc113 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc113.contains('return "Graphics Chip" if frame_depth_on_graphics() else "Processor"') and sc113.contains('return "PC (Meteor)"'))
	# Runs On is one button for the three places: the PC (when Meteor offers depth), the graphics chip, the processor.
	var place := func(offered: bool, selected: bool, model: int, present: Array) -> Array:
		var n: Dictionary = SC.next_frame_depth_place(offered, selected, model, present)
		return [n["place"], n["model"]]
	assert(place.call(true, true, 2, all113) == [SC.FRAME_PLACE_GRAPHICS, 2] and place.call(true, false, 2, all113) == [SC.FRAME_PLACE_PROCESSOR, 3] and place.call(true, false, 3, all113)[0] == SC.FRAME_PLACE_PC)
	assert(place.call(false, false, 3, all113) == [SC.FRAME_PLACE_GRAPHICS, 2] and place.call(false, false, 8, all113) == [SC.FRAME_PLACE_PROCESSOR, 3], "without Meteor: chip to chip, 672 to 512")
	assert(place.call(true, true, 5, all113) == [SC.FRAME_PLACE_GRAPHICS, 7], "leaving the PC: the size last used on the headset, on the graphics chip")
	assert(place.call(false, false, 4, [3, 4, 5]) == [SC.FRAME_PLACE_PROCESSOR, 4], "nowhere else to go: it stays")
	assert(place.call(true, false, 4, [3, 4, 5])[0] == SC.FRAME_PLACE_PC and place.call(true, true, 4, [3, 4, 5]) == [SC.FRAME_PLACE_PROCESSOR, 4])
	assert(sc113.contains("var next := next_frame_depth_place(offered, meteor_depth_selected(), frame_depth_model(), frame_depth_present())"))
	assert(sc113.contains("main.settings.frame_depth_model = next_frame_depth_choice(false, false, frame_depth_model(), frame_depth_sizes_offered(frame_depth_model(), frame_depth_present()))"), "Quality: sizes only")
	var ui113 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui113.contains('make_option_btn("Runs On" if main.device_is_steam_frame else "Type", "GPU")') and ui113.contains("model_disabled = disabled or main.settings.host.ai_3d_speed == 0 or main.settings_controller.meteor_depth_selected()"))
	for tip113 in [UIController.FRAME_DEPTH_CHIP_TIP, UIController.frame_depth_quality_tip("Headset: Fine 672"), UIController.frame_depth_quality_tip("Headset: Light 256")]:
		assert(tip113.split("\n").size() <= 2)
	var eng113 := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/frame_depth_engine.cpp")
	assert(eng113.contains('{ "edgepad-256-gpu", "EdgePad 256 on the graphics chip", "zipdepth_edgepad_256", 256, 256, true, true, "zipdepth_edgepad_384" }'))
	assert(eng113.contains('{ "edgepad-672-gpu", "EdgePad 672x384 on the graphics chip", "zipdepth_wide_672x384", 672, 384, true, true, "zipdepth_wide_512x288" }'))
	var sums113 := FileAccess.get_file_as_string("res://steam-frame/depth-models-gpu.sha256") + FileAccess.get_file_as_string("res://steam-frame/depth-models.sha256")
	for f113 in ["zipdepth_edgepad_256.ncnn.param", "zipdepth_edgepad_384.ncnn.param", "zipdepth_edgepad_384.ncnn.bin", "zipdepth_wide_672x384.ncnn.param"]:
		assert(sums113.contains("  " + f113), f113)
	assert(not sums113.contains("zipdepth_512x288_fp16.tflite") and not sums113.contains("zipdepth_256_int8dr.tflite"), "the two ZipDepth files are no longer shipped")
	# The Headset page stacks each column on its own, so This Session
	# follows Power (it waited for the longer Temperatures and was cut off).
	var p115 := FrameHeadsetPanel.new(null, null)
	var page115 := p115.build_page()
	var columns115: HBoxContainer = page115.get_child(0)
	assert(page115.get_child_count() == 1 and columns115.get_child_count() == 2, "one row of two columns")
	var right115: VBoxContainer = columns115.get_child(1)
	assert(right115.get_child(0).get_child(1) == p115._bodies["power"] and right115.get_child(1).get_child(1) == p115._bodies["session"], "This Session right under Power")
	assert(columns115.get_child(0).get_child(1).get_child(1) == p115._bodies["chips"] and p115._bodies.size() == 4)
	page115.free()
	p115.finish()
	# The keyboard's picture is drawn for a few frames after a change and
	# about ten times a second otherwise; never "draw once" (a new picture for
	# SteamVR every time).
	var kb115 := VirtualKeyboard.new(KbOwner115.new())
	kb115.viewport = SubViewport.new()
	var modes115 := []
	for i in 90:
		kb115._pace_picture()
		modes115.append(kb115.viewport.render_target_update_mode)
	assert(not modes115.has(SubViewport.UPDATE_ONCE), "only every frame or not drawn")
	assert(modes115.slice(0, 9).count(SubViewport.UPDATE_ALWAYS) == 9, "drawn while just opened")
	var idle115: int = modes115.slice(20).count(SubViewport.UPDATE_ALWAYS)
	assert(idle115 >= 6 and idle115 <= 9, "about ten times a second when nothing happens (%d in 70 frames)" % idle115)
	kb115._apply_hover_states()
	kb115._pace_picture()
	assert(kb115.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "drawn after a change")
	kb115.viewport.free()
	kb115.free()
	# Log lines without a call stack on the Frame; the temporary log
	# lines gone; the [CONTROLS] limit back; the preset cards rebuilt only on a
	# change; the menu's opening timed.
	var main115 := FileAccess.get_file_as_string("res://main.gd")
	var log115 := main115.substr(main115.find("func _log(msg: String):"), 900)
	assert(log115.contains("printerr(\"WARNING: NF: %s\" % msg)") and log115.contains("push_warning(\"NF: %s\" % msg)"))
	assert(main115.contains("[UI] opening the menu took %.1f ms"))
	assert(not ButtonBindings._RAW_ACTIONS.has("primary_touch") and ButtonBindings._RAW_ACTIONS.has("trigger_click"))
	assert(FileAccess.get_file_as_string("res://src/composition_screen_controls.gd").contains("_log_lines >= 60"))
	assert(not FileAccess.get_file_as_string("res://src/frame_headset_panel.gd").contains("battery reports"))
	var ui115 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui115.contains("if key == _preset_row_key and not even_if_unchanged:"))
	# The earlier parking code is gone; closing hides the layers again
	# (engine patch 0005 keeps their swapchains while hidden).
	assert(FrameEngine.HIDDEN_LAYERS_KEEP_SWAPCHAIN == 5 and FrameEngine.level_of("nightfall5") == 5)
	assert(not FileAccess.get_file_as_string("res://src/composition_panel_layers.gd").contains("PARKED_SIZE"))
	var cp124 := CompositionPanelLayers.new()
	var origin124 := Node3D.new()
	root.add_child(origin124)
	var vp124 := SubViewport.new()
	root.add_child(vp124)
	cp124.setup_ui(origin124, vp124, Vector2(1.4, 0.7))
	assert(not cp124.ui_layer.visible, "not shown before the menu first opens")
	cp124.show_ui(null)
	assert(cp124.ui_layer.visible)
	cp124.hide_ui()
	assert(not cp124.ui_layer.visible, "closed: hidden")
	var kbvp124 := SubViewport.new()
	root.add_child(kbvp124)
	cp124.setup_keyboard(origin124, kbvp124, Vector2(1.04, 0.35))
	var kb124 := KbStub116.new()
	origin124.add_child(kb124)
	kb124.add_child(kb124.mesh_instance)
	kb124.visible = true
	cp124.sync_transforms(null, kb124)
	assert(cp124.keyboard_layer.visible)
	kb124.visible = false
	cp124.sync_transforms(null, kb124)
	assert(not cp124.keyboard_layer.visible, "keyboard closed: hidden")
	origin124.free()
	vp124.free()
	kbvp124.free()
	# The menu's picture is paced like the keyboard's.
	var main116 := FileAccess.get_file_as_string("res://main.gd")
	var proc116 := main116.substr(main116.find("func _process(delta):"), 700)
	assert(proc116.contains("\n\t_pace_menu_picture()\n") and main116.contains("const MENU_PICTURE_IDLE_EVERY := 9"))
	var pace116 := main116.substr(main116.find("func _pace_menu_picture()"), 700)
	assert(not pace116.contains("UPDATE_ONCE"))
	assert(FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("main.wake_menu_picture()"))
	# Depth goes to SteamVR with the eye pictures, on Linux (the Frame) only.
	var godot118 := FileAccess.get_file_as_string("res://project.godot")
	assert(godot118.contains("openxr/submit_depth_buffer.linux=true") and not godot118.contains("openxr/submit_depth_buffer=true"))
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("[PICTURE] depth handed to SteamVR with the eye pictures: %s"))
	assert(ProjectSettings.get_setting_with_override("xr/openxr/submit_depth_buffer") == OS.has_feature("linux"), "on where the engine reads it, on Linux")
	# Frame synthesis's state is logged. off again (SteamVR's
	# compositor died twice when the app closed with it on).
	assert(not godot118.contains("openxr/extensions/frame_synthesis"))
	assert(not ProjectSettings.get_setting_with_override("xr/openxr/extensions/frame_synthesis"))
	var sc119 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc119.contains("[PICTURE] frame synthesis: %s") and sc119.contains("func frame_synthesis_state() -> String:"))
	# Rebuilding the eye pictures for foveation sets passthrough up again.
	var fov119 := sc119.substr(sc119.find("func apply_foveation()"), 2600)
	var rebuild119 := fov119.find("xr.render_target_size_multiplier = _eye_picture_scale()")
	assert(rebuild119 > 0 and fov119.find("_reapply_passthrough_after_resize", rebuild119) > rebuild119)
	# No audio device listing in the stream library (it named the headphones).
	assert(not FileAccess.get_file_as_string("res://addons/nightfall-stream/src/audio/miniaudio_backend.cpp").contains("AUDIO-NODES"))
	# Engine patch 0006 frees the old eye swapchains before making new ones.
	var patch120 := FileAccess.get_file_as_string("res://steam-frame/engine/0006-free-old-swapchains-first.patch")
	assert(patch120.contains("stall_for_previous_frames") and patch120.contains("OpenXRSwapChainInfo::free_queued();") and patch120.contains("openxr_frame_synthesis_extension.cpp"))
	assert(FrameEngine.level_of("nightfall6") == FrameEngine.OLD_SWAPCHAINS_FREED_FIRST)
	# Full size up to 2000 wide, half above, and half above 90 Hz. Background Resolution instead
	# (Auto: at most 1728, 1512 at 120 Hz, 1296 at 144 Hz; never wider than the scene; never softer as the scene gets sharper).
	# Steps 1296 to 2640, Auto 2640 at 72 Hz, Full gone.
	assert(SettingsController.sky_eye_scale_for(1728) == 1.0 and SettingsController.sky_eye_scale_for(1728, 72.0) == 1.0)
	assert(SettingsController.bg_width_for(0, 3408, 72.0) == 2640 and SettingsController.bg_width_for(0, 2160, 72.0) == 2160)
	assert(SettingsController.bg_width_for(0, 3408, 90.0) == 1728 and SettingsController.bg_width_for(0, 2160, 90.0) == 1728 and SettingsController.bg_width_for(0, 1440, 90.0) == 1440)
	assert(SettingsController.bg_width_for(0, 3408, 120.0) == 1512 and SettingsController.bg_width_for(0, 3408, 144.0) == 1296)
	assert(SettingsController.bg_width_for(1, 3408, 90.0) == 1296 and SettingsController.bg_width_for(4, 3408, 144.0) == 2640, "a chosen width is kept at any rate")
	assert(SettingsController.BG_RES_LABELS == ["Auto", "1296", "1728", "2160", "2640"] and SettingsController.BG_RES_WIDTHS.max() == 2640 and not SettingsController.BG_RES_LABELS.has("Full"))
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").contains('"frame_bg_res2"'))
	assert(SettingsController.sky_eye_scale_for(0) == 0.5, "unknown width: the cheaper size")
	var last157 := 0
	for w157 in [1728, 2160, 2640, 3024, 3408]:
		var bw157 := SettingsController.bg_width_for(0, w157, 90.0)
		assert(bw157 >= last157, "the background never gets softer as Render Resolution goes up")
		last157 = bw157
	assert(AppSettings.new().frame_bg_res == 0)
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("main.display_refresh_rate = best\n\t# The sky's picture size depends on the rate (half above 90 Hz).\n\tupdate_sky_eye_scale()"))
	# The slow-down line is held 15 s after the brakes were last on.
	var hp123 := FileAccess.get_file_as_string("res://src/frame_headset_panel.gd")
	assert(hp123.contains("const SLOWED_HOLD_SECONDS := 15.0") and hp123.contains("_now[\"slowed_gpu\"] = t < _gpu_slowed_until"))
	# No lambdas handed to the worker pool (an uncollected one crashed
	# every exit), and main's heat-limits task is collected at exit.
	var main124 := FileAccess.get_file_as_string("res://main.gd")
	assert(not main124.contains("WorkerThreadPool.add_task(func"))
	assert(main124.contains("\t_collect_heat_limits_task(true)\n") and main124.contains("_read_heat_limits.bind(_cost_system.thermal_root)"))
	for path in ["res://src/frame_headset_panel.gd", "res://src/frame_power_watch.gd", "res://src/frame_connection_panel.gd", "res://src/frame_network_watch.gd", "res://src/night_sky.gd"]:
		assert(not FileAccess.get_file_as_string(path).contains("WorkerThreadPool.add_task(func"), path)
	# Right-hand Shift, Ctrl and Alt are marked for the stream library.
	var kb125 := FileAccess.get_file_as_string("res://src/virtual_keyboard.gd")
	assert(VirtualKeyboard.RIGHT_SIDE_KEY == 1 << 30)
	assert(kb125.contains("var right: bool = key_data[\"k\"] in MODIFIERS and seen_in_row.has(key_data[\"k\"])"))
	assert(kb125.contains("code = code | RIGHT_SIDE_KEY") and kb125.contains("_mod_right[key_code] = _last_key_right"))
	var ev125 := InputEventKey.new()
	ev125.keycode = KEY_SHIFT
	ev125.location = KEY_LOCATION_RIGHT
	assert(InputHandler.stream_code_of(ev125) == (KEY_SHIFT | (1 << 30)))
	ev125.location = KEY_LOCATION_LEFT
	assert(InputHandler.stream_code_of(ev125) == KEY_SHIFT)
	ev125.keycode = KEY_A
	ev125.location = KEY_LOCATION_RIGHT
	assert(InputHandler.stream_code_of(ev125) == KEY_A)
	assert(FileAccess.get_file_as_string("res://addons/nightfall-stream/src/input/input_bridge.cpp").contains("case KEY_SHIFT: return 0xA1;"))
	# The locked gamepad icon keeps the sharp controls layer.
	# And an always-shown bar too.
	var sb127 := FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd")
	assert(sb127.contains("func layer_kept_screen() -> VRScreen:") and sb127.contains("	if bar_always(main.primary_screen):\n		return main.primary_screen"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("screen_shortcuts.layer_kept_screen() if screen_shortcuts else null)"))
	# The earlier flicker test is gone (the flicker stayed with every-frame drawing).
	assert(not FileAccess.get_file_as_string("res://main.gd").contains("pictures_paced"))
	# A held-and-released Shift, Ctrl or Alt is a press on its own.
	var kb126 := FileAccess.get_file_as_string("res://src/virtual_keyboard.gd")
	assert(VirtualKeyboard.MOD_HOLD_MS == 400 and kb126.contains("if (_mod_used_held[key_code] or held_long) and not _mod_locked[key_code]"))
	# The key watch names no letters, and keys are let go while hidden.
	assert(InputHandler.key_log_name(KEY_SPACE) == "Space" and InputHandler.key_log_name(KEY_SHIFT | VirtualKeyboard.RIGHT_SIDE_KEY) == "Right Shift")
	assert(InputHandler.key_log_name(KEY_A) == "a letter, number or symbol key" and InputHandler.key_log_name(KEY_7) == "a letter, number or symbol key")
	assert(FileAccess.get_file_as_string("res://src/stream_backend.gd").contains("key_watch.call(keycode, action)"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("stream_backend.key_watch = input_handler.note_key"))
	assert(FileAccess.get_file_as_string("res://src/frame_session_watch.gd").contains("main.input_handler.release_host_inputs()"))
	# Stick scrolling wakes the menu's picture; the bar is coloured after the settings load.
	var xi128 := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	var scroll128 := xi128.substr(xi128.find("func _ui_stick_scroll()"), 1600)
	assert(scroll128.contains("sc.scroll_vertical -= whole") and scroll128.contains("main.wake_menu_picture()"))
	var main128 := FileAccess.get_file_as_string("res://main.gd")
	var post128 := main128.substr(main128.find("func _init_post_xr():"), 500)
	assert(post128.find("state_manager.load_state()") < post128.find("screen_shortcuts.refresh_visuals(scr)"))
	# Hide Screens On/Off on a button; screens and their layers out of sight, not saved.
	assert(ButtonBindings.ACTIONS.has("hidescreens") and ButtonBindings.ACTIONS["hidescreens"][2] == "hidescreens")
	var main129 := FileAccess.get_file_as_string("res://main.gd")
	assert(main129.contains("func set_screens_hidden(value: bool) -> void:") and main129.contains("comp.available)) and not screens_hidden,"))
	assert(main129.contains("_hide_screen_collisions(s)") and main129.contains("comp.switch_to_comp_layer()"))
	assert(FileAccess.get_file_as_string("res://src/button_bindings.gd").contains("main.set_screens_hidden(not main.screens_hidden)"))
	# The per-frame parts are measured and logged once a second.
	assert(main129.contains("[FRAME-PARTS] main's ms a frame") and main129.count("\t_part(\"") + main129.count("\t\t_part(\"") >= 19)
	# FrameTimeProbe: scripts, physics, drawing and pictures per frame, once a second.
	var probe130 := FileAccess.get_file_as_string("res://src/frame_time_probe.gd")
	assert(probe130.contains("[FRAME-TIME] ms a frame (slowest)") and probe130.contains("RenderingServer.frame_pre_draw.connect(_draw_began)"))
	assert(probe130.contains("_mark(-1000000, _scripts_began)") and probe130.contains("_mark(1000000, _scripts_ended)"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("_frame_time_probe.log_second()"))
	# Drawing on Godot's separate render thread on the Frame (a test).
	assert(FileAccess.get_file_as_string("res://project.godot").contains("driver/threads/thread_model.linux=2"))
	# With the separate render thread, no drawing-time questions (they make the threads wait).
	var main131 := FileAccess.get_file_as_string("res://main.gd")
	var cost131 := main131.substr(main131.find("func _sample_frame_cost() -> void:"), 700)
	assert(cost131.contains("if render_thread_separate:") and cost131.find("return") < cost131.find("viewport_get_measured_render_time_gpu"))
	assert(FileAccess.get_file_as_string("res://src/frame_time_probe.gd").contains("if main.render_thread_separate:\n\t\treturn # asking makes the threads wait"))
	# The uploader and the connection wait for their queued render-thread work before they go.
	var up132 := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/texture_uploader.cpp")
	var dtor132 := up132.substr(up132.find("TextureUploader::~TextureUploader()"), 1200)
	assert(dtor132.contains("rs->is_on_render_thread()") and dtor132.find("cleanup();") < dtor132.find("rs->force_sync();"))
	assert(FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/stream_connection.cpp").contains("rs->force_sync();"))
	# The repeat detector names only runs that can be heard; main logs its parts' slowest.
	var ar132 := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/audio/audio_renderer.cpp")
	assert(ar132.contains("that can be heard") and ar132.contains("if (rpeak > 0.003f)"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("shown.append(\"slowest: \" + \", \".join(named))"))
	# The VR cursor takes the PC's cursor's shape, as Meteor tells it (0.9.0-sf24).
	assert(MeteorClient.parse_cursor_answer("{\"cursor\": \"resize-we\"}") == "resize-we")
	for bad133 in ["{}", "{\"cursor\": 3}", "{\"cursor\": \"\"}", "{\"cursor\": \"Arrow\"}", "{\"cursor\": \"a/b\"}", "not json"]:
		assert(MeteorClient.parse_cursor_answer(bad133) == "")
	assert(MeteorClient.cursor_shape_url("10.0.0.2", 47984, "resize-we") == "http://10.0.0.2:47900/meteor/cursor?seen=resize-we")
	assert(PcCursorShapes.drawn("link") == "link" and PcCursorShapes.drawn("hidden") == "arrow" and PcCursorShapes.drawn("help") == "help" and PcCursorShapes.drawn("other") == "arrow")
	assert(PcCursorShapes.hot_spot("resize-ns") == Vector2(0.5, 0.5) and PcCursorShapes.hot_spot("busy").length() < 0.15 and PcCursorShapes.hot_spot("arrow").length() < 0.15)
	var rs133 := FileAccess.get_file_as_string("res://meteor/src/cursor_shape.rs")
	var names133 := rs133.substr(rs133.find("pub const NAMES"))
	names133 = names133.substr(names133.find("["), names133.find("];") - names133.find("[")).replace("\n", " ")
	var told133 := 0
	for part in names133.split("\""):
		if part.length() > 1 and part.strip_edges() == part and not ("[" in part or "," in part or ";" in part or ":" in part):
			told133 += 1
			assert(part in ["arrow", "hidden", "other"] or PcCursorShapes.texture(part) != null, part)
	assert(told133 >= 13)
	assert(StreamManager.tells_cursor_shape({"fixes": ["media-keys", "cursor-shape"]}, "10.0.0.2"))
	assert(not StreamManager.tells_cursor_shape({"fixes": ["media-keys"]}, "10.0.0.2") and not StreamManager.tells_cursor_shape({"fixes": ["cursor-shape"]}, ""))
	assert(PcCursorWatch.wanted_for(true, true, 1, true))
	assert(not PcCursorWatch.wanted_for(true, true, 0, true) and not PcCursorWatch.wanted_for(true, true, 1, false) and not PcCursorWatch.wanted_for(false, true, 1, true) and not PcCursorWatch.wanted_for(true, false, 1, true))
	var cp133 := FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd")
	assert(cp133.contains("var shape := PcCursorShapes.drawn(screen_shape) if on_screen else handle_shape") and cp133.contains("_pointer_rect.anchor_right = PcCursorShapes.ARROW_WIDTH"))
	assert(cp133.contains("cx, cy, cursor_px, cursor_mode, screen_shape)"))
	var main133 := FileAccess.get_file_as_string("res://main.gd")
	assert(main133.contains("composition_pointers.screen_shape = _pc_cursor_watch.shape") and main133.contains("_pc_cursor_watch.setup(self)"))
	var disc133 := FileAccess.get_file_as_string("res://meteor/src/discovery.rs")
	assert(disc133.contains("crate::cursor_shape::seen_in(&path)") and disc133.contains("fixes.push(json!(\"cursor-shape\"))"))
	assert(FileAccess.get_file_as_string("res://meteor/tools/frame-version.txt").strip_edges() in ["0.9.0-sf37", "0.9.0-port.1"])  # sf37: turning clipboard sharing off waits until no stream runs; sf36: the administrator copy and the virtual display service in the install folder ("administrator", "virtual display"), not folders of their own; sf35: tray tick "Share the clipboard with headsets" (the host's per-headset clipboard permissions); sf34: Setup repoints saved paths from the removed earlier install (PCVR setup failed on sf32); sf33: the PC cursor comes back after a stream when Windows hid it (touch or pen), with a tray tick; sf32: named Nightfall Frame Meteor (own install ID and folders), host pairings per Windows account; sf31: installs in Program Files with the administrator prompt, takes out the old per-user install: sf30 (uninstall removes its folder, screen cursor log); upstream fixes: sf29; security fixes: sf28: sf25, the tray says Stream Connection: sf26, the microphone line: sf27, the microphone catches up
	# Audio catches up by playing ~2% faster (resample_linear), not by cutting a block out (a click); cuts only past target+150 ms; shortfalls fade out and back in.
	var ma257 := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/audio/miniaudio_backend.cpp")
	assert(ma257.contains("resample_linear(self->catchup_buf_.data()") and ma257.contains("(size_t)(target_ms + 150)") and ma257.contains("self->fade_in_next_ = true;") and ma257.contains("return out_frames + out_frames / 48 + 1;"))
	# Resize arrows on Nightfall's corners, move arrows on the grab bar, also while dragged.
	assert(PcCursorShapes.for_handles(&"corner", 0, -1, false) == "resize-nwse" and PcCursorShapes.for_handles(&"corner", 3, -1, false) == "resize-nwse")
	assert(PcCursorShapes.for_handles(&"corner", 1, -1, false) == "resize-nesw" and PcCursorShapes.for_handles(&"corner", 2, -1, false) == "resize-nesw")
	assert(PcCursorShapes.for_handles(&"grab_bar", -1, -1, false) == "move" and PcCursorShapes.for_handles(&"screen_shortcut", -1, -1, false) == "arrow")
	assert(PcCursorShapes.for_handles(&"panel", -1, 1, false) == "resize-nesw" and PcCursorShapes.for_handles(&"", -1, -1, true) == "move")
	assert(PcCursorShapes.for_handles(&"screen", -1, -1, false) == "arrow")
	var main134 := FileAccess.get_file_as_string("res://main.gd")
	assert(main134.contains("composition_pointers.handle_shape = PcCursorShapes.for_handles(t.get(\"role\", &\"\"),"))
	assert(FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd").contains("var shape := PcCursorShapes.drawn(screen_shape) if on_screen else handle_shape"))
	# A Custom gamepad button can press a keyboard key; F6 to F12 and Windows can be picked.
	var bb134 := ButtonBindings.new(_BindMain134.new())
	bb134.set_pad_key("rstick", KEY_F8)
	assert(bb134.pad_key("rstick") == KEY_F8 and bb134.pad_flag("rstick") == 0 and bb134.pad_label("rstick") == "Key: F8")
	bb134.set_pad_button("rstick", 0x0080)
	assert(bb134.pad_key("rstick") == 0 and bb134.pad_label("rstick") == "R3")
	bb134.set_pad_key("lbumper", KEY_META)
	assert(bb134.pad_label("lbumper") == "Key: Windows")
	bb134.reset_pad_map()
	assert(bb134.pad_keys.is_empty())
	var ui134 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui134.contains("[\"F8\", KEY_F8]") and ui134.contains("[\"F12\", KEY_F12]") and ui134.contains("bb.set_pad_key(control, code)"))
	var cm134 := FileAccess.get_file_as_string("res://src/controller_mapper.gd")
	assert(cm134.contains("_apply_pad_keys(keys_down)") and cm134.contains("_apply_pad_keys({})"))
	var bbs134 := FileAccess.get_file_as_string("res://src/button_bindings.gd")
	assert(bbs134.contains("cfg.set_value(\"pad_keys\", id, pad_keys[id])") and bbs134.contains("\"padkey:\" + id"))
	# Cursor asks pause while Nightfall is hidden; no answer -> arrow; corner tick; key picker fits.
	assert(PcCursorWatch.wanted_for(true, true, 1, true, 1999) and not PcCursorWatch.wanted_for(true, true, 1, true, 2000))
	var w135 := FileAccess.get_file_as_string("res://src/pc_cursor_watch.gd")
	assert(w135.contains("session.hidden_for_msec() if session != null else 0"))
	var fail135 := w135.substr(w135.find("if answer.is_empty():"), 260)
	assert(fail135.contains("_heard = PcCursorShapes.ARROW") and fail135.contains("_show(PcCursorShapes.ARROW)"))
	var sw135 := FileAccess.get_file_as_string("res://src/frame_session_watch.gd")
	assert(sw135.contains("func hidden_for_msec() -> int:"))
	var m135 := FileAccess.get_file_as_string("res://main.gd")
	assert(m135.contains("if on_corner and not _pointer_on_corner and xr_interaction:") and m135.contains("buzz(hand, CORNER_BUZZ_STRENGTH, CORNER_BUZZ_SECONDS)"))
	assert(m135.find("var on_corner: bool") < m135.find("composition_pointers.handle_shape = PcCursorShapes.for_handles(t.get"))
	var xi310 := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(FileAccess.get_file_as_string("res://main.gd").contains("if on_bar != null and on_bar != _pointer_on_bar and xr_interaction:"))
	assert(xi310.contains("if icon_key != _icon_hover_key:") and xi310.contains("main.hover_buzz(_active_hand)"))
	# Screen Res. A 91-degree screen keeps 4K; a 40-degree one is lowered.
	assert(EyeResolution.wanted_step(2.0 * tan(deg_to_rad(45.5)), 1.0, 3840) == 1.0)
	assert(EyeResolution.wanted_step(2.0 * tan(deg_to_rad(20.0)), 1.0, 3840) < 0.5)
	# The Frame's own field of view, and the same sizes as with the engine's
	# stand-in and 2.4 for every width, distance and stream here.
	assert(absf(EyeResolution.PIXELS_PER_TANGENT - 751.286) < 0.01)
	assert(not FileAccess.get_file_as_string("res://src/eye_resolution.gd").contains("interface.get_projection_for_view"))
	var before365 := 2160.0 / 2.71875 * 2.4
	var tried365 := 0
	for stream_w: int in [1920, 2560, 3840]:
		for wide365 in range(20, 121):
			for far365 in range(10, 101, 2):
				var needed365: float = float(wide365) / far365 * before365 / stream_w
				var step365 := 1.0
				for size365: float in EyeResolution.STEPS:
					if size365 >= needed365:
						step365 = size365
						break
				assert(EyeResolution.wanted_step(wide365 / 10.0, far365 / 10.0, stream_w) == step365)
				tried365 += 1
	assert(tried365 == 13938)
	assert(EyeResolution.wanted_step(7.5, 6.0, 1920) == 1.0 and EyeResolution.wanted_step(7.5, 6.0, 2560) == 1.0 and EyeResolution.wanted_step(7.5, 6.0, 3840) == 0.625)
	assert(FileAccess.get_file_as_string("res://src/stream_manager.gd").contains("comp_size = s.comp_render_size() + Vector2i(16, 16)"))
	assert(FileAccess.get_file_as_string("res://src/ui_controller.gd").contains("main._ui_3d_mode_btn.visible = not locked\n"))
	var cm313 := FileAccess.get_file_as_string("res://src/controller_mapper.gd")
	assert(cm313.contains("to_local * pose.angular_velocity") and not cm313.contains("MOTION-DIAG"))
	assert(FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("return down and not _game_press"))
	assert(cm313.contains("if on_ui and not _rt_to_game:"))
	var ui135 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui135.contains("main._ui_status_label.visible = _bind_page == \"root\"") and ui135.contains("const PICKER_KEY_HEIGHT := 46"))
	assert(ui135.contains("[[\"F9\", KEY_F9], [\"F10\", KEY_F10], [\"F11\", KEY_F11], [\"F12\", KEY_F12]]") and ui135.contains("[\"Windows\", KEY_META]"))
	assert(ui135.contains("func _bind_header_row(text: String, buttons: Array) -> void:"))
	# Gamepad mode with Game Mode Ray: Hidden hides the VR cursor off the menu and keyboard.
	var main136 = load("res://main.gd")
	assert(main136.pad_hides_vr_cursor(true, true, true) and not main136.pad_hides_vr_cursor(true, false, true))
	assert(not main136.pad_hides_vr_cursor(true, true, false) and not main136.pad_hides_vr_cursor(false, true, true))
	var m136 := FileAccess.get_file_as_string("res://main.gd")
	assert(m136.contains("if pad_hides_cursor and not cursor_on_panel:") and m136.contains("cursor_on_panel = (t.role == &\"panel\")"))
	assert(m136.find("if pad_hides_cursor and not cursor_on_panel:") > m136.find("var near := cursor_near_screen(active_raycast) if device_is_steam_frame and xr_camera else {}"))
	# Engine 0007, the Trials (Smooth Video, Voice Threads), a steady Power section, the smoothed moon.
	assert(FrameEngine.level_of("nightfall7") == FrameEngine.EYE_PICTURES_FOLLOW_VIEWPORT)
	var p0007 := FileAccess.get_file_as_string("res://steam-frame/engine/0007-eye-pictures-follow-the-viewport-size.patch")
	assert(p0007.contains("render_target_get_size(p_render_target)") and p0007.contains("modules/openxr/openxr_api.cpp"))
	var sch137 := FileAccess.get_file_as_string("res://src/menu_schema.gd")
	assert(not sch137.contains("SettingsTrialsRow") and sch137.contains('&"toggle_smooth_video", false)') and sch137.contains('&"toggle_voice_threads", false)'), "the Trials are out for the release")
	var defaults137 := AppSettings.new()
	assert(defaults137.frame_voice_threads == 3 and not defaults137.frame_smooth_video)  # 3 by default
	var vt137 := FileAccess.get_file_as_string("res://src/voice_typing.gd")
	assert(vt137.contains("typer.call(\"load_model\", path, _threads)") and vt137.contains("threads_wanted() == _threads"))
	var sb137 := FileAccess.get_file_as_string("res://src/stream_backend.gd")
	assert(sb137.contains("uploader.set_smooth_video(on, int(1000000.0 / maxf(refresh_hz, 30.0)))"))
	var line137 := StreamBackend.smooth_line_from({"shown": 900, "skipped": 3, "overflowed": 1, "held_ms": 9.24, "waiting": 1}, 10)
	assert(line137 == "[SMOOTH] last 10 s: 900 pictures shown, 3 skipped (two due at once), 1 dropped (too many waiting), waited 9.2 ms on average, 1 waiting now")
	var main137 := FileAccess.get_file_as_string("res://main.gd")
	assert(main137.find("stream_backend.smooth_tick()") > 0 and main137.find("stream_backend.smooth_tick()") < main137.find("var new_video_frame := stream_backend != null and stream_backend.consume_new_frame()"))
	var tu137 := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/texture_uploader.cpp")
	assert(tu137.contains("smooth_queue_.push(width, height, y, y_pitch, uv, uv_pitch, next_frame_pc_us_.load(), now_us)"))
	assert(FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/stream_connection.cpp").contains("uploader_->set_next_frame_pc_time(_pc_time_for(f.pts));"))
	var unplugged137 := FrameHeadset.sections({"watts": 15.0, "percent": 80, "status": "discharging"})
	assert(unplugged137["power"][1] == "Last minute: working it out")
	assert(FrameHeadset.sections({"watts": 15.0, "watts_minute": 14.2, "percent": 80, "status": "discharging"})["power"][1] == "Last minute: 14.2 W on average")
	assert(FrameHeadset.padded(["a", "b"], FrameHeadset.POWER_LINES) == ["a", "b", "", "", ""])
	var panel137 := FileAccess.get_file_as_string("res://src/frame_headset_panel.gd")
	assert(panel137.contains("if on_battery != _on_battery:") and panel137.contains("FrameHeadset.padded(lines, FrameHeadset.POWER_LINES)"))
	var moon137 := Image.load_from_file("res://steam-frame/package/overlay/panel.png")
	assert(moon137 != null and moon137.get_width() == 1060 and moon137.get_height() == 720)  # The Remove this icon strip
	# Chord. Grips Chord by default; chorded jobs follow the own job until set.
	var bb138 := ButtonBindings.new(_BindMain138.new())
	bb138.reset_defaults()
	assert(bb138.grip_mode("right") == "chord" and bb138.grip_mode("left") == "chord")
	assert(bb138.bindings["rbumper"] == "rclick" and bb138.bindings["lbumper"] == "rclick")
	assert(bb138.chord_action("a") == bb138.active_action("a") and bb138.chord_action("rtrigger") == "lclick")
	bb138.set_chord_binding("a", "ctrl_c")
	assert(bb138.chord_action("a") == "ctrl_c" and bb138.chord_label("a") == "Copy" and bb138.chord_is_set("a"))
	bb138.set_chord_binding("a", bb138.bindings["a"])
	assert(not bb138.chord_is_set("a"), "the own job clears the chorded one")
	bb138.set_chord_binding("rtrigger", "mclick")
	assert(bb138.chord_action("rtrigger") == "mclick")
	bb138.set_chord_binding("rtrigger", "lclick")
	assert(not bb138.chord_is_set("rtrigger"))
	bb138.set_chord_binding("b", "win_d")
	bb138.clear_chord_binding("b")
	assert(bb138.chord_action("b") == bb138.active_action("b"))
	bb138.set_grip_mode("right", "rclick")
	assert(bb138.grip_mode("right") == "rclick" and not bb138.grip_is_chord("right") and not bb138.chord_held("right"))
	bb138.set_chord_binding("x", "f8")
	bb138.enabled = false
	assert(bb138.grip_mode("right") == "chord" and bb138.chord_action("x") == bb138.active_action("x"), "Custom Buttons off: the start")
	bb138.enabled = true
	bb138.save_profile("Chord Test 138")
	bb138.reset_defaults()
	assert(bb138.chord_bindings.is_empty() and bb138.grip_mode("right") == "chord")
	bb138.load_profile("Chord Test 138")
	assert(bb138.grip_mode("right") == "rclick" and bb138.chord_action("x") == "f8")
	bb138.delete_profile("Chord Test 138")
	var reread138 := ButtonBindings.new(_BindMain138.new())
	assert(reread138.grip_mode("right") == "rclick" and reread138.chord_action("x") == "f8", "saved and read back")
	assert(ButtonBindings.control_name("ltrigger") == "Trigger" and ButtonBindings.control_hand("ltrigger") == "left" and ButtonBindings.trigger_control("right") == "rtrigger")
	var xi138 := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(xi138.contains("and not _double_click_chord_active and not _grip_is_chord()") and xi138.contains("_update_chord_trigger(active_raycast)\n\tvar raw_clicking = _is_now_clicking()"))
	assert(xi138.contains("and not (main.controller_mapper and main.controller_mapper.is_active())"))
	var ui138 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui138.contains("const CHORD_COLOR := Color(1.0, 0.72, 0.3, 1)") and ui138.contains("\"chord\":\n\t\t\t_bind_chord = true"))
	var bbs138 := FileAccess.get_file_as_string("res://src/button_bindings.gd")
	assert(bbs138.contains("chorded = chord_held(CONTROLS[c][1])") and bbs138.contains("_apply(String(_down_action.get(c, active_action(c))), false)"))
	# Gamepad mode shows a faint cursor below the screen only (not on the sides, top or corners).
	var main139 = load("res://main.gd")
	var half139 := Vector2(1.5, 0.85)
	assert(main139.below_screen(Vector3(0.2, -1.0, 0.0), half139, &"screen_shortcut"))
	assert(main139.below_screen(Vector3(-1.4, -0.95, 0.0), half139, &""))
	assert(not main139.below_screen(Vector3(1.6, 0.0, 0.0), half139, &""), "beside the screen")
	assert(not main139.below_screen(Vector3(0.0, 0.9, 0.0), half139, &""), "above it")
	assert(not main139.below_screen(Vector3(1.5, -0.86, 0.0), half139, &"corner"), "not on a corner")
	assert(not main139.below_screen(Vector3(2.0, -1.0, 0.0), half139, &""), "past the screen's width")
	var m139 := FileAccess.get_file_as_string("res://main.gd")
	assert(m139.contains("composition_pointers.set_dimmed(pad_dim)") and m139.contains("if asleep:\n\t\tcomposition_pointers.set_dimmed(true)"))
	# A desktop button (and a chorded job) can press any picked key.
	assert(ButtonBindings.key_action(KEY_F8) == "key:%d" % KEY_F8 and ButtonBindings.key_of("key:%d" % KEY_F8) == KEY_F8)
	assert(ButtonBindings.key_of("enter") == 0 and ButtonBindings.key_of("key:") == 0 and ButtonBindings.key_of("key:abc") == 0 and ButtonBindings.key_of("key:-3") == 0)
	assert(ButtonBindings.is_action("key:%d" % KEY_META) and ButtonBindings.is_action("enter") and not ButtonBindings.is_action("key:0"))
	assert(ButtonBindings.action_entry("key:%d" % KEY_META)[0] == "Windows" and ButtonBindings.action_entry("key:%d" % KEY_F9)[1] == [KEY_F9])
	assert(ButtonBindings.action_log_name("key:%d" % KEY_Q) == "the key a letter, number or symbol key" and ButtonBindings.action_log_name("key:%d" % KEY_F8) == "the key F8")
	var bb140 := ButtonBindings.new(_BindMain138.new())
	bb140.set_binding("b", ButtonBindings.key_action(KEY_F8))
	assert(bb140.label_for("b") == "F8")
	bb140.set_chord_binding("a", ButtonBindings.key_action(KEY_META))
	assert(bb140.chord_label("a") == "Windows")
	var again140 := ButtonBindings.new(_BindMain138.new())
	assert(again140.bindings["b"] == ButtonBindings.key_action(KEY_F8) and again140.chord_action("a") == ButtonBindings.key_action(KEY_META), "kept after saving")
	bb140.reset_defaults()
	var ui140 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui140.contains("\"deskkey\":") and ui140.contains("bb.set_binding(control, ButtonBindings.key_action(code))") and ui140.contains("bb.set_chord_binding(control, ButtonBindings.key_action(code))"))
	# Full Background. replaced by Background Resolution's Full.
	assert(not FileAccess.get_file_as_string("res://src/menu_schema.gd").contains("_ui_full_sky_btn"))
	# Plugged in and nearly full, "discharging" with the battery's trickle is not on battery.
	assert(not FramePowerWatch.on_battery("discharging", 0.9, 17.5) and FramePowerWatch.on_battery("discharging", 15.0, 12.0))
	assert(FramePowerWatch.on_battery("Discharging", 14.0, -1.0) and not FramePowerWatch.on_battery("not charging", 15.0, 12.0))
	var rails142 := FramePowerWatch.group_rails({"vph": 17.5, "apc0": 1.0, "apc1": 1.0, "apc2": 1.0, "gfx": 3.2, "nsp1": 0.3, "nsp2": 0.2})
	var plugged142 := FrameHeadset.sections({"watts": 0.9, "percent": 97, "status": "discharging", "on_battery": false, "rail_now": rails142})
	assert(plugged142["power"][0] == "Power draw: 17.5 W (plugged in: main power line only)" and plugged142["power"].has("Battery: 97%, not charging"))
	assert(FrameHeadset.sections({"watts": 15.0, "percent": 80, "status": "discharging", "on_battery": true})["power"][0] == "Power draw: 15.0 W")
	# Locked, the faint cursor only near the gamepad icon; no corner tick or resize shape while locked.
	var main143 = load("res://main.gd")
	var icon143 := Vector3(0.0, -1.0, 0.0)
	assert(main143.near_pad_icon(Vector3(0.5, -1.2, 0.0), icon143, 0.3) and not main143.near_pad_icon(Vector3(1.4, -0.95, 0.0), icon143, 0.3), "not the bottom corner")
	assert(not main143.near_pad_icon(Vector3(0.0, -1.5, 0.0), icon143, 0.3) and main143.near_pad_icon(Vector3(-0.5, -0.6, 0.0), icon143, 0.3))
	var m143 := FileAccess.get_file_as_string("res://main.gd")
	assert(m143.contains("settings.frame_pad_hides_ray, bool(pad_on_screen) and controls_locked)") and m143.contains("grabbed_corner_idx < 0 and not controls_locked"))
	assert(m143.contains("if cursor_role != &\"corner\" and pad_cursor_near_icon(cursor_point"))
	# The grab bar and icons stay out of the 3D scene until the layers exist.
	assert(m143.contains("if device_is_steam_frame and comp == null:") and FileAccess.get_file_as_string("res://src/composition_screen_controls.gd").contains("static func set_scene_copies_hidden("))
	# Insert to Page Down in the key picker; Keys and F Keys no longer listed.
	var ui143 := FileAccess.get_file_as_string("res://src/ui_controller.gd")
	assert(ui143.contains("[[\"Ins\", KEY_INSERT], [\"Home\", KEY_HOME], [\"PgUp\", KEY_PAGEUP]]") and ui143.contains("[[\"Del\", KEY_DELETE], [\"End\", KEY_END], [\"PgDn\", KEY_PAGEDOWN]]"))
	for cat in ButtonBindings.CATEGORIES:
		assert(not cat[0] in ButtonBindings.PICKER_CATEGORIES)
	for row in ButtonBindings.category_rows("all"):
		for id in row:
			assert(not ButtonBindings.ACTIONS[id][3] in ButtonBindings.PICKER_CATEGORIES, id)
	assert(ButtonBindings.ACTIONS.has("delete") and InputHandler.key_log_name(KEY_INSERT) == "Insert")
	assert(FrameHeadset.sections({"gpu_c": 93.0, "gpu_slows_c": 95})["temps"][0] == "Graphics chip: 93 °C (slows down near 95 °C)")
	# Picture > Resolution (Render Resolution), live: Background Resolution in Curved Resolution's place.
	assert(SettingsController.scene_width_for(0, 3408) == 3408 and SettingsController.scene_width_for(1, 3408) == 1728 and SettingsController.scene_width_for(5, 1728) == 3408)
	assert(AppSettings.new().frame_scene_res == 0 and SettingsController.SCENE_RES_LABELS[0] == "SteamVR")
	var pic143: Array = []
	var set143: Array = []
	for tab in MenuSchema.get_tabs():
		for row in tab["rows"]:
			if tab["id"] == &"picture" and row["node_name"] == &"PictureRow2":
				for o in row["options"]:
					pic143.append(o["field"])
			if tab["id"] == &"settings" and row["node_name"] == &"SettingsLegacyRow":
				for o in row["options"]:
					set143.append(o["field"])
	assert(not MenuSchema._IS_FRAME or (not pic143.has(&"_ui_scene_res_btn") and not pic143.has(&"_ui_curved_filter_btn")), str(pic143))
	assert(not MenuSchema._IS_FRAME or (set143 == [&"_ui_flat_mode_btn", &"_ui_scene_res_btn", &"_ui_bg_res_btn", &"_ui_curved_filter_btn", &"_ui_foveation_btn"]), str(set143))   # Legacy (only for a 3D Scene screen or SteamVR before 2.19)
	# Legacy Options (About) hides the Legacy section; hidden, its settings act as their defaults and the saved choices are kept.
	var lg := AppSettings.new()
	assert(not lg.frame_legacy_shown, "Legacy hidden by default")
	lg.frame_flat_3d = true
	lg.frame_fast_filter = false
	lg.frame_bg_res = 3
	lg.frame_scene_res = 5
	lg.frame_foveation = 2
	assert(not lg.flat_3d() and lg.fast_filter() and lg.bg_res() == 0 and lg.scene_res() == 0 and lg.foveation() == 0, "hidden: defaults in force")
	assert(lg.frame_flat_3d and not lg.frame_fast_filter and lg.frame_bg_res == 3 and lg.frame_scene_res == 5 and lg.frame_foveation == 2, "hidden: choices kept")
	lg.frame_legacy_shown = true
	assert(lg.flat_3d() and not lg.fast_filter() and lg.bg_res() == 3 and lg.scene_res() == 5 and lg.foveation() == 2, "shown: choices in force")
	var ab219: Array = []
	for tab in MenuSchema.get_tabs():
		for row in tab["rows"]:
			if tab["id"] == &"settings" and row["node_name"] == &"SettingsAboutRow":
				for o in row["options"]:
					ab219.append(o["field"])
	assert(not MenuSchema._IS_FRAME or ab219.has(&"_ui_legacy_btn"), str(ab219))
	for f219 in ["src/composition_layer_manager.gd", "src/settings_controller.gd", "main.gd"]:
		var code219 := FileAccess.get_file_as_string("res://" + f219)
		for read219 in ["settings.frame_flat_3d or", "curvature != 0 and not main.settings.frame_flat_3d", "= main.settings.frame_fast_filter", "settings.frame_fast_filter else \"full\"", "int(main.settings.frame_bg_res)", "(main.settings.frame_scene_res, main._xr_render_width)", "level: int = main.settings.frame_foveation"]:
			assert(not code219.contains(read219), "%s reads a Legacy setting past Legacy Options: %s" % [f219, read219])
	var sh219 := FileAccess.get_file_as_string("res://steam-frame/package/nightfall.sh")
	assert(sh219.contains("s/^frame_legacy_shown=\\(true\\).*/\\1/p") and sh219.contains("        FOVEATION=0\n    fi"), "the launcher's Foveation follows Legacy Options")
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").contains('"frame_legacy_shown", settings.frame_legacy_shown'))
	assert(SettingsController.next_voice_threads(4) == 3 and SettingsController.next_voice_threads(3) == 2 and SettingsController.next_voice_threads(2) == 4 and SettingsController.next_voice_threads(6) == 4)
	# The controls layer before the stream's layers are in use.
	assert(FileAccess.get_file_as_string("res://main.gd").contains("(comp.in_use or (device_is_steam_frame and comp.available)) and not screens_hidden,"))
	# The speech-model notices name speech-models.sh, not install.sh.
	assert(SettingsController.NO_SPEECH_MODEL.contains("speech-models.sh in Games > NightfallFrame") and not SettingsController.NO_SPEECH_MODEL.contains("install.sh"))
	var pkg145 := FileAccess.get_file_as_string("res://steam-frame/package/README.txt")
	assert(pkg145.contains("Light 256, Balanced 384, Detail 512") and not pkg145.contains("Headset: GPU (the default)") and pkg145.contains("~/Games/NightfallFrame/depth_models"))
	# The dashboard picture's edges redone; same size, still transparent at its corners.
	var panel146 := Image.load_from_file("res://steam-frame/package/overlay/panel.png")
	assert(panel146.get_width() == 1060 and panel146.get_height() == 720 and panel146.get_pixel(0, 0).a == 0.0)
	# The fuel gauge's figures in the log (which percentage Steam shows).
	var g153 := {"now": 3800.0, "full": 4000.0, "full_design": 4500.0, "unit": "mAh"}
	assert(FramePowerWatch.describe_gauge(g153) == "fuel gauge 3800 of 4000 mAh when full now (95.0%), rated 4500 mAh (84.4% of rated)")
	assert(FramePowerWatch.describe_gauge({"now": 14.2, "full": 16.0, "unit": "Wh"}) == "fuel gauge 14.20 of 16.00 Wh when full now (88.8%)")
	assert(FramePowerWatch.describe_gauge({}) == "" and FramePowerWatch.gauge("").is_empty())
	var pw153 := FramePowerWatch.new()
	pw153._add({"reading": {"percent": 85, "status": "discharging", "watts": 15.0, "gauge": g153}})
	assert(pw153.line().ends_with("; fuel gauge 3800 of 4000 mAh when full now (95.0%), rated 4500 mAh (84.4% of rated)"))
	# Stream Link is now Stream Connection; the old name and Valve's
	# "streaming" still work by voice.
	var names154 := VoiceMenu.names_for("Stream Connection")
	for said in ["stream connection", "streaming connection", "stream link", "streaming link"]:
		assert(VoiceCommands.normalize(said) in names154, said)
	assert(FrameSecondLink.NO_METEOR_TIP.begins_with("Stream Connection needs Meteor on your PC"))
	# The battery's own temperature in the power line.
	assert(is_equal_approx(FramePowerWatch.battery_c("312\n"), 31.2) and FramePowerWatch.battery_c("") == -1000.0)
	var pw155 := FramePowerWatch.new()
	pw155._add({"reading": {"percent": 80, "status": "discharging", "watts": 15.0, "temp_c": 31.2}})
	assert("; battery 31 C" in pw155.line())
	var pw155b := FramePowerWatch.new()
	pw155b._add({"reading": {"percent": 80, "status": "discharging", "watts": 15.0}})
	assert(not ("battery 1" in pw155b.line() or " C;" in pw155b.line()))
	# ESO's photograph of the sky, the Milky Way's glow in Artemis.
	var eso156 := FileAccess.get_file_as_string("res://steam-frame/package/NOTICE-eso.txt")
	assert(eso156.contains("ESO/S. Brunier") and eso156.contains("creativecommons.org/licenses/by/4.0"), "the photograph is credited, with its licence")
	assert(FileAccess.get_file_as_string("res://licences/eso-milky-way.txt") == eso156 and Licences.ENTRIES.any(func(e): return e[2] == "eso-milky-way.txt" and "ESO/S. Brunier" in e[1]), "and credited in the app, under About > Licences")
	# Any recenter shows hidden screens again (the menu's, a button action's, voice's, and the Steam button's, which arrives as pose_recentered and calls the same function).
	var main157 := FileAccess.get_file_as_string("res://main.gd")
	var rv157 := main157.substr(main157.find("func recenter_view() -> void:"), 600)
	assert(rv157.contains("if screens_hidden:\n\t\tset_screens_hidden(false)"), "a recenter shows hidden screens")
	assert(main157.contains("func _on_pose_recentered():") and main157.substr(main157.find("func _on_pose_recentered():"), 300).contains("recenter_view()"), "the system recenter goes the same way")
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("func recenter_view():\n\tmain.recenter_view()"), "and the menu's button")
	# A corner's resize arrow lies flat on the screen (it faced the eyes, so a curved screen's slanted corner made its diagonal look off).
	var cpl157 := FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd")
	assert(cpl157.contains("var flat_corner := not on_screen and handle_flat and handle_shape.begins_with(\"resize-\")") and cpl157.contains("func _place_primary(position: Vector3, facing: Vector3, up: Vector3 = Vector3.UP)"), "the corner arrow takes the corner's facing and up")
	assert(main157.contains("composition_pointers.handle_flat_basis = (t[\"node\"] as Node3D).global_transform.basis.orthonormalized()") and main157.contains("composition_pointers.handle_flat_basis = grabbed_corner_screen.corner_handles[grabbed_corner_idx]"), "pointed at, or being dragged")
	# Artemis: Schlüter, the real crater, with its three pictures and its credits.
	assert(NightSky.READY_FILES.keys() == [NightSky.READY_ARTEMIS_SCHLUTER] and not FileAccess.file_exists("res://src/assets/sky/artemis_schluter_photo.webp.bin"))   # the version under the whole photograph is gone
	var p158 := NightSky.read_ready_made(NightSky.READY_FILES[NightSky.READY_ARTEMIS_SCHLUTER])
	assert(p158 != null and p158.get_size() == NightSky.BAKE_SIZE and NightSky.read_ready_made(NightSky.READY_BANDS[NightSky.READY_ARTEMIS_SCHLUTER]) != null and NightSky.read_ready_made(NightSky.READY_CAPS[NightSky.READY_ARTEMIS_SCHLUTER]) != null)
	assert(FileAccess.get_file_as_string("res://licences/moon-terrain.txt") == FileAccess.get_file_as_string("res://steam-frame/package/NOTICE-moon-terrain.txt") and FileAccess.get_file_as_string("res://src/licences.gd").contains("\"moon-terrain.txt\""))
	# The stars are for non-commercial use: said in the package, its README and the app, in the same words.
	var stars343 := FileAccess.get_file_as_string("res://steam-frame/package/NOTICE-stars.txt")
	assert(stars343.contains("Credit: ESA\n") and stars343.contains("by-nc/3.0/igo") and FileAccess.get_file_as_string("res://licences/stars.txt") == stars343)
	assert(Licences.ENTRIES.any(func(e): return e[2] == "stars.txt" and "Credit: ESA" in e[1] and "non-commercial" in e[0]) and FileAccess.get_file_as_string("res://steam-frame/package/README.txt").contains("NOTICE-stars.txt"))
	assert(FileAccess.get_file_as_string("res://licences/nasa-earth.txt") == FileAccess.get_file_as_string("res://steam-frame/package/NOTICE-earth.txt"))
	assert(FileAccess.get_file_as_string("res://licences/moon-terrain.txt").contains("Credit: JAXA/SELENE\n") and FileAccess.get_file_as_string("res://src/licences.gd").contains("JAXA/SELENE"))
	for f343 in ["moon-terrain", "eso-milky-way", "nasa-earth"]:
		var t343 := FileAccess.get_file_as_string("res://licences/%s.txt" % f343)
		assert(not t343.contains("Bright Star") and not t343.contains("Arizona") and t343.contains("NOTICE-stars.txt"), f343)
	var inst345 := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	# The port closed: SteamOS's way, never adding the entry twice. The installer never opens or closes the port.
	assert(inst345.contains("steam_add_try $?; }; then") and not inst345.contains("steam_door") and not inst345.contains(".cef-enable-remote-debugging"))
	assert(inst345.count("steam_add.py\" add ") == 1 and FileAccess.get_file_as_string("res://steam-frame/package/steam_add.py").contains("steam://addnonsteamgame/"))
	# Ready-made profiles: Default layout, with the grip's jobs for one kind of work; every job a real action.
	for pname163 in ButtonBindings.STARTER_PROFILES:
		var jobs163: Dictionary = ButtonBindings.STARTER_PROFILES[pname163]
		for c163 in jobs163:
			assert(ButtonBindings.chord_controls().has(c163) and ButtonBindings.is_action(jobs163[c163]), "%s: %s -> %s" % [pname163, c163, jobs163[c163]])
	assert(ButtonBindings.STARTER_PROFILES["Editing"]["rstick"] == "win_v" and ButtonBindings.STARTER_PROFILES["Media"]["a"] == "play_pause")
	assert(not ButtonBindings.STARTER_PROFILES["Media"].values().has("mute") and not ButtonBindings.STARTER_PROFILES["Media"].values().has("hidescreens"), "nothing that could confuse someone who didn't set it")
	assert(FileAccess.get_file_as_string("res://main.gd").contains("button_bindings.add_starter_profiles()"))
	# Background Resolution Auto steps down a notch at a time for heat, to 1296 at the least.
	assert(SettingsController.bg_auto_width_heat(72.0, 0) == 2640 and SettingsController.bg_auto_width_heat(72.0, 1) == 2160 and SettingsController.bg_auto_width_heat(72.0, 3) == 1296 and SettingsController.bg_auto_width_heat(72.0, 9) == 1296)
	assert(SettingsController.bg_auto_width_heat(90.0, 1) == 1296 and SettingsController.bg_auto_width_heat(120.0, 2) == 1296 and SettingsController.bg_auto_width_heat(144.0, 1) == 1296)
	assert(SettingsController.bg_width_for(0, 3408, 72.0, 1) == 2160 and SettingsController.bg_width_for(2, 3408, 72.0, 3) == 1728, "a chosen width is not stepped")
	var sc160 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc160.contains("_bg_heat_tick(Time.get_ticks_msec() / 1000.0)") and sc160.contains('headset_slowed("gpu" if frame_depth_model_on_graphics(frame_depth_model()) else "cpu")'))
	assert(FileAccess.get_file_as_string("res://src/frame_headset_panel.gd").contains("func slowed(chip: String) -> bool:"))
	# The Connection details' program runs are rarer (Steam registers every one).
	assert(FrameConnectionPanel.DETAILS_SECONDS_PAGE == 3.0 and FrameConnectionPanel.DETAILS_SECONDS_ICON == 20.0)
	# The Frame's glow covers passthrough only as much as it is bright (Slow and Live showed a darker frame round the screen).
	assert(FileAccess.get_file_as_string("res://src/shaders/frame_ambient_glow.gdshader").contains("ALPHA = min(c.a, max(c.r, max(c.g, c.b)));"))
	# After 30 s of pure silence the log says what the system records from (its kind, never its name).
	var state169 := MeteorMicrophone.input_state()
	assert(not state169.is_empty() and FileAccess.get_file_as_string("res://src/meteor_microphone.gd").contains('"Bluetooth" if name.contains("bluez")') and not FileAccess.get_file_as_string("res://src/meteor_microphone.gd").contains('% name'), state169)
	# The dashboard icon comes back at most 5 s after Nightfall closes (was 30): 4 s.
	# Always ICON_BACK_AFTER_S after Nightfall closes, never at once because the dashboard happened to be closed.
	assert(FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains("(closed_for >= ICON_BACK_AFTER_S || ticks <= 10)") and not FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains("!dash_open"))
	assert(FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp").contains("const int ICON_BACK_AFTER_S = 4;"))
	# The moon's pictures can ship GPU-compressed (ASTC 4x4, mipmaps made ahead); the WebP stays the fallback.
	var astc174 := NightSky.read_gpu_ready(NightSky.READY_FILES[NightSky.READY_ARTEMIS_SCHLUTER])
	if FileAccess.file_exists(NightSky.gpu_file(NightSky.READY_FILES[NightSky.READY_ARTEMIS_SCHLUTER])):
		assert(astc174.get_format() == Image.FORMAT_ASTC_4x4 and astc174.has_mipmaps() and astc174.get_size() == Vector2i(4096, 2048), "the compressed moon reads: %s %s" % [astc174.get_format(), astc174.get_size()])
	assert(NightSky.read_gpu_ready("res://no/such.webp.bin") == null, "nothing there: null, as before")
	# power test: the band and cap read only where they show, with the smoothed copy chosen before the test.
	var lean175 := NightSky._show_shader(true, true, true).code
	assert(lean175.contains("textureGrad(band, b, bx, by)") and lean175.contains("textureGrad(cap, c, cx, cy)") and lean175.contains("if (kb > 0.0)") and lean175.contains("if (kc > 0.0)"))
	# One read for nearly every pixel: the sky picture is skipped where the band or the cap covers it fully.
	assert(lean175.contains("if (kb < 1.0 && kc < 1.0) {\n\t\tcol = textureGrad(sky, uv, sx, sy).rgb;") and lean175.contains("ALBEDO = lean_sky(UV, dir);"))
	assert(not NightSky._show_shader(true, true).code.contains("textureGrad"), "the other skies as before")
	assert(NightSky._see_through_shader(true, true, true).code.contains("ALBEDO = lean_sky(UV, dir) * fade;"))
	assert(NightSky.READY_LEAN.keys() == [NightSky.READY_ARTEMIS_SCHLUTER])
	# The comparison moons and the power tests' copies are gone, with their pictures.
	assert(not FileAccess.file_exists("res://src/assets/sky/artemis_schluter_prev.webp.bin") and not FileAccess.file_exists("res://src/assets/sky/artemis_schluter_lean.webp.bin") and not FileAccess.file_exists("res://src/assets/sky/artemis_schluter_dim.webp.bin"))
	# Artemis as SteamVR layers, read by direction exactly as the sphere reads it.
	var cyl177 := SkyLayers.cylinder_shader().code
	assert(cyl177.contains("atan(d.x, d.z) / TAU") and cyl177.contains("float a = -0.5 * PI + (UV.x - 0.5) * %.8f;" % SkyLayers.CYL_ANGLE))
	assert(absf(SkyLayers.cylinder_aspect() - SkyLayers.CYL_ANGLE / (tan(deg_to_rad(55.0)) + tan(deg_to_rad(SkyLayers.BOTTOM_DEG)))) < 0.0001, "55 degrees up, BOTTOM_DEG down: the arc over the height")
	# The cylinder's middle sits above the eyes by half the difference of its reach up and down.
	assert(absf(SkyLayers.cylinder_centre_height() - SkyLayers.RADIUS * (tan(deg_to_rad(55.0)) - tan(deg_to_rad(SkyLayers.BOTTOM_DEG))) / 2.0) < 0.001)
	# OpenXR allows a cylinder's central angle only in [0, 2 pi); exactly 2 pi had every frame refused.
	assert(SkyLayers.CYL_ANGLE < TAU and SkyLayers.CYL_ANGLE > TAU - 0.001)
	# A steadied cursor point on a curved screen goes back onto the curve (a straight-line glide ran behind it).
	var m236 := FileAccess.get_file_as_string("res://main.gd")
	assert(m236.contains("func _steady_on_screen(raw: Vector3, s: VRScreen) -> Vector3:") and m236.contains("near[\"point\"] = _steady_on_screen(near[\"point\"], s)") and m236.contains("hit_point = _steady_on_screen(hit_point, steady_screen)"))
	# Near a curved screen the margin test is along the curve (on the flat plane the dimmed cursor vanished toward the sides).
	assert(m236.contains("hit = _on_curve(origin, dir, s)") and m236.contains("func screen_local_on_curve(s: VRScreen, point: Vector3) -> Vector3:") and m236.contains("var local: Vector3 = screen_local_on_curve(s, near[\"point\"])"))
	assert(m236.contains("var r: float = layer_curve_radius(s)") and not m236.contains("var r: float = s.get_cylinder_radius()")) # The layer's own radius
	assert(SkyLayers.BOTTOM_DEG >= 16.0 and SkyLayers.BOTTOM_FADE_DEG > 0.0 and FileAccess.get_file_as_string("res://src/sky_layers.gd").contains("refade(sky_at(d), up, FRAGCOORD.xy, atan(d.x, d.z), uv) * edge")) # No edge under the feet
	# The layer re-fades the ground's fade; the picture's own fade must be the smoothstep it divides out.
	var pic244: Image = NightSky.read_ready_made(SkyLayers.FULL_FILE)
	var ref244 := 0.0
	var n244 := 0
	for deg244 in [6.0, 6.5, 7.0, 7.5, 8.0]:
		ref244 += _row_mean_244(pic244, deg244)
		n244 += 1
	ref244 /= n244
	for i244 in range(0, 37):
		var down244 := 8.0 + i244 * 0.25
		var had244 := smoothstep(SkyLayers.PICTURE_FADE_FROM_DEG, SkyLayers.PICTURE_FADE_TO_DEG, -down244)
		assert(absf(_row_mean_244(pic244, down244) / ref244 - had244) < 0.08, "picture fade at -%.2f" % down244)
	assert(not SkyLayers.versions().has(SkyLayers.ORIGINAL_FADE) and not SkyLayers.versions().has(SkyLayers.LONG_FADE) and SkyLayers.SMOOTH_FADE_FROM_DEG <= SkyLayers.PICTURE_FADE_FROM_DEG)
	assert(SkyLayers.cylinder_shader().code.contains("uniform int fade_kind = 2;"))
	# [PERF] every 5 s from fake system files; [SETTING] on each change; [COMPOSITOR] in the helper.
	var root246 := "user://perf246"
	DirAccess.make_dir_recursive_absolute(root246 + "/ps/battery")
	DirAccess.make_dir_recursive_absolute(root246 + "/cf/policy0")
	for kv246 in [["ps/battery/type", "Battery"], ["ps/battery/capacity", "74"], ["ps/battery/status", "Discharging"], ["ps/battery/current_now", "-2500000"], ["ps/battery/voltage_now", "3900000"], ["cf/policy0/scaling_cur_freq", "1804800"], ["cf/policy0/cpuinfo_max_freq", "2016000"]]:
		var f246 := FileAccess.open(root246 + "/" + kv246[0], FileAccess.WRITE)
		f246.store_string(kv246[1])
		f246.close()
	var perf246 := FramePerfLog.new()
	perf246.power_root = root246 + "/ps"
	perf246.cpufreq_root = root246 + "/cf"
	var line246 := perf246.line("stream: not streaming", 90.0, "background Artemis")
	assert(line246.contains("display 90 Hz") and line246.contains("processor clocks 1.8 of 2.0 GHz") and line246.contains("battery 74%, discharging, battery 9.8 W"), line246)
	# [STALL] after 3 seconds under 60% of the display rate; end when back.
	var stall249 := FrameStallProbe.new()
	var drawn249 := 0
	assert(stall249.second(drawn249, 144.0).is_empty())
	for i in 2:
		drawn249 += 72
		assert(stall249.second(drawn249, 144.0).is_empty())
	drawn249 += 72
	var start249 := stall249.second(drawn249, 144.0)
	assert(start249.size() == 1 and start249[0].begins_with("[STALL] start #1: 72 frames") and start249[0].contains("driver switches"), str(start249))
	drawn249 += 143
	var end249 := stall249.second(drawn249, 144.0)
	assert(end249.size() == 1 and end249[0].begins_with("[STALL] end #1"), str(end249))
	drawn249 += 72
	assert(stall249.second(drawn249, 72.0).is_empty(), "72 frames at 72 Hz is full rate")
	assert(FileAccess.get_file_as_string("res://steam-frame/package/install.sh").contains('--set-settings-int "steam.app.$APPNUM.framesToThrottle" 0'))
	var st246 := FramePerfLog.stream({"elapsed_us": 5000000, "total_frames": 450, "received_frames": 449, "rendered_frames": 440, "network_lost_frames": 1, "decode_time_us": 898000}, 50000)
	assert(st246.contains("90 fps sent") and st246.contains("0.22% lost") and st246.contains("decode 2.00 ms") and st246.contains("bitrate set 50 Mbit/s"), st246)
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains('main._log("[SETTING] %s %s: %s"'))
	var cpp246 := FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp")
	assert(cpp246.contains("GetFrameTimings") and cpp246.contains("[COMPOSITOR]"))
	# At 144 Hz Artemis shows as Black (choice kept); another background chosen over the room takes the sky's layers away.
	var sc233 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(SettingsController.ARTEMIS_MAX_HZ > 90.0 and SettingsController.ARTEMIS_MAX_HZ < 120.0) # Artemis at 90 Hz and below
	var as239 := AppSettings.new()
	assert(not as239.frame_safeguards_shown and as239.bg_rate_guard() and as239.camera_limit() == 0) # Hidden = on
	as239.frame_bg_rate_guard = false; as239.frame_camera_limit = 2
	assert(as239.bg_rate_guard() and as239.camera_limit() == 0)
	as239.frame_safeguards_shown = true
	assert(not as239.bg_rate_guard() and as239.camera_limit() == 2)
	assert(AppSettings.new().frame_bg_rate_guard and sc233.contains("not (main.settings.passthrough_enabled or room_view_on)") and sc233.contains("func background_label() -> String:"))
	assert(sc233.contains("	bg_mode = shown_background(bg_mode)\n	_hide_all_backgrounds()") and sc233.contains("if main.get(\"sky_layers\") and mode != main.ARTEMIS_LAYERS_MODE and main.settings.passthrough_enabled:"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("settings_controller.display_rate_changed()"))
	# The narrow seam is the only one: the largest 32-bit float below 2 pi (Sky Seam option gone).
	var fb219 := PackedFloat32Array([SkyLayers.CYL_ANGLE])
	assert(float(fb219[0]) < TAU and float(fb219[0]) == SkyLayers.CYL_ANGLE and TAU - SkyLayers.CYL_ANGLE < 0.000001, "seam stays below 2 pi as a 32-bit float")
	var f2pi := PackedFloat32Array([TAU])
	assert(float(f2pi[0]) > TAU, "2 pi in 32 bits is a hair over: why a full circle is refused")
	assert(SkyLayers.cyl_angle() == SkyLayers.CYL_ANGLE)
	assert(SkyLayers.cylinder_shader().code.contains("(UV.x - 0.5) * %.8f;" % SkyLayers.CYL_ANGLE))
	assert(FileAccess.get_file_as_string("res://src/menu_schema.gd").find("_ui_sky_seam_btn") < 0)
	# Artemis Version (this run only): Base is the normal picture; an option is only used if its file is there.
	assert(SkyLayers.version == "" and SkyLayers.full_file() == SkyLayers.FULL_FILE)
	SkyLayers.version = "no-such-version"
	assert(SkyLayers.full_file() == SkyLayers.FULL_FILE)
	SkyLayers.version = ""
	for v219 in SkyLayers.versions():
		if v219 in [SkyLayers.LONG_FADE, SkyLayers.ORIGINAL_FADE]:
			continue
		assert(FileAccess.file_exists("res://src/assets/sky/%s%s.webp.bin" % [SkyLayers.OPTION_PREFIX, v219]))
	assert(FileAccess.get_file_as_string("res://export_presets.cfg").contains("src/assets/sky/artemis_schluter*.bin"), "options are packed")
	# Godot's layout: the cylinder's middle faces -Z, then +X; the square's top edge points to +Z and it faces down.
	var a177 := -0.5 * PI + (0.75 - 0.5) * SkyLayers.CYL_ANGLE
	assert(Vector3(cos(a177), 0, sin(a177)).distance_to(Vector3(1, 0, 0)) < 0.001, "three quarters across is +X")
	var mainsrc177 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(mainsrc177.contains("var layers_now: bool = bg_mode == main.ARTEMIS_LAYERS_MODE and not _screen_drawn_in_scene()") and mainsrc177.contains("main.get_viewport().transparent_bg = layers_now") and mainsrc177.contains("main.sky_layers.hide_layers()"))
	# Two layers (the earlier floor square and controller layers gone: SteamVR's limit on layer pictures);
	# the sky as light added to Nightfall's own picture (premultiplied, no opacity), so the controllers show through where the sky is black.
	assert(SkyLayers.CYL_SORT < 0) # Controller layers back, at the lowest priority (below)
	var cyl180 := SkyLayers.cylinder_shader().code
	assert(cyl180.contains("render_mode blend_premul_alpha;") and cyl180.contains("COLOR = straight(refade(sky_at(d), up, FRAGCOORD.xy, atan(d.x, d.z), uv) * edge, 1.0 - overhead_share(up));"))
	# One layer; above 55 degrees the sky sphere draws only the overhead patch, handing over between 50 and 55.
	# The patch overhead a layer again (a flat square facing down), the sky sphere hidden with the layers: nothing of the sky in the 3D scene.
	var sl205 := FileAccess.get_file_as_string("res://src/sky_layers.gd")
	assert(sl205.contains('_cap.name = "SkyLayerOverhead"') and SkyLayers.CAP_FADE_FROM_DEG == 50.0 and SkyLayers.CAP_FADE_TO_DEG == 55.0 and SkyLayers.CAP_SORT > SkyLayers.CYL_SORT)
	assert(90.0 - SkyLayers.CAP_REACH_DEG < SkyLayers.CAP_FADE_FROM_DEG, "the square reaches below the hand-over")
	assert(SkyLayers.cap_shader().code.contains("COLOR = straight(sky_at(d), overhead_share(up));"), "the two shares add up to one")
	var sc205 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(not sc205.contains("overhead_from_deg = SkyLayers.CAP_FADE_FROM_DEG") and sc205.count("# The patch overhead is a layer too") == 2)
	var over184 := NightSky._show_shader(true, true, true, 50.0).code
	assert(over184.contains("float w = overhead_weight(dir);") and over184.contains("discard;") and over184.contains("ALBEDO = lean_sky(UV, dir) * w;") and over184.contains("smoothstep(50.00000000, 55.00000000"))
	assert(NightSky._see_through_shader(true, true, true, 50.0).code.contains("ALBEDO = lean_sky(UV, dir) * fade * w;") and not NightSky._show_shader(true, true, true).code.contains("overhead_weight"), "the whole sky as before otherwise")
	assert(cyl180.contains("smoothstep(0.0, 0.35, t)"), "the band's upper edge faded over 35% of its height in the layer")
	# Every placeholder filled (a stray percent sign in the shader text once left them all unfilled, and the shader broken).
	assert(not cyl180.contains("%.8f") and not cyl180.contains("%s") and cyl180.contains("float h = %.8f - UV.y" % tan(deg_to_rad(55.0))))
	for code184 in [NightSky._show_shader(true, true, true, 50.0).code, NightSky._see_through_shader(true, true, true, 50.0).code]:
		assert(not code184.contains("%s") and not code184.contains("%.8f"))
	# Premultiplied colour as stored, opacity its brightest channel (an earlier divided colour showed a white moon and confetti stars).
	assert(cyl180.contains("return vec4(s, max(max(s.r, s.g), s.b));") and cyl180.contains("return vec4(s * fade, 2.0 / 255.0);") and not cyl180.contains("s / a"))
	assert(cyl180.contains("max(col - vec3(1.0 / 255.0), vec3(0.0))"), "the void's darkest level down to true black: it adds nothing")
	assert(mainsrc177.contains("main.sky_layers.set_fade(fade, true)") and not mainsrc177.contains("controller_layers") and not mainsrc177.contains("main.world_env.environment.background_color = Color(0, 0, 0, 0)\n\t\t\tmain.sky_layers"))
	assert(SkyLayers.BOTTOM_DEG >= 13.0 and SkyLayers.CYL_SIZE.y >= int(1306.0 * (1.0 + tan(deg_to_rad(SkyLayers.BOTTOM_DEG)))), "about 22.8 texels a degree up the cylinder too")
	# Hidden screen layers give up their pictures on the Frame (SteamVR's limit on layer pictures); a census line in the log.
	var clm183 := FileAccess.get_file_as_string("res://src/composition_layer_manager.gd")
	assert(clm183.contains("s.comp_cylinder.set_layer_viewport(null)") and clm183.contains("eye_layer.set_layer_viewport(null)") and clm183.contains("s.comp_cylinder_left.set_layer_viewport(s.comp_viewport_left)") and clm183.contains("scr.comp_layer.set_layer_viewport(scr.comp_viewport)"))
	# Often-hidden layers give up their pictures after 10 s hidden and get them back when shown; the menu and keyboard keep theirs.
	assert(LayerCensus.freeable("CompMarkerLeftLayer") and LayerCensus.freeable("NoticeLayer") and LayerCensus.freeable("CompScreenControlsQuad_v2") and LayerCensus.freeable("LeftCompCursorLayer") and not LayerCensus.freeable("CompUILayer") and not LayerCensus.freeable("CompKBLayer") and not LayerCensus.freeable("CompCursorLayer") and not LayerCensus.freeable("SkyLayerCylinder"))
	assert(FileAccess.get_file_as_string("res://main.gd").contains("var census := LayerCensus.new()") and FileAccess.get_file_as_string("res://src/layer_census.gd").contains('"[LAYERS] " + line'))
	print("All frame 9y tests passed")
	# With the bezel off the screen's layer is the screen's own size, so
	# the stream lines up with the screen the pointer is worked out on (the PC
	# cursor had sat about 1% further out toward every edge).
	assert(CompositionLayerManager.layer_scale_for(false, Vector2i(1920, 1080)) == Vector2.ONE)
	var with_border := CompositionLayerManager.layer_scale_for(true, Vector2i(1920, 1080))
	assert(is_equal_approx(with_border.x, 1936.0 / 1920.0) and is_equal_approx(with_border.y, 1096.0 / 1080.0))
	# SteamVR allows 13 layer pictures (an earlier log); one kept spare.
	assert(LayerCensus.LIMIT == 13 and LayerCensus.SPARE == 1)
	assert(LayerCensus.room_left(11) and not LayerCensus.room_left(12), "a grab bar takes the 12th picture, never the 13th")
	# Only the main screen's controls are ever a layer on the Frame.
	var main185 := _Primary185.new()
	var primary185 := VRScreen.new()
	var other185 := VRScreen.new()
	main185.primary_screen = primary185
	assert(CompositionScreenControls.screen_has_controls_layer(main185, primary185))
	assert(not CompositionScreenControls.screen_has_controls_layer(main185, other185), "other screens: the 3D scene's grab bar")
	assert(FileAccess.get_file_as_string("res://src/composition_screen_controls.gd").contains("if frame and not (screen_has_controls_layer(_scene_root, screen) and _layer_room(layer)):"))
	primary185.free()
	other185.free()
	main185.free()
	# The resting-controller circles drawn in the 3D scene on the Frame.
	var mk185 := CompositionControllerMarkers.SCENE_MARKER_SHADER
	assert(mk185.contains("depth_test_disabled") and mk185.contains("unshaded") and mk185.contains("smoothstep(0.42, 0.405, dist) * 0.3 * alpha_mult"))
	assert(FileAccess.get_file_as_string("res://src/composition_controller_markers.gd").contains("in_scene = MenuSchema._IS_FRAME"))
	# Pass-through no longer changes the 3D stream's size on the Frame.
	# The pass-through column back (cooler with several screens); the sky's programs kept between switches.
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("return AUTO_TABLE[cls][main.settings.passthrough_enabled]\n"))
	assert(NightSky._show_shader(true, true, true, 50.0) == NightSky._show_shader(true, true, true, 50.0) and NightSky._see_through_shader(true, true) == NightSky._see_through_shader(true, true), "the same program, not made again")
	assert(NightSky._show_shader(true, true) != NightSky._see_through_shader(true, true))
	# Advanced Settings > Resting Circles, on unless turned off.
	assert(AppSettings.new().rest_circles and FileAccess.get_file_as_string("res://main.gd").contains("is_xr_active and settings.rest_circles,"))
	assert(FileAccess.get_file_as_string("res://src/menu_schema.gd").contains('&"_ui_rest_circles_btn", &"_ui_put_down_btn", &"_ui_cursor_size_btn"]]'))   # In Controllers & Cursor
	# The layer from the one 8192 x 4096 picture, its black kept as stored.
	var full185 := NightSky.read_ready_made(SkyLayers.FULL_FILE)
	assert(full185 != null and full185.get_size() == Vector2i(8192, 4096), "the whole picture in one file")
	var cap185 := NightSky.read_ready_made(NightSky.READY_CAPS[NightSky.READY_ARTEMIS_SCHLUTER])
	assert(cap185 != null and cap185.get_size() == Vector2i(2048, 2048), "the overhead cut from the 8192 picture, as sharp as the layer")
	# Another screen's grab bar (in the 3D scene) shows when pointed near, and Bar Shown keeps every screen's bar up.
	var bar186 := FileAccess.get_file_as_string("res://src/screen_shortcut_bar.gd")
	assert(bar186.contains("var bar_vis: bool = (show or extra_bar_revealed(screen) or bar_kept_shown(screen) or main.grabbed_node == screen) and not locked"))
	assert(bar186.contains("return main.device_is_steam_frame and screen != main.primary_screen and controls_are_revealed(screen)"))
	# Controllers as layers, the lowest priority: two pictures taken only with two more left free, given up below two.
	# Both controllers in one picture per eye (two in all), one kept free.
	# None kept free; a refusal makes them give way (LayerCensus.RefusalLogger).
	assert(ControllerLayers.may_take(2) and not ControllerLayers.may_take(1), "two for a pair, none kept free")
	assert(ControllerLayers.must_give_up(-1) and not ControllerLayers.must_give_up(0))
	var rl189 := LayerCensus.RefusalLogger.new()
	rl189._log_message("OpenXR: Failed to get swapchain [ XR_ERROR_LIMIT_REACHED ]", true)
	rl189._log_message("OpenXR: something else", false)
	assert(rl189.count == 1, "the refusal is noticed, nothing else")
	var cen189 := LayerCensus.new()
	cen189.lower_limit(9)
	assert(cen189.effective_limit == 9)
	cen189.lower_limit(2)
	assert(cen189.effective_limit == 4, "never below four")
	cen189.free()
	# An unwanted pair lingers hidden (keeps its pictures) before giving them up; back together only well inside one picture;
	# a closed menu and keyboard give their pictures up when the controllers wait for room; focus logged at a refusal.
	assert(ControllerLayers.LINGER_S >= 3.0 and ControllerLayers.BACK_TOGETHER_DEG < ControllerLayers.MAX_HALF_DEG)
	assert("CompUILayer" in LayerCensus.ROOM_GIVERS and "CompKBLayer" in LayerCensus.ROOM_GIVERS and not LayerCensus.freeable("CompUILayer")) # Back
	assert(FileAccess.get_file_as_string("res://main.gd").contains("layers gave their pictures up before closing")) # Released again at Exit
	assert(FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("census.free_hidden_for_room(2 - free)"))
	assert(FrameSessionWatch.new().get("focused") != null and FileAccess.get_file_as_string("res://src/layer_census.gd").contains("(SteamVR's dashboard over Nightfall)"))
	# The limit learned at a refusal leaves out the refused pictures; every layer gives its picture up before closing.
	assert(FileAccess.get_file_as_string("res://src/layer_census.gd").contains("effective_limit = clampi(mini(effective_limit, held - refused_now), 4, LIMIT)"))
	assert(not FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("census.lower_limit("))
	# A notice always gets shown: the grab bar gives way first (test_notice_layers.gd has the rest).
	assert(LayerCensus.BAR == "CompScreenControls" and FileAccess.get_file_as_string("res://src/composition_layer_manager.gd").contains("census.notice_starts(notice_layer)"))
	# After a quiet spell the census counts on LIMIT again, waiting twice as long after a refused try.
	var lc193 := LayerCensus.new()
	lc193.effective_limit = 10
	lc193._refusal_logger = LayerCensus.RefusalLogger.new()
	lc193._watch_refusals(LayerCensus.PROBE_AFTER_S + 0.1)
	assert(lc193.effective_limit == LayerCensus.LIMIT and lc193._probing)
	lc193.free()
	# The other hand's pointer gives way to the controllers while that hand isn't in use.
	var xi194 := FileAccess.get_file_as_string("res://src/xr_interaction.gd")
	assert(xi194.contains("if _secondary_cursor_allowed():\n			main.composition_pointers.show_secondary(") and XRInteraction.SECONDARY_IN_USE_MS == 4000)
	assert(xi194.contains("	if not MenuSchema._IS_FRAME:\n		return true\n	var cl = main.get(\"controller_layers\")")) # Never pushes the controllers back, in use or not
	# Passthrough off with the sky layer shown keeps the sphere to the patch overhead.
	assert(FileAccess.get_file_as_string("res://src/settings_controller.gd").contains("and not main.settings.passthrough_enabled and main.sky_layers.is_shown():\n		return\n	if main.night_sky:\n		main.night_sky.overhead_from_deg = -1.0"))
	# No lambda on the OpenXR interface's signals in the session watch (it is a RefCounted).
	var fsw := FileAccess.get_file_as_string("res://src/frame_session_watch.gd")
	assert(fsw.contains("_set_focused.bind(true)") and not fsw.contains("func(): focused"))
	# Steam stopping the game stops only the launcher script, which stops Nightfall and writes how the run ended.
	var sh201 := FileAccess.get_file_as_string("res://steam-frame/package/nightfall.sh")
	assert(sh201.contains("-p KillMode=mixed -p TimeoutStopSec=20") and sh201.contains(': >"$HERE/logs/please-close"') and FileAccess.get_file_as_string("res://main.gd").contains('const CLOSE_REQUEST_FILE := "logs/please-close"') and sh201.contains("trap stop_nightfall TERM INT HUP") and sh201.contains("Steam or SteamVR stopped the game (Exit Game); Nightfall exited with $CODE"))
	var m191 := FileAccess.get_file_as_string("res://main.gd")
	# The stream is stopped (as Disconnect does) before Exit, Restart and a close from SteamVR end Nightfall.
	assert(m191.count("	await stop_stream_before_exit()\n	await release_layers_before_exit()") == 4) # Back: also Exit Game
	assert(FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("if st.unwanted_for >= LINGER_S or not wanted:")) # Lingers again
	assert(FileAccess.get_file_as_string("res://src/welcome_screen.gd").contains("exit_btn.pressed.connect(func(): main.exit_app())"))
	# Controllers in Front (Advanced Settings), on by default, saved, and off keeps them in the 3D scene.
	assert(AppSettings.new().controllers_in_front == true)
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").contains('"controller", "controllers_in_front"'))
	assert(FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("main.comp.in_use and main.settings.controllers_in_front"))
	assert(ControllerLayers.SECOND_SIZE < ControllerLayers.SIZE and FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("_sets = [_make_set(0, SIZE), _make_set(1, SECOND_SIZE)]"), "a second pair for the controller held apart")
	var eye188 := Vector3.ZERO
	assert(ControllerLayers.fits(eye188, [Vector3(-0.15, -0.3, -0.4), Vector3(0.15, -0.3, -0.4)]), "two hands held together: one picture")
	assert(not ControllerLayers.fits(eye188, [Vector3(-0.6, -0.2, -0.3), Vector3(0.6, -0.2, -0.3)]), "arms spread wide: the second in the 3D scene")
	assert(FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("lamp.layers = VIS_LAYER") and FileAccess.get_file_as_string("res://src/controller_layers.gd").contains("lamp.light_cull_mask = VIS_LAYER"), "a lamp lights the small pictures (an earlier black controllers)")
	assert(ControllerLayers.VIS_LAYER != FrameSharpCurve.LAYER_LEFT and ControllerLayers.VIS_LAYER != FrameSharpCurve.LAYER_RIGHT and ControllerLayers.VIS_LAYER == 1 << 17)
	assert(ControllerLayers.SORT_ORDER > CompositionPanelLayers.UI_SORT_ORDER and ControllerLayers.SORT_ORDER > 1100, "in front of the menu, keyboard and notices")
	var cl187 := FileAccess.get_file_as_string("res://src/controller_layers.gd")
	assert(cl187.contains("RenderingServer.call_on_render_thread(_read_eyes)") and not cl187.contains("get_transform_for_view(eye"), "the eyes read on the drawing thread (an earlier black controllers)")
	assert(cl187.contains("EYE_VISIBILITY_LEFT if eye == 0 else OpenXRCompositionLayer.EYE_VISIBILITY_RIGHT"))
	var cyl185 := SkyLayers.cylinder_shader().code
	assert(cyl185.contains("uniform bool one_picture = false;") and cyl185.contains("if (one_picture) {\n\t\treturn col;"))
	# Where the graphics chip's time goes.
	var fd203 := "pos:\t0\nflags:\t02100002\ndrm-driver:\tmsm\ndrm-client-id:\t17\ndrm-engine-gpu:\t123456789 ns\ndrm-cycles-gpu:\t99\n"
	assert(FrameGpuUse.parse_fdinfo(fd203) == {"id": "17", "ns": 123456789})
	assert(FrameGpuUse.parse_fdinfo("pos:\t0\nflags:\t0\n").is_empty() and FrameGpuUse.parse_fdinfo("drm-driver:\tmsm\ndrm-client-id:\t3\n").is_empty(), "not a client with the counter")
	var sh203 := FrameGpuUse.shares({"1": ["Nightfall.arm64", 0], "2": ["vrcompositor", 1000000000]}, {"1": ["Nightfall.arm64", 18000000000], "2": ["vrcompositor", 13000000000], "3": ["newcomer", 5000000000]}, 60.0)
	assert(is_equal_approx(sh203["Nightfall.arm64"], 30.0) and is_equal_approx(sh203["vrcompositor"], 20.0) and not sh203.has("newcomer"), "shares of the minute; a client new this minute waits for the next")
	assert(FrameGpuUse.describe_shares(sh203) == "Nightfall.arm64 30%, vrcompositor 20% (together 50%)" and FrameGpuUse.describe_shares({}) == "no program's use could be read")
	assert(FrameGpuUse.describe_pictures({"eye pictures": [8.0, 2], "ControllerPicture_0_0": [1.0, 2]}) == "eye pictures 4.00, ControllerPicture_0_0 0.50 (together 4.5 ms)" and FrameGpuUse.describe_pictures({}) == "")
	var root203 := ProjectSettings.globalize_path("user://proc203")
	for d in [root203 + "/42/fd", root203 + "/42/fdinfo", root203 + "/43", root203 + "/self"]:
		DirAccess.make_dir_recursive_absolute(d)
	var wf := func(path: String, text: String) -> void:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	wf.call(root203 + "/42/comm", "Nightfall.arm64\n")
	wf.call(root203 + "/42/fd/5", "")
	wf.call(root203 + "/42/fd/6", "")
	wf.call(root203 + "/42/fdinfo/5", fd203)
	wf.call(root203 + "/42/fdinfo/6", fd203)
	wf.call(root203 + "/43/comm", "vrcompositor\n")
	var scan203 := FrameGpuUse.scan(root203)
	assert(scan203["clients"].size() == 1 and scan203["clients"]["17"] == ["Nightfall.arm64", 123456789], "one client counted once")
	assert(scan203["unseen"].size() == 1 and scan203["unseen"][0] == "vrcompositor", "SteamVR's compositor named when it can't be read")
	assert(FramePowerWatch.describe_other_rails({"vph": 15.0, "gfx": 3.0, "ddr": 1.25, "mx": 0.4}) == "other channels: ddr 1.25, mx 0.40" and FramePowerWatch.describe_other_rails({"vph": 1.0}) == "")
	var m203 := FileAccess.get_file_as_string("res://main.gd")
	assert(m203.contains('_log("[GPU-USE] %s %s"') and m203.contains("RenderingServer.call_on_render_thread(_sample_pictures_gpu.bind(items))") and m203.contains("_gpu_use.finish()"))
	# Small eye pictures while nothing in the 3D scene needs them sharp.
	assert(SettingsController.scene_idle_for(false, false, 1, true, true), "Black, one screen, controllers as layers")
	assert(SettingsController.scene_idle_for(false, false, 1, false, false), "no controller models to draw")
	assert(not SettingsController.scene_idle_for(true, false, 1, true, true), "a screen drawn in the 3D scene")
	assert(not SettingsController.scene_idle_for(false, true, 1, true, true), "a background: its own resolution")
	assert(not SettingsController.scene_idle_for(false, false, 2, true, true), "extra screens: their grab bars are in the 3D scene")
	assert(not SettingsController.scene_idle_for(false, false, 1, true, false), "controllers drawn in the 3D scene")
	assert(SettingsController.IDLE_SCENE_WIDTH == 1728)
	var sc204 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc204.contains("var want_scene := _scene_scale(want)") and sc204.contains("w = mini(w, IDLE_SCENE_WIDTH)"))
	# Every held picture in the log.
	var m206 := FileAccess.get_file_as_string("res://main.gd")
	assert(m206.contains("_watch_stalls(new_video_frame)") and m206.contains('_log("[STALL] %02d:%02d:%02d.%03d picture held %d ms') and m206.contains("const STALL_MS := 80"))
	# The silence check's pactl runs never hold up the main thread (they froze it ~250 ms each time).
	var mic207 := FileAccess.get_file_as_string("res://src/meteor_microphone.gd")
	assert(mic207.contains("WorkerThreadPool.add_task(_collect_input_state.bind(_state_box))") and not mic207.contains('silent for %.0f s: %s" % [now - _silent_since, input_state()]'))
	var main207 := _BindMain134.new()
	var m207 := MeteorMicrophone.new(main207)
	m207._ask_input_state(31.0)
	m207.finish()
	assert(m207._state_task == -1)
	main207.free()
	# A wait for a fresh picture that the stream library didn't ask for is asked for at once.
	var m208 := FileAccess.get_file_as_string("res://main.gd")
	# Without SteamVR's curved layers, "Artemis (layers)" is drawn the normal way (in the 3D scene), over the room too.
	var sc210 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc210.contains("var layers_now: bool = bg_mode == main.ARTEMIS_LAYERS_MODE and not _screen_drawn_in_scene() and curved_layers_offered()"))
	assert(sc210.contains("if on and not _screen_drawn_in_scene() and curved_layers_offered():") and sc210.contains("sky = NightSky.READY_ARTEMIS_SCHLUTER"))
	assert(sc210.count("main.get_viewport().transparent_bg = artemis_as_layers()") == 1)
	assert(m208.contains("t.hour, t.minute, t.second, clock_ms, held, _stall_count"), "the stall's milliseconds from the clock")
	# The launcher stops Nightfall when SteamVR's server goes away under it (it hung with its display lost).
	var sh212 := FileAccess.get_file_as_string("res://steam-frame/package/nightfall.sh")
	assert(sh212.contains("watch_steamvr() {") and sh212.count("    watch_steamvr &\n    WATCHER=$!") == 3 and sh212.contains("pgrep -x vrserver") and sh212.contains("SteamVR went away (its server ended), so the launcher stopped Nightfall"))
	assert(m208.contains("_idr_watch(message)") and m208.contains('message.begins_with("Waiting for IDR frame") and now - _idr_library_asked_s > IDR_ASK_GAP_S') and m208.contains("stream_backend.request_keyframe()"))
	# The stream library is built here again, with overlay patch 0005: no early loss guess
	# without reference frame invalidation, and an IDR asked for with the next whole frame after a loss.
	var port215 := "res://steam-frame/toolchain/overlay-ports/moonlight-common-c/"
	var pf215 := FileAccess.get_file_as_string(port215 + "portfile.cmake")
	var p215 := FileAccess.get_file_as_string(port215 + "0005-strict-idr-late-packets.patch")
	assert(pf215.contains("0004-second-link.patch\n        0005-strict-idr-late-packets.patch\n"), "patch 0005 applied after 0004")
	assert(p215.contains("+                if (isReferenceFrameInvalidationEnabled()) {\n+                    notifyFrameLost(queue->currentFrameNumber, true);"), "the guess only with RFI")
	assert(p215.contains("completed by late packets; kept without an IDR frame") and p215.contains("+        waitingForNextSuccessfulFrame = true;"), "the log line, and the ask with the next whole frame")
	assert(FileAccess.file_exists("res://steam-frame/toolchain/stream-harness/harness.c"), "the packet-order harness is kept")
	assert(m208.contains("With overlay patch 0005 it doesn't get into that state"), "the fallback stays, noted")
	# The original's [CYLDBG] line is out (it was logged every frame while a screen was dragged).
	assert(not m208.contains("CYLDBG") and not FileAccess.get_file_as_string("res://src/xr_interaction.gd").contains("_debug_log_cyl"), "no [CYLDBG] lines")
	# The layer bake blends the sky's texels in linear light (stars keep their light;
	# tools/frame_checks/sky_bake_flux.gd measures it), with the three samplers alike
	# (Godot refuses one function taking samplers whose settings differ).
	var bake216 := SkyLayers.cylinder_shader().code
	assert(bake216.contains("vec3 col = texture_linear(sky, uv, true);") and bake216.contains("texture_linear(band, vec2(uv.x, clamp(t, 0.0, 1.0)), true)") and bake216.contains("texture_linear(cap, c, false)"), "linear-light reads")
	assert(not bake216.contains("textureLod(") and bake216.count("filter_linear_mipmap, repeat_enable;") == 3, "no stored-value reads; samplers alike")
	assert(SkyLayers.cap_shader().code.contains("vec3 texture_linear(sampler2D t, vec2 uv, bool wrap_x)"))
	# The held list.
	assert(MenuSchema.SAFEGUARDS_TIP.begins_with("Enabled:") and MenuSchema.LEGACY_TIP.begins_with("Disabled:"), "Enabled/Disabled or Shown Below")
	var sc248 := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	assert(sc248.contains('return "Shown Below" if main.settings.frame_safeguards_shown else "Enabled"') and sc248.contains('return "Shown Below" if main.settings.frame_legacy_shown else "Disabled"'))
	assert(SettingsController.LOGGING_STARTS == "Logging starts the next time Nightfall starts. Please restart Nightfall to begin logging.")
	assert(MenuSchema.VOICE_COMMANDS_TIPS["On"].contains("saying only a command"))
	var ms248 := FileAccess.get_file_as_string("res://src/menu_schema.gd")
	assert(ms248.contains("On: Artemis backgrounds show as black at 120 and 144 Hz, so the frame rate holds."))
	assert(ms248.contains('"Touch VR Cursor", "Dim",') and ms248.contains('&"cycle_battery_icon", _IS_FRAME'))
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").contains('"put_down_pointer", AppSettings.PUT_DOWN_DIMMED)'))
	assert(AppSettings.new().frame_battery_icon == 0 and FrameHeadsetPanel.BATTERY_ICON_LABELS == ["Off", "Icon", "Number"])
	# One palette for the battery, heat and signal icons.
	var battery_code := FileAccess.get_file_as_string("res://src/frame_headset_panel.gd")
	assert(not battery_code.contains("Color(1, 1, 1, 1)"), "no pure white in the status icons")
	assert(FrameConnection.tone_color(FrameConnection.TONE_OK) == FrameHeadset.TONE_NORMAL and FrameConnection.tone_color(FrameConnection.TONE_BAD) == FrameHeadset.TONE_HOT and FrameConnection.tone_color(FrameConnection.TONE_WARN) == FrameHeadset.TONE_WARM and FrameConnection.tone_color(FrameConnection.TONE_IDLE) == FrameHeadset.TONE_NONE)
	for f in ["res://src/frame_connection.gd", "res://src/frame_connection_panel.gd", "res://src/frame_headset.gd"]:
		assert(not FileAccess.get_file_as_string(f).contains("Color(1.0, 0.72, 0.25") and not FileAccess.get_file_as_string(f).contains("Color(1, 1, 1, 0.9)"), f + " uses StatusPalette")
	assert(FrameHeadsetPanel.battery_color(50, false) == FrameHeadset.TONE_NORMAL and FrameHeadsetPanel.battery_color(15, false) == FrameHeadset.TONE_WARM and FrameHeadsetPanel.battery_color(5, false) == FrameHeadset.TONE_HOT)  # the heat number's colours
	assert(FrameHeadsetPanel.battery_color(15, false) != FrameHeadsetPanel.battery_color(50, false) and FrameHeadsetPanel.battery_color(5, true) == FrameHeadsetPanel.battery_color(50, true))
	# Buttons: a fresh layout is the Default profile, not "None".
	var bmain248 := _BindMain138.new()
	var bb248 := ButtonBindings.new(bmain248)
	bb248.reset_defaults()
	bb248.reset_game_keys()
	bb248.reset_pad_map()
	assert(bb248.is_default_layout())
	assert(FileAccess.get_file_as_string("res://src/button_bindings.gd").contains("if current_profile == \"\" and is_default_layout():"))
	bmain248.free()
	# Voice: "load <name>" and the layout words load only a saved name.
	var vm248 := FileAccess.get_file_as_string("res://src/voice_menu.gd")
	assert(VoiceMenu.LAYOUT_WORDS.has("load") and VoiceMenu.LAYOUT_WORDS.has("layout") and vm248.contains("if not prefixed or only_saved:"))
	# Wake PC: the PC's address is saved from the paired server check.
	assert(FileAccess.get_file_as_string("res://addons/nightfall-stream/src/config/computer_manager.cpp").contains("Saved the PC's network address for Wake PC"))
	# The icon helper gives Steam 20 s after it starts before asking it to launch.
	var ov248 := FileAccess.get_file_as_string("res://steam-frame/overlay/nightfall_overlay.cpp")
	assert(ov248.contains("STEAM_SETTLE_S = 20.0") and ov248.contains("asking it to start Nightfall in %d s"))
	# The log collector takes the three boots before this one.
	assert(FileAccess.get_file_as_string("res://steam-frame/package/collect-steamos-logs.sh").contains("journal-boot-minus-$n.txt"))
	# The dashboard icon's panel: a "Remove this icon" button under the logo (Nightfall still starts).
	assert(ov248.contains("on_remove_button(x, y_down)") and ov248.contains('std::ofstream(root + "/dashboard-icon") << "no\\n";') and ov248.contains("VROverlayInputMethod_Mouse"))
	var panel248 := Image.load_from_file(ProjectSettings.globalize_path("res://steam-frame/package/overlay/panel.png"))
	assert(panel248 != null and panel248.get_size() == Vector2i(1060, 720), "the panel's size matches PANEL_W/PANEL_H")
	# Small "Keep this icon" / "Remove this icon" text; after Keep, the logo alone.
	assert(ov248.contains("on_keep_text(x, y_down)") and ov248.contains('std::ofstream(root + "/dashboard-icon-kept") << "yes\\n";') and ov248.contains("panel_has_button = !kept"))
	var logo262 := Image.load_from_file(ProjectSettings.globalize_path("res://steam-frame/package/overlay/panel-logo.png"))
	assert(logo262 != null and logo262.get_size() == Vector2i(1060, 720) and logo262.get_pixel(530, 650).a == 0.0, "the logo-only panel has no text")
	assert(panel248.get_pixel(317, 640).a > 0.5, "the Keep text is drawn")
	assert(FileAccess.get_file_as_string("res://steam-frame/build-frame.sh").contains("panel-logo-$BUILD.png"))
	# Head Lock goes on while the menu is dragged, and waits while a screen is.
	await process_frame   # nodes count as in the scene only from the first frame on
	var m343 = load("res://main.gd").new()
	var cam343 := Camera3D.new()
	var menu343 := Node3D.new()
	var screen343: VRScreen = load("res://src/vr_screen.tscn").instantiate()
	for n343 in [cam343, menu343, screen343]:
		root.add_child(n343)
	screen343.global_position = Vector3(0, 0, -5)
	menu343.global_position = Vector3(0, -0.5, -1)
	m343.xr_camera = cam343
	m343.ui_panel_3d = menu343
	m343.screen_registry.initialize(screen343)
	m343.settings.head_lock = 1
	m343._process_head_lock(10.0)   # takes the screen's place in the view
	m343.grabbed_node = menu343
	cam343.global_position = Vector3(0, 0, -1)   # a step forward with the menu in hand
	m343._process_head_lock(10.0)
	assert(screen343.global_position.distance_to(Vector3(0, 0, -6)) < 0.01, "the screen keeps its distance")
	assert(menu343.global_position.distance_to(Vector3(0, -0.5, -1)) < 0.001, "the menu is left to the hand")
	m343.grabbed_node = null
	cam343.global_position = Vector3(0, 0, -2)
	m343._process_head_lock(10.0)
	assert(screen343.global_position.distance_to(Vector3(0, 0, -7)) < 0.01 and menu343.global_position.distance_to(Vector3(0, -0.5, -2)) < 0.01, "let go: both follow")
	m343.grabbed_node = screen343
	cam343.global_position = Vector3(0, 0, -3)
	m343._process_head_lock(10.0)
	assert(screen343.global_position.distance_to(Vector3(0, 0, -7)) < 0.001, "a screen in hand: Head Lock waits")
	m343.grabbed_node = null
	m343.grabbed_corner_idx = 0
	m343._process_head_lock(10.0)
	m343._process_head_lock(10.0)
	assert(screen343.global_position.distance_to(Vector3(0, 0, -7)) < 0.001, "a screen being resized: it waits too")
	for n343 in [cam343, menu343, screen343]:
		n343.free()
	m343.free()
	quit()

class _Primary185 extends Node:
	var primary_screen = null

class KbStub116 extends Node3D:
	var mesh_instance := MeshInstance3D.new()

class KbOwner115 extends Node3D:
	var device_is_steam_frame := true

class _BindMain134 extends Node:
	var settings := AppSettings.new()
	func _log(_m: String) -> void:
		pass

class _BindMain138 extends _BindMain134:
	var controller_mapper = null
	var left_hand = null
	var right_hand = null
	var ui_controller = null
	var state_manager := _State138.new()

class _LightMain extends Node:
	var xr_camera: Node3D
	var world_env = null

class _State138 extends RefCounted:
	func save_state() -> void:
		pass

static func _row_mean_244(img: Image, down_deg: float) -> float:
	var y := int(round((90.0 + down_deg) / 180.0 * img.get_height() - 0.5))
	var sum := 0.0
	for x in range(0, img.get_width(), 4):
		var c := img.get_pixel(x, y)
		sum += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
	return sum / (img.get_width() / 4)
