class_name SettingsPersistence
extends RefCounted

## ConfigFile encoding and legacy migrations for typed settings objects.
## This codec does not touch UI, renderers, stream sessions, or filesystem paths.

## The backgrounds offered on the Steam Frame (main.FRAME_BACKGROUND_ORDER).
const FRAME_BACKGROUNDS_OFFERED := [0, 1, 2, 3, 19, 20, 21]   # Black, Ash, Snow, Data, Artemis (19), Artemis Bright (20), SteamVR (21)
const BRIGHTNESS_VALUES: Array = [-20, -10, 0, 10, 20]
const PICTURE_SCALE_VALUES: Array = [50, 75, 100, 125, 150]
# The renderer allows up to +24 dB; a soft limiter keeps loud passages from clipping.
const AUDIO_BOOST_VALUES: Array = [0, 3, 6, 9, 12, 15, 18, 21, 24]

static func write_app(config: ConfigFile, settings: AppSettings) -> void:
	config.set_value("meta", "settings_version", AppSettings.APP_STATE_VERSION)
	config.set_value("browser", "resolution", settings.browser_resolution)
	config.set_value("screen", "bezel", settings.bezel_enabled)
	config.set_value("screen", "passthrough_enabled", settings.passthrough_enabled)
	config.set_value("screen", "background_mode", settings.background_mode)
	config.set_value("screen", "sharpen_mode", settings.sharpen_mode)
	config.set_value("screen", "brightness_pct", settings.brightness_pct)
	config.set_value("screen", "contrast_pct", settings.contrast_pct)
	config.set_value("screen", "gamma_pct", settings.gamma_pct)
	config.set_value("screen", "ambient_mode", settings.ambient_mode)
	config.set_value("screen", "ambient_color_v2", settings.ambient_color)
	config.set_value("screen", "cursor_mode", settings.cursor_mode)
	config.set_value("screen", "pointer_steady", settings.pointer_steady)
	config.set_value("screen", "double_click_mode", settings.double_click_mode)
	config.set_value("controller", "mouse_follows_pointer", settings.mouse_follows_pointer)
	config.set_value("screen", "high_refresh_rates", settings.high_refresh_rates)
	config.set_value("screen", "passthrough_fade_pct", settings.passthrough_fade_pct)
	config.set_value("screen", "codec_preference", settings.codec_preference)
	config.set_value("screen", "grid_mode_enabled", settings.grid_mode_enabled)
	config.set_value("diagnostics", "performance_overlay", settings.performance_overlay_enabled)
	config.set_value("ai_3d", "gpu_priority_mode", settings.ai_3d_gpu_priority)
	config.set_value("controller", "hand_tracking_enabled", settings.tracking_mode)
	config.set_value("stream", "auto_reconnect", settings.auto_reconnect_enabled)
	config.set_value("stream", "quick_start", settings.quick_start_enabled)
	config.set_value("stream", "audio_boost_db", settings.audio_boost_db)
	config.set_value("stream", "android_audio_output", settings.android_audio_output)
	config.set_value("stream", "microphone", settings.microphone_enabled)
	config.set_value("stream", "idle_timeout_min", settings.idle_timeout_min)
	config.set_value("local_capture", "restore_token", settings.pipewire_restore_token)
	config.set_value("stream", "usb_link_enabled", settings.usb_link_enabled)
	config.set_value("stream", "hdr_enabled", settings.hdr_enabled)
	config.set_value("stream", "play_audio_on_pc", settings.play_audio_on_pc)
	config.set_value("controller", "show_controller_models", settings.show_controller_models)
	config.set_value("controller", "sleep_when_put_down", settings.sleep_when_put_down)
	config.set_value("controller", "gamepad_face_swap", settings.gamepad_face_swap)
	config.set_value("controller", "gamepad_layout", settings.gamepad_layout)
	config.set_value("controller", "cursor_follow", settings.cursor_follow)
	config.set_value("controller", "put_down_pointer", settings.put_down_pointer)
	config.set_value("controller", "show_pointer_ray", settings.show_pointer_ray)
	config.set_value("screen", "icon_backdrop", settings.icon_backdrop)
	config.set_value("screen", "eye_resolution_auto", settings.eye_resolution_auto)
	config.set_value("controller", "rest_circles", settings.rest_circles)
	config.set_value("controller", "controllers_in_front", settings.controllers_in_front)
	config.set_value("screen", "frame_bar_show", settings.frame_bar_show)
	config.set_value("screen", "frame_cursor_size_pct", settings.frame_cursor_size_pct)
	config.set_value("controller", "beam_fade_pct", settings.beam_fade_pct)
	config.set_value("controller", "beam_style", settings.beam_style)
	config.set_value("controller", "beam_color", settings.beam_color)
	config.set_value("screen", "cursor_color", settings.cursor_color)
	config.set_value("controller", "controller_color", settings.controller_color)
	for kind in ["cursor", "beam", "controller", "glow"]:
		config.set_value("colors", kind + "_hue", settings.get(kind + "_hue"))
		config.set_value("colors", kind + "_tone", settings.get(kind + "_tone"))
		config.set_value("colors", kind + "_hex", settings.get(kind + "_hex"))
	config.set_value("controller", "beam_length", settings.beam_length)
	config.set_value("controller", "controller_finish", settings.controller_finish)
	config.set_value("controller", "frame_pad_hides_ray", settings.frame_pad_hides_ray)
	config.set_value("controller", "frame_pad_stick_shortcut", settings.frame_pad_stick_shortcut)
	config.set_value("controller", "frame_pad_icon_always", settings.frame_pad_icon_always)
	config.set_value("controller", "frame_hide_pc_cursor", settings.frame_hide_pc_cursor)
	config.set_value("display", "frame_flat_3d", settings.frame_flat_3d)
	config.set_value("display", "frame_fast_filter", settings.frame_fast_filter)
	config.set_value("display", "frame_curved_layer", settings.frame_curved_layer)
	config.set_value("display", "frame_bg_res2", settings.frame_bg_res)  # a key of its own: an older key's steps meant other widths
	config.set_value("display", "frame_scene_res", settings.frame_scene_res)
	config.set_value("display", "frame_heat_icon", settings.frame_heat_icon)
	config.set_value("display", "frame_battery_icon", settings.frame_battery_icon)
	config.set_value("display", "clipboard_sharing", settings.clipboard_sharing)
	config.set_value("display", "frame_heat_warning", settings.frame_heat_warning)
	config.set_value("display", "frame_foveation", settings.frame_foveation)
	config.set_value("display", "frame_legacy_shown", settings.frame_legacy_shown)
	config.set_value("display", "frame_depth_model", settings.frame_depth_model)
	config.set_value("display", "frame_depth_rate", settings.frame_depth_rate)
	config.set_value("display", "frame_camera_limit", settings.frame_camera_limit)
	config.set_value("display", "frame_bg_rate_guard", settings.frame_bg_rate_guard)
	config.set_value("display", "frame_safeguards_shown", settings.frame_safeguards_shown)
	config.set_value("display", "frame_curve_amount", settings.frame_curve_amount)
	config.set_value("display", "ambient_strength", settings.ambient_strength)
	config.set_value("display", "ambient_size", settings.ambient_size)
	config.set_value("display", "keyboard_trackpad", settings.keyboard_trackpad)
	config.set_value("display", "keyboard_panel", settings.keyboard_panel)
	config.set_value("display", "keyboard_win_custom", settings.keyboard_win_custom)
	config.set_value("controller", "haptics", settings.haptics)
	config.set_value("controller", "mic_key_mode", settings.mic_key_mode)
	config.set_value("display", "head_lock", settings.head_lock)
	config.set_value("display", "head_lock_last_on", settings.head_lock_last_on)
	config.set_value("display", "keep_room_position", settings.keep_room_position)
	config.set_value("display", "hide_in_room_view", settings.hide_in_room_view)
	config.set_value("controller", "frame_cursor_by_host", settings.frame_cursor_by_host)
	config.set_value("display", "screen_start_distance", settings.screen_start_distance)
	config.set_value("controller", "voice_require_prefix", settings.voice_require_prefix)
	config.set_value("controller", "voice_confirm", settings.voice_confirm)
	config.set_value("controller", "voice_commands", settings.voice_commands)
	config.set_value("display", "frame_meteor_hint_hidden", settings.frame_meteor_hint_hidden)
	config.set_value("display", "frame_logging", settings.frame_logging)
	config.set_value("controller", "voice_model", settings.voice_model)
	config.set_value("controller", "frame_voice_eases_depth", settings.frame_voice_eases_depth)
	config.set_value("controller", "frame_voice_threads", settings.frame_voice_threads)
	config.set_value("display", "frame_smooth_video", settings.frame_smooth_video)
	config.set_value("display", "frame_link_mode", settings.frame_link_mode)
	config.set_value("display", "node_switch_level", settings.node_switch_level)
	config.set_value("display", "frame_link_untold", settings.frame_link_untold)
	config.set_value("display", "keyboard_follows_screen", settings.keyboard_follows_screen)
	config.set_value("display", "menu_spot", settings.menu_spot)
	config.set_value("display", "keyboard_spot", settings.keyboard_spot)
	config.set_value("general", "language", settings.language)

static func read_app(
		config: ConfigFile,
		settings: AppSettings,
		passthrough_supported: bool,
		sharpen_choices: Array) -> Dictionary:
	settings.bezel_enabled = config.get_value(
		"screen", "bezel", AppSettings.DEFAULT_BEZEL_ENABLED)
	var browser_resolution = config.get_value("browser", "resolution", AppSettings.DEFAULT_BROWSER_RESOLUTION)
	settings.browser_resolution = browser_resolution if typeof(browser_resolution) == TYPE_INT and browser_resolution in [0, 1] else AppSettings.DEFAULT_BROWSER_RESOLUTION
	settings.background_mode = config.get_value(
		"screen", "background_mode", AppSettings.DEFAULT_BACKGROUND_MODE)
	# Steam Frame: backgrounds saved by older builds that no longer exist read
	# as Night Sky.
	if settings.background_mode is int and settings.background_mode >= 24:
		settings.background_mode = 4
	# Steam Frame: every moon sky an older build saved (9 to 18) reads as
	# Artemis (19, as layers).
	if MenuSchema._IS_FRAME and settings.background_mode is int and settings.background_mode >= 9 and settings.background_mode <= 18:
		settings.background_mode = 19
	# Steam Frame: a test version of Artemis Bright that is gone (22).
	if MenuSchema._IS_FRAME and settings.background_mode is int and settings.background_mode in [22, 23]:
		settings.background_mode = 20
	# Steam Frame: only the offered backgrounds; a saved choice of
	# another sky that is held back reads as Black.
	if MenuSchema._IS_FRAME and settings.background_mode is int and not FRAME_BACKGROUNDS_OFFERED.has(settings.background_mode):
		settings.background_mode = 0

	var result := {"current_passthrough_value": null}
	# The current key takes precedence when both formats exist. Old files stored
	# passthrough and background together as 0=on, 1-5=background while off.
	if config.has_section_key("screen", "passthrough_enabled"):
		var raw_saved = config.get_value(
			"screen", "passthrough_enabled", AppSettings.DEFAULT_PASSTHROUGH_ENABLED)
		settings.passthrough_enabled = raw_saved and passthrough_supported
		result.current_passthrough_value = raw_saved
	elif config.has_section_key("screen", "passthrough"):
		var old := clampi(config.get_value("screen", "passthrough", 0), 0, 5)
		if passthrough_supported:
			settings.passthrough_enabled = old == 0
			settings.background_mode = maxi(old - 1, 0)
		else:
			settings.passthrough_enabled = false
			settings.background_mode = old
	else:
		settings.passthrough_enabled = AppSettings.DEFAULT_PASSTHROUGH_ENABLED

	var max_sharpen_mode: int = sharpen_choices.max() if not sharpen_choices.is_empty() else 0
	settings.sharpen_mode = clampi(config.get_value(
		"screen", "sharpen_mode", AppSettings.DEFAULT_SHARPEN_MODE), 0, max_sharpen_mode)
	if not sharpen_choices.has(settings.sharpen_mode):
		settings.sharpen_mode = AppSettings.DEFAULT_SHARPEN_MODE
	settings.brightness_pct = config.get_value(
		"screen", "brightness_pct", AppSettings.DEFAULT_BRIGHTNESS_PCT)
	# The Frame's sliders save steps between the buttons' values.
	if not (settings.brightness_pct is int and settings.brightness_pct >= -20 and settings.brightness_pct <= 20 and settings.brightness_pct % 2 == 0):
		settings.brightness_pct = AppSettings.DEFAULT_BRIGHTNESS_PCT
	settings.contrast_pct = config.get_value(
		"screen", "contrast_pct", AppSettings.DEFAULT_CONTRAST_PCT)
	if not (settings.contrast_pct is int and settings.contrast_pct >= 50 and settings.contrast_pct <= 150 and settings.contrast_pct % 5 == 0):
		settings.contrast_pct = AppSettings.DEFAULT_CONTRAST_PCT
	settings.gamma_pct = config.get_value(
		"screen", "gamma_pct", AppSettings.DEFAULT_GAMMA_PCT)
	if not (settings.gamma_pct is int and settings.gamma_pct >= 50 and settings.gamma_pct <= 150 and settings.gamma_pct % 5 == 0):
		settings.gamma_pct = AppSettings.DEFAULT_GAMMA_PCT
	settings.ambient_mode = clampi(
		config.get_value("screen", "ambient_mode", AppSettings.DEFAULT_AMBIENT_MODE), 0, 3)
	# reordered the colours (White, Red, Orange, Yellow, Green, Blue,
	# Purple); older saves used White, Warm, Red, Green, Blue, Purple, Yellow.
	if config.has_section_key("screen", "ambient_color_v2"):
		settings.ambient_color = clampi(int(config.get_value("screen", "ambient_color_v2", AppSettings.DEFAULT_AMBIENT_COLOR)), 0, 6)
	else:
		var old := clampi(int(config.get_value("screen", "ambient_color", AppSettings.DEFAULT_AMBIENT_COLOR)), 0, 6)
		settings.ambient_color = [0, 2, 1, 4, 5, 6, 3][old]
	settings.cursor_mode = config.get_value(
		"screen", "cursor_mode", AppSettings.DEFAULT_CURSOR_MODE)
	var saved_steady = config.get_value(
		"screen", "pointer_steady", AppSettings.DEFAULT_POINTER_STEADY)
	if saved_steady is bool:
		settings.pointer_steady = 1 if saved_steady else 0
	else:
		settings.pointer_steady = clampi(int(saved_steady), 0, 4)
	settings.double_click_mode = clampi(config.get_value(
		"screen", "double_click_mode", AppSettings.DEFAULT_DOUBLE_CLICK_MODE), 0, 1)
	settings.mouse_follows_pointer = bool(config.get_value(
		"controller", "mouse_follows_pointer", AppSettings.DEFAULT_MOUSE_FOLLOWS_POINTER))
	settings.high_refresh_rates = bool(config.get_value(
		"screen", "high_refresh_rates", AppSettings.DEFAULT_HIGH_REFRESH_RATES))
	var fade := int(config.get_value("screen", "passthrough_fade_pct", AppSettings.DEFAULT_PASSTHROUGH_FADE_PCT))
	settings.passthrough_fade_pct = fade if PassthroughFade.valid(fade) else AppSettings.DEFAULT_PASSTHROUGH_FADE_PCT
	settings.codec_preference = config.get_value(
		"screen", "codec_preference", AppSettings.DEFAULT_CODEC_PREFERENCE)
	settings.grid_mode_enabled = config.get_value(
		"screen", "grid_mode_enabled", AppSettings.DEFAULT_GRID_MODE_ENABLED)
	settings.performance_overlay_enabled = config.get_value(
		"diagnostics", "performance_overlay", AppSettings.DEFAULT_PERFORMANCE_OVERLAY_ENABLED)
	# "gpu_priority_mode" is 0 Stream / 1 Adaptive / 2 AI 3D. Older saves only have
	# "gpu_priority" (0 Stream / 1 AI 3D), so map that across when the new key is absent.
	if config.has_section_key("ai_3d", "gpu_priority_mode"):
		settings.ai_3d_gpu_priority = clampi(config.get_value("ai_3d", "gpu_priority_mode"), 0, 2)
	else:
		var legacy_priority := clampi(config.get_value(
			"ai_3d", "gpu_priority", AppSettings.DEFAULT_AI_3D_GPU_PRIORITY), 0, 1)
		settings.ai_3d_gpu_priority = 2 if legacy_priority == 1 else 0
	var raw_tracking = config.get_value(
		"controller", "hand_tracking_enabled", AppSettings.DEFAULT_TRACKING_MODE)
	settings.tracking_mode = (1 if raw_tracking else 0) if raw_tracking is bool else int(raw_tracking)
	settings.auto_reconnect_enabled = config.get_value(
		"stream", "auto_reconnect", AppSettings.DEFAULT_AUTO_RECONNECT_ENABLED)
	settings.quick_start_enabled = config.get_value(
		"stream", "quick_start", AppSettings.DEFAULT_QUICK_START_ENABLED)
	settings.audio_boost_db = config.get_value(
		"stream", "audio_boost_db", AppSettings.DEFAULT_AUDIO_BOOST_DB)
	# Steam Frame also allows quieter levels (multiples of 3 dB down to -45) and -60 = mute.
	var frame_ok: bool = settings.audio_boost_db == -60 or (settings.audio_boost_db >= -45 and settings.audio_boost_db <= 12 and settings.audio_boost_db % 3 == 0)
	if not AUDIO_BOOST_VALUES.has(settings.audio_boost_db) and not frame_ok:
		settings.audio_boost_db = AppSettings.DEFAULT_AUDIO_BOOST_DB
	settings.android_audio_output = clampi(int(config.get_value("stream", "android_audio_output", 0)), 0, 1)
	settings.microphone_enabled = config.get_value(
		"stream", "microphone", AppSettings.DEFAULT_MICROPHONE_ENABLED) == true
	settings.idle_timeout_min = config.get_value(
		"stream", "idle_timeout_min", AppSettings.DEFAULT_IDLE_TIMEOUT_MIN)
	settings.pipewire_restore_token = config.get_value(
		"local_capture", "restore_token", AppSettings.DEFAULT_PIPEWIRE_RESTORE_TOKEN)
	settings.usb_link_enabled = config.get_value(
		"stream", "usb_link_enabled", AppSettings.DEFAULT_USB_LINK_ENABLED)
	settings.play_audio_on_pc = config.get_value("stream", "play_audio_on_pc", false)
	settings.show_controller_models = config.get_value("controller", "show_controller_models", true)
	settings.sleep_when_put_down = bool(config.get_value("controller", "sleep_when_put_down", true))
	settings.gamepad_face_swap = config.get_value("controller", "gamepad_face_swap", false)
	settings.gamepad_layout = clampi(config.get_value("controller", "gamepad_layout", 1 if settings.gamepad_face_swap else 0), 0, 2)
	settings.cursor_follow = config.get_value("controller", "cursor_follow", false)
	settings.put_down_pointer = clampi(int(config.get_value("controller", "put_down_pointer", AppSettings.PUT_DOWN_DIMMED)), 0, 2)
	settings.show_pointer_ray = config.get_value("controller", "show_pointer_ray", true)
	settings.icon_backdrop = config.get_value("screen", "icon_backdrop", true)
	settings.eye_resolution_auto = bool(config.get_value("screen", "eye_resolution_auto", false))
	settings.rest_circles = bool(config.get_value("controller", "rest_circles", true))
	settings.controllers_in_front = bool(config.get_value("controller", "controllers_in_front", true))
	# Older builds saved a yes/no ("frame_bar_autohide"): no was the bar alone.
	settings.frame_bar_show = clampi(int(config.get_value("screen", "frame_bar_show",
		0 if bool(config.get_value("screen", "frame_bar_autohide", true)) else 1)), 0, 2)
	settings.frame_cursor_size_pct = clampi(int(config.get_value("screen", "frame_cursor_size_pct", 100)), 50, 250)
	settings.beam_fade_pct = clampi(snappedi(int(config.get_value("controller", "beam_fade_pct", AppSettings.DEFAULT_BEAM_FADE_PCT)), 10), 10, 100)
	settings.beam_style = clampi(int(config.get_value("controller", "beam_style", 0)), 0, 2)
	settings.beam_color = clampi(int(config.get_value("controller", "beam_color", 0)), 0, 6)
	settings.cursor_color = clampi(int(config.get_value("screen", "cursor_color", 0)), 0, 6)
	settings.controller_color = clampi(int(config.get_value("controller", "controller_color", 0)), 0, 7)
	for kind in ["cursor", "beam", "controller", "glow"]:
		var hue := clampi(int(config.get_value("colors", kind + "_hue", -1)), -3, 100)
		var tone := clampi(int(config.get_value("colors", kind + "_tone", 100)), 0, 200)
		if hue >= 0 and not config.has_section_key("colors", kind + "_tone"):
			# Older builds' Shade: 0 white (the controllers' own look) to 100
			# the full colour. The same colour in the new range.
			var shade := clampi(int(config.get_value("colors", kind + "_shade", 0)), 0, 100)
			if shade == 0: # white: for the glow a gray, whose Default is blue
				hue = -3 if kind == "glow" else -2
				tone = 200 if kind == "glow" else 100
			else:
				tone = 200 - shade
		settings.set(kind + "_hue", hue)
		settings.set(kind + "_tone", tone)
		settings.set(kind + "_hex", ColorPickerPage.clean_hex(str(config.get_value("colors", kind + "_hex", ""))))
	settings.beam_length = clampi(int(config.get_value("controller", "beam_length", 0)), 0, 1)
	settings.controller_finish = clampi(int(config.get_value("controller", "controller_finish", 0)), 0, 2)
	settings.frame_pad_hides_ray = bool(config.get_value("controller", "frame_pad_hides_ray", false))
	settings.frame_pad_stick_shortcut = bool(config.get_value("controller", "frame_pad_stick_shortcut", true))
	settings.frame_pad_icon_always = bool(config.get_value("controller", "frame_pad_icon_always", false))
	settings.frame_hide_pc_cursor = bool(config.get_value("controller", "frame_hide_pc_cursor", false))
	settings.frame_flat_3d = config.get_value("display", "frame_flat_3d", false)
	settings.frame_fast_filter = bool(config.get_value("display", "frame_fast_filter", true))
	settings.frame_curved_layer = bool(config.get_value("display", "frame_curved_layer", false))
	settings.frame_bg_res = clampi(int(config.get_value("display", "frame_bg_res2", 0)), 0, SettingsController.BG_RES_WIDTHS.size() - 1)
	settings.frame_scene_res = clampi(int(config.get_value("display", "frame_scene_res", 0)), 0, 5)
	settings.frame_heat_icon = clampi(int(config.get_value("display", "frame_heat_icon", 1)), 0, 2)
	settings.frame_battery_icon = clampi(int(config.get_value("display", "frame_battery_icon", 0)), 0, 2)
	settings.clipboard_sharing = bool(config.get_value("display", "clipboard_sharing", true))
	settings.frame_heat_warning = bool(config.get_value("display", "frame_heat_warning", false))
	settings.frame_foveation = clampi(int(config.get_value("display", "frame_foveation", 0)), 0, 3)
	settings.frame_legacy_shown = bool(config.get_value("display", "frame_legacy_shown", false))
	# Flat Screen Detail is gone; a flat screen is always drawn at the
	# stream's own size (a saved "Full" is no longer read).
	settings.frame_layer_match_stream = true
	settings.frame_depth_model = clampi(int(config.get_value("display", "frame_depth_model", 0)), 0, SettingsController.FRAME_DEPTH_LABELS.size() - 1)
	settings.frame_depth_rate = int(config.get_value("display", "frame_depth_rate", SettingsController.FRAME_DEPTH_RATE_AUTO))
	if not SettingsController.AI3D_HZ_CAP_VALUES.has(settings.frame_depth_rate):
		settings.frame_depth_rate = SettingsController.FRAME_DEPTH_RATE_AUTO
	# Older builds kept a yes or no here: no was Off, yes is Auto.
	settings.frame_bg_rate_guard = bool(config.get_value("display", "frame_bg_rate_guard", true))
	settings.frame_safeguards_shown = bool(config.get_value("display", "frame_safeguards_shown", false))
	var camera_limit = config.get_value("display", "frame_camera_limit", SettingsController.CAMERA_LIMIT_AUTO)
	if camera_limit is bool:
		settings.frame_camera_limit = SettingsController.CAMERA_LIMIT_AUTO if camera_limit else SettingsController.CAMERA_LIMIT_OFF
	else:
		settings.frame_camera_limit = clampi(int(camera_limit), 0, SettingsController.CAMERA_LIMIT_LABELS.size() - 1)
	# Sliders move in 5% steps; snap older saved values onto that grid.
	var curve_amt: int = clampi(config.get_value("display", "frame_curve_amount", -1), -1, 100)
	settings.frame_curve_amount = curve_amt if curve_amt < 0 else snappedi(curve_amt, 5)
	settings.ambient_strength = snappedi(clampi(config.get_value("display", "ambient_strength", 50), 0, 100), 5)
	settings.keyboard_trackpad = config.get_value("display", "keyboard_trackpad", false)
	settings.keyboard_panel = int(config.get_value("display", "keyboard_panel", 0))
	settings.keyboard_win_custom = bool(config.get_value("display", "keyboard_win_custom", false))
	settings.haptics = clampi(int(config.get_value("controller", "haptics", 1)), 0, 2)
	settings.mic_key_mode = clampi(config.get_value("controller", "mic_key_mode", 0), 0, 1)
	settings.head_lock = 0  # never start in Head Lock; the last style is remembered below
	settings.head_lock_last_on = clampi(int(config.get_value("display", "head_lock_last_on", 1)), 1, 2)
	settings.keep_room_position = bool(config.get_value("display", "keep_room_position", false))
	settings.hide_in_room_view = bool(config.get_value("display", "hide_in_room_view", false))
	settings.frame_cursor_by_host = bool(config.get_value("controller", "frame_cursor_by_host", false))
	settings.screen_start_distance = clampf(float(config.get_value("display", "screen_start_distance", AppSettings.SCREEN_START_DISTANCE_DEFAULT)),
		AppSettings.SCREEN_START_DISTANCE_MIN, AppSettings.SCREEN_START_DISTANCE_MAX)
	settings.voice_require_prefix = bool(config.get_value("controller", "voice_require_prefix", false))
	settings.voice_confirm = bool(config.get_value("controller", "voice_confirm", true))
	settings.voice_commands = bool(config.get_value("controller", "voice_commands", true))
	settings.frame_meteor_hint_hidden = bool(config.get_value("display", "frame_meteor_hint_hidden", false))
	settings.frame_logging = bool(config.get_value("display", "frame_logging", true))
	settings.voice_model = clampi(int(config.get_value("controller", "voice_model", 0)), 0, 1)
	settings.frame_voice_eases_depth = bool(config.get_value("controller", "frame_voice_eases_depth", true))
	# Voice Threads fixed at 3 and Smooth Video off, whatever an older build
	# saved.
	settings.frame_voice_threads = SettingsController.VOICE_THREADS_DEFAULT
	settings.frame_smooth_video = false
	# Older builds kept an on/off switch here: off is "Wi-Fi only" now.
	var link_was_on := bool(config.get_value("display", "frame_second_link", true))
	settings.frame_link_mode = clampi(int(config.get_value("display", "frame_link_mode",
		FrameSecondLink.MODE_BOTH if link_was_on else FrameSecondLink.MODE_FIRST_ONLY)), 0, FrameSecondLink.MODE_LABELS.size() - 1)
	settings.node_switch_level = clampi(int(config.get_value("display", "node_switch_level", 4)), 0, FrameConnection.NODE_LEVELS.size() - 1)
	settings.frame_link_untold = bool(config.get_value("display", "frame_link_untold", false))
	settings.keyboard_follows_screen = bool(config.get_value("display", "keyboard_follows_screen", true))
	settings.menu_spot = config.get_value("display", "menu_spot", [])
	settings.keyboard_spot = config.get_value("display", "keyboard_spot", [])
	settings.ambient_size = snappedi(clampi(config.get_value("display", "ambient_size", 35), 0, 100), 5)
	settings.hdr_enabled = config.get_value(
		"stream", "hdr_enabled", AppSettings.DEFAULT_HDR_ENABLED)
	settings.language = str(config.get_value("general", "language", AppSettings.DEFAULT_LANGUAGE))
	return result

static func write_host(config: ConfigFile, section: String, host: HostSettings) -> void:
	config.set_value(section, "host_settings_version", HostSettings.HOST_STATE_VERSION)
	config.set_value(section, "fps", host.stream_fps)
	config.set_value(section, "resolution_scale_pct", host.resolution_scale_pct)
	config.set_value(section, "resolution_start", host.resolution_start)
	config.set_value(section, "native_resolution", [host.native_resolution.x, host.native_resolution.y])
	config.set_value(section, "is_polaris_host", host.is_polaris_host)
	config.set_value(section, "resolution_idx", host.resolution_idx)
	config.set_value(section, "sbs_mode", host.sbs_mode)
	config.set_value(section, "ai_3d_model", host.ai_3d_model)
	config.set_value(section, "ai_3d_gpu_api", host.ai_3d_gpu_api)
	config.set_value(section, "ai_3d_speed", host.ai_3d_speed)
	# Distinguishes the current four-value speed range from the historical five-value range.
	config.set_value(section, "ai_3d_speed_v2", true)
	config.set_value(section, "ai_3d_debug", host.ai_3d_debug)
	config.set_value(section, "ai_3d_process_debug", host.ai_3d_process_debug)
	config.set_value(section, "ai_3d_process_debug_v2", true)
	config.set_value(section, "ai_3d_last_mode", host.ai_3d_last_mode)
	config.set_value(section, "ai_3d_backend_pref", host.ai_3d_backend_pref)
	config.set_value(section, "ai_3d_hz_cap", host.ai_3d_hz_cap)
	config.set_value(section, "ai_3d_separation_pct", host.ai_3d_separation_pct)
	config.set_value(section, "ai_3d_convergence_pct", host.ai_3d_convergence_pct)
	config.set_value(section, "ai_3d_cursor_position_v2", host.ai_3d_cursor_position)
	config.set_value(section, "ai_3d_depth_sync", host.ai_3d_depth_sync)
	config.set_value(section, "ai_3d_edge_alignment", host.ai_3d_edge_alignment)
	config.set_value(section, "ai_3d_contour_cleanup", host.ai_3d_contour_cleanup)
	config.set_value(section, "ai_3d_meteor_declined", host.ai_3d_meteor_declined)
	config.set_value(section, "virtual_display_count", host.virtual_display_count)
	config.set_value(section, "virtual_only", host.virtual_only)
	config.set_value(section, "bitrate_idx", host.bitrate_idx)
	config.set_value(section, "double_h", host.double_h)

static func read_host(
		config: ConfigFile,
		section: String,
		host: HostSettings,
		fps_rates: Array,
		resolution_scale_options: Array,
		resolution_count: int,
		ai_model_count: int) -> void:
	host.stream_fps = int(config.get_value(section, "fps", 60))
	if not fps_rates.has(host.stream_fps):
		host.stream_fps = 60
	host.resolution_scale_pct = config.get_value(section, "resolution_scale_pct", 100)
	if not resolution_scale_options.has(host.resolution_scale_pct):
		host.resolution_scale_pct = 100
	host.resolution_start = bool(config.get_value(section, "resolution_start", false))
	var native_arr = config.get_value(section, "native_resolution", [1920, 1080])
	host.native_resolution = Vector2i(native_arr[0], native_arr[1])
	host.is_polaris_host = config.get_value(section, "is_polaris_host", false)
	host.resolution_idx = clampi(config.get_value(section, "resolution_idx", 1), 0, resolution_count - 1)
	host.bitrate_idx = config.get_value(section, "bitrate_idx", -1)
	host.double_h = config.get_value(section, "double_h", false)
	host.ai_3d_gpu_api = clampi(int(config.get_value(section, "ai_3d_gpu_api", 0)), 0, 1)
	if config.has_section_key(section, "sbs_mode"):
		host.sbs_mode = clampi(config.get_value(section, "sbs_mode", 0), 0, 2)
		if config.has_section_key(section, "ai_3d_speed"):
			# ai_3d_models is back to its original 5-entry indexing (2026-08-28,
			# see its own comment) - no migration needed here, same as before
			# the brief 3-entry detour.
			host.ai_3d_model = clampi(config.get_value(section, "ai_3d_model", 0), 0, ai_model_count - 1)
			host.ai_3d_debug = clampi(config.get_value(section, "ai_3d_debug", 0), 0, 4)
			var process_stage = clampi(config.get_value(section, "ai_3d_process_debug", 5), 0, 5)
			host.ai_3d_process_debug = process_stage if config.has_section_key(section, "ai_3d_process_debug_v2") \
				else (process_stage + 1 if process_stage >= 2 else process_stage)
			host.ai_3d_last_mode = clampi(config.get_value(section, "ai_3d_last_mode", 1), 1, 3)
			host.ai_3d_backend_pref = 1 if config.get_value(section, "ai_3d_backend_pref", 2) == 1 else 2
			host.ai_3d_hz_cap = config.get_value(section, "ai_3d_hz_cap", 20)
			if not [12, 15, 20, 30, 40, 60].has(host.ai_3d_hz_cap):
				host.ai_3d_hz_cap = 20
			host.ai_3d_separation_pct = config.get_value(section, "ai_3d_separation_pct", 75)
			if not HostSettings.separation_valid(host.ai_3d_separation_pct):
				host.ai_3d_separation_pct = 75
			host.ai_3d_convergence_pct = config.get_value(section, "ai_3d_convergence_pct", 50)
			if not HostSettings.convergence_valid(host.ai_3d_convergence_pct):
				host.ai_3d_convergence_pct = 50
			if config.has_section_key(section, "ai_3d_cursor_position_v2"):
				host.ai_3d_cursor_position = clampi(config.get_value(section, "ai_3d_cursor_position_v2", 0), -1, 1)
			else:
				# Migrate the short-lived seven-position control: old Default,
				# Right, and Right+ are the new Left, Default, and Right.
				host.ai_3d_cursor_position = clampi(config.get_value(section, "ai_3d_cursor_position", 1) - 1, -1, 1)
			host.ai_3d_depth_sync = bool(config.get_value(section, "ai_3d_depth_sync", false))
			host.ai_3d_edge_alignment = bool(config.get_value(section, "ai_3d_edge_alignment", true))
			host.ai_3d_contour_cleanup = bool(config.get_value(section, "ai_3d_contour_cleanup", true))
			host.ai_3d_meteor_declined = bool(config.get_value(section, "ai_3d_meteor_declined", false))
			host.virtual_display_count = int(config.get_value(section, "virtual_display_count", 0))
			host.virtual_only = bool(config.get_value(section, "virtual_only", false))
			if config.has_section_key(section, "ai_3d_speed_v2"):
				host.ai_3d_speed = clampi(config.get_value(section, "ai_3d_speed", 1), 0, 3)
			else:
				# Migrate the pre-2026-08-25 5-label range (Off/Auto/Fast/
				# Fastest/Standard, 0-4) to the new 4-label range
				# (Off/Auto/Fast/Standard, 0-3) - old index 3 (Fastest,
				# removed - near-identical to Fast on-device) falls back to
				# Fast (new index 2); old index 4 (Standard) shifts down to
				# new index 3. 0/1/2 (Off/Auto/Fast) are unchanged.
				var old_speed = clampi(config.get_value(section, "ai_3d_speed", 1), 0, 4)
				match old_speed:
					3: host.ai_3d_speed = 2 # Fastest -> Fast
					4: host.ai_3d_speed = 3 # Standard (shifted)
					_: host.ai_3d_speed = old_speed # Off/Auto/Fast unchanged
		elif config.has_section_key(section, "ai_3d_model"):
			# Migrate the old 4-control config format (2026-08-24 collapse to
			# two controls - see settings_controller.gd's ai_3d_speed_labels/
			# ai_3d_models comment) - old ai_3d_model was 0=Off plus 8 models
			# in a different order (Off, MiDaS-192, YOLO-256/320/384,
			# MiDaS-256, MiDaS-256-GPU, DA-V2-196/252); old ai_3d_quality was
			# 0=Auto/1=Fastest/2=Fast/3=Standard, with no on/off state of its
			# own (that lived in ai_3d_model==0 instead).
			var old_model = clampi(config.get_value(section, "ai_3d_model", 0), 0, 8)
			var old_quality = clampi(config.get_value(section, "ai_3d_quality", 0), 0, 3)
			host.ai_3d_debug = clampi(config.get_value(section, "ai_3d_debug", 0), 0, 4)
			var process_stage = clampi(config.get_value(section, "ai_3d_process_debug", 5), 0, 5)
			host.ai_3d_process_debug = process_stage if config.has_section_key(section, "ai_3d_process_debug_v2") \
				else (process_stage + 1 if process_stage >= 2 else process_stage)
			if old_model == 0:
				host.ai_3d_speed = 0
				host.ai_3d_model = 0
			else:
				match old_quality:
					1: host.ai_3d_speed = 2 # Fastest -> Fast (removed 2026-08-25)
					2: host.ai_3d_speed = 2 # Fast
					3: host.ai_3d_speed = 3 # Standard
					_: host.ai_3d_speed = 1 # Auto
				match old_model:
					1: host.ai_3d_model = 2 # MiDaS-192
					2: host.ai_3d_model = 3 # YOLO26-N-256 (removed, fallback MiDaS-256)
					3: host.ai_3d_model = 3 # YOLO26-N-320 (removed, fallback MiDaS-256)
					4: host.ai_3d_model = 3 # YOLO26-N-384 (removed, fallback MiDaS-256)
					5: host.ai_3d_model = 3 # MiDaS-256
					6: host.ai_3d_model = 0 # MiDaS-256-GPU
					7: host.ai_3d_model = 4 # DA-V2-196 (removed, fallback DA-V2-252)
					8: host.ai_3d_model = 4 # DA-V2-252
					_: host.ai_3d_model = 3 # MiDaS-256 (fallback)
		elif config.has_section_key(section, "ai_3d_mode"):
			# Migrate the old flat 0-6 "3D AI" cycle (2026-08-18 split into
			# independent controls) - 0=Off, 1=Fast, 2=Standard, 3=Fastest,
			# 4-6=DMap/-Raw/-Input debug views (always at Standard quality,
			# since the old scheme had no independent quality selection for
			# them). Lands on MiDaS-192 (model index 1) same as the
			# 2026-08-18 migration always did.
			var old = clampi(config.get_value(section, "ai_3d_mode", 0), 0, 6)
			host.ai_3d_debug = 0 if old < 4 else old - 3
			if old == 0:
				host.ai_3d_speed = 0
				host.ai_3d_model = 0
			else:
				host.ai_3d_model = 2 # MiDaS-192
				match old:
					1: host.ai_3d_speed = 2 # Fast
					3: host.ai_3d_speed = 2 # Fastest -> Fast (removed 2026-08-25)
					_: host.ai_3d_speed = 3 # Standard (old modes 0, 2, 4-6)
	elif config.has_section_key(section, "stereo_mode"):
		var old = clampi(config.get_value(section, "stereo_mode", 0), 0, 4)
		if old <= 2:
			host.sbs_mode = old
			host.ai_3d_speed = 0
		else:
			host.sbs_mode = 0
			host.ai_3d_model = 2 # MiDaS-192
			host.ai_3d_speed = 1 # Auto
