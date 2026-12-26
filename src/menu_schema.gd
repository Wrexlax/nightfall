class_name MenuSchema
extends RefCounted

const TARGET_UI := &"ui"
const TARGET_SETTINGS := &"settings"
const TARGET_SCREEN := &"screen"
const TARGET_CONTROLLER := &"controller"

## Head Lock's tooltip for each of its choices (the button shows the one for
## the choice it is on). One tooltip for all three took four lines in a bar
## that shows two, so half of it was never seen.
const HEAD_LOCK_TIPS := {
	"Off": "The screen stays where you put it. Level keeps it upright in front of you wherever you look;\nTilt also tilts it with your head. Place the screen first: you can still grab it afterwards.",
	"Level": "The screen stays upright in front of you wherever you look, following smoothly.\nYou can still grab it to move it. By voice: 'head lock on', 'head lock off'.",
	"Tilt": "The screen stays in front of you and tilts with your head, for lying down.\nYou can still grab it to move it. By voice: 'head lock tilt', 'head lock off'.",
}

## Steam Frame: Commands' tooltip says what the current choice does.
const VOICE_COMMANDS_TIPS := {
	"On": "On: while voice typing, saying only a command (like 'open menu') runs it instead of typing it.\nOff: nothing you say is run as a command; everything is typed.",
	"Off": "Off: nothing you say is run as a command; everything is typed.\nOn: while voice typing, saying only a command (like 'open menu') runs it instead of typing it.",
}

## Steam Frame: Logging's tooltip likewise.
const LOGGING_TIPS := {
	"On": "On: each run is logged, with a copy cleaned for sharing in Downloads > Nightfall-logs.\nA change takes effect the next time Nightfall starts.",
	"Off": "Off: nothing is logged. To report a problem: turn it on, restart Nightfall, repeat the problem.\nA change takes effect the next time Nightfall starts.",
}

## Steam Frame: Advanced Settings in this order and these groups: what is
## used most first, the voice and microphone options together, and
## diagnostics last. AI 3D's one option has no category to itself (it is in
## General) and Stream Connection is on the Stream tab (FRAME_MOVES). Each entry: the row's node name, its title, its options
## by field, in order. Upstream's rows are built as before and regrouped by
## regroup_for_frame(); an option this table doesn't name stays in the row
## upstream gave it, after these, so a new option can't get lost.
const FRAME_SETTINGS_GROUPS := [
	[&"SettingsViewRow", "Screen", [&"_ui_recenter_btn", &"_ui_bezel_btn", &"_ui_bar_hide_btn", &"_ui_icon_backdrop_btn", &"_ui_eye_res_btn"]],
	[&"SettingsScreenPositionRow", "Screen Position", [&"_ui_start_distance_btn", &"_ui_screen_size_btn", &"_ui_keep_room_btn", &"_ui_room_hide_btn"]],
	[&"SettingsPositionsRow", "Menu & Keyboard Position", [&"_ui_save_spots_btn", &"_ui_reset_spots_btn", &"_ui_kb_follow_btn"]],
	[&"SettingsViewMoreRow", "Controllers & Cursor", [&"_ui_haptics_btn", &"_ui_rest_circles_btn", &"_ui_put_down_btn", &"_ui_cursor_size_btn"]],
	[&"SettingsViewMore2Row", "", [&"_ui_beam_fade_btn", &"_ui_beam_style_btn", &"_ui_beam_length_btn"]],
	[&"SettingsViewMore3Row", "", [&"_ui_controllers_front_btn", &"_ui_controller_finish_btn"]],
	[&"SettingsColorsRow", "Colors", [&"_ui_cursor_pick_btn", &"_ui_beam_pick_btn", &"_ui_controller_pick_btn", &"_ui_glow_pick_btn"]],
	[&"SettingsGameModeRow", "Game Mode", [&"_ui_pad_ray_btn", &"_ui_pad_sticks_btn", &"_ui_pad_icon_btn"]],
	# Performance, then its two sections, each shown only by its button here
	# (hidden by default, so they aren't changed by accident).
	[&"SettingsHeadsetRow", "Performance", [&"_ui_heat_icon_btn", &"_ui_battery_icon_btn", &"_ui_heat_warning_btn", &"_ui_stats_btn", &"_ui_wifi_power_btn"]],
	[&"SettingsHeadsetMoreRow", "", [&"_ui_safeguards_btn", &"_ui_legacy_btn"]],
	[&"SettingsSafeguardsRow", "Performance Safeguards", [&"_ui_camera_limit_btn", &"_ui_bg_guard_btn"]],
	# Options that matter only where Nightfall draws the screen or the background in the 3D
	# scene: Flat Screen: 3D Scene, extra screens, controllers behind screens, or SteamVR older
	# than 2.19 (no curved layers).
	[&"SettingsLegacyRow", "Legacy Options", [&"_ui_flat_mode_btn", &"_ui_scene_res_btn", &"_ui_bg_res_btn", &"_ui_curved_filter_btn", &"_ui_foveation_btn"]],
	[&"SettingsVoiceRow", "Voice & Microphone", [&"_ui_voice_list_btn", &"_ui_voice_commands_btn", &"_ui_voice_prefix_btn", &"_ui_voice_confirm_btn"]],
	# A row takes five options at most; a group's second row has no title.
	[&"SettingsVoiceMoreRow", "", [&"_ui_voice_model_btn", &"_ui_voice_ease_btn", &"_ui_mic_key_btn", &"_ui_microphone_btn"]],
	[&"SettingsConnectionRow", "Connection", [&"_ui_reconnect_btn", &"_ui_quick_start_btn", &"_ui_idle_btn", &"_ui_forget_meteor_btn", &"_ui_fix_cursor_btn"]],
	[&"SettingsGeneralRow", "General", [&"_ui_language_btn", &"_ui_3d_cursor_position_btn", &"_ui_dashboard_icon_btn", &"_ui_clipboard_btn", &"_ui_reset_settings_btn"]],
	[&"SettingsAboutRow", "About", [&"_ui_licences_btn", &"_ui_source_btn", &"_ui_logging_btn"]],
]

const SAFEGUARDS_TIP := "Enabled: the safeguards are on.\nShown Below: their section appears below. Turning one off can drop frames and add heat."

const LEGACY_TIP := "Disabled: Legacy settings stay at their defaults.\nShown Below: they appear below. Only needed in a few setups, like SteamVR before 2.19."

const ARTEMIS_VERSION_TIP := "Test: which version of the Artemis pictures is shown (SteamVR 2.19 or newer).\nNot saved: Nightfall starts on Base."

const BACKGROUND_TIP_FRAME := "The background behind the screen."

## Steam Frame: the Picture tab's two rows: the picture's look on top, how
## the screen is drawn below.
const FRAME_PICTURE_GROUPS := [
	# How the screen is drawn on top, the picture's look below. Passthrough
	# first, at the top left, nearest the Picture tab (second from the left in
	# the Frame's tab order).
	[&"PictureRow2", "", [&"_ui_pt_btn", &"_ui_pt_fade_btn", &"_ui_bg_btn"]],
	[&"PictureRow1", "", [&"_ui_brightness_btn", &"_ui_contrast_btn", &"_ui_gamma_btn", &"_ui_sharpen_btn"]],
]

## Steam Frame: options that leave Advanced Settings for another tab's row.
## Stream Connection sits on the Stream tab, because it is changed
## fairly often and is about the stream.
## Head Lock and Bezel change places (Bezel is set once and left alone,
## while Head Lock is used all the time): Head Lock ends the Display tab's first row,
## Bezel is in Advanced Settings. An option is added after those its new row
## already has; one that FRAME_SETTINGS_GROUPS names takes its place there.
const FRAME_MOVES := [
	[&"_ui_second_link_btn", &"stream", &"StreamRow2"],
	[&"_ui_bezel_btn", &"settings", &"SettingsViewRow"],
	[&"_ui_head_lock_btn", &"display", &"DispRow1"],
	# Passthrough sits with PT Fade and Fade With on the Picture tab.
	[&"_ui_pt_btn", &"picture", &"PictureRow2"],
	# Background with them too: PT Fade shows the chosen background over the room.
	[&"_ui_bg_btn", &"picture", &"PictureRow2"],
	# Legacy: what matters only for a screen or background drawn in the 3D scene.
	[&"_ui_flat_mode_btn", &"settings", &"SettingsLegacyRow"],
	[&"_ui_scene_res_btn", &"settings", &"SettingsLegacyRow"],
	[&"_ui_foveation_btn", &"settings", &"SettingsLegacyRow"],
	[&"_ui_curved_filter_btn", &"settings", &"SettingsLegacyRow"],
]

# Native Steam Frame build (SteamOS on arm64).
static var _IS_FRAME: bool = OS.get_name() == "Linux" and Engine.get_architecture_name() == "arm64"

## Steam Frame: the tabs in the order Display, Picture,
## Stream, AI 3D, Control, Buttons, Screens: what you see first, then what
## comes from the PC, then the controllers, with Screens on its own at the
## right. Only the bar's order changes; each tab keeps its number. Other
## devices keep the original's order.
const FRAME_TAB_ORDER := [&"_tab_btn_display", &"_tab_btn_picture", &"_tab_btn_stream", &"_tab_btn_ai3d", &"_tab_btn_control", &"_tab_btn_buttons", &"_tab_btn_monitors", &"_tab_btn_settings"]

static func get_tab_buttons() -> Array:
	var buttons := _tab_buttons_in_original_order()
	if not _IS_FRAME:
		return buttons
	var ordered: Array = []
	for field in FRAME_TAB_ORDER:
		for b in buttons:
			if b["field"] == field:
				ordered.append(b)
	for b in buttons:
		if not ordered.has(b):
			ordered.append(b)
	return ordered

static func _tab_buttons_in_original_order() -> Array:
	return [
		_tab_button(&"_tab_btn_display", "Display", 0, "Control the screen's look, curve, and behavior."),
		_tab_button(&"_tab_btn_stream", "Stream", 1, "The stream's resolution, frame rate, bitrate, codec, volume and connection."),
		_tab_button(&"_tab_btn_control", "Control", 2, ("The cursor, pointer ray, controller models, and using the controllers as a gamepad." if _IS_FRAME else "Configure pointers, hand tracking, and controller mapping.")),
		# Steam Frame (native Linux arm64) only: controller button bindings.
		_tab_button(&"_tab_btn_buttons", "Buttons", 8, "Choose what each Steam Frame controller button does.", _IS_FRAME),
		_tab_button(&"_tab_btn_ai3d", "AI 3D", 3, ("Choose how flat video is turned into 3D, and where the depth is made." if _IS_FRAME else "Configure local AI stereoscopic depth conversion.")),
		_tab_button(&"_tab_btn_picture", "Picture", 4, "Passthrough, the background, and the picture's brightness and color."),
		# Screens: PC monitors, virtual monitors and (Quest only) browser screens.
		# Upstream enables it on Android alone. On the Steam Frame it is open
		# for the PC's monitors and virtual ones; the in-headset browser
		# doesn't exist there, and its controls are left out (see
		# UIController._build_screen_sources()).
		_tab_button(&"_tab_btn_monitors", "Screens", 5,
			"Choose which of the PC's monitors to show, and add virtual ones." if _IS_FRAME else "Choose screen content: PC or browser.",
			true, OS.get_name() != "Android" and not _IS_FRAME, 1.0 if OS.get_name() == "Android" or _IS_FRAME else 0.3),
		# Settings has no tab button: the gear in the top bar opens it.
		_tab_button(&"_tab_btn_settings", "Settings", 6, "Configure language, diagnostics, and connection options.", false, true),
	]

static func get_tabs() -> Array:
	var tabs := _upstream_tabs()
	if _IS_FRAME:
		# Moves are made before the regrouping: an option that goes into
		# Advanced Settings is then given its place by FRAME_SETTINGS_GROUPS,
		# and one that leaves doesn't keep an empty row of upstream's alive.
		for move in FRAME_MOVES:
			if move[1] == &"settings":
				_move_into_tab(tabs, move[0], move[1])
			else:
				_move_option(tabs, move[0], move[1], move[2])
		for tab in tabs:
			if tab["id"] == &"settings":
				tab["rows"] = regroup_for_frame(tab["rows"], FRAME_SETTINGS_GROUPS)
			elif tab["id"] == &"picture":
				tab["rows"] = regroup_for_frame(tab["rows"], FRAME_PICTURE_GROUPS)
		for move in FRAME_MOVES:
			_move_option(tabs, move[0], move[1], move[2])
	return tabs

# Takes the option out of whichever row has it and adds it to the first row
# of tab `tab_id`.
static func _move_into_tab(tabs: Array, field: StringName, tab_id: StringName) -> void:
	var target = null
	for tab in tabs:
		if tab["id"] == tab_id and not tab["rows"].is_empty():
			target = tab["rows"][0]
	if target == null:
		return
	for tab in tabs:
		if tab["id"] == tab_id:
			continue
		for row in tab["rows"]:
			for option in row["options"]:
				if option["field"] == field:
					row["options"].erase(option)
					target["options"].append(option)
					return

# Takes the option out of whichever row has it and adds it to `row_name` on
# tab `tab_id`. Left where it is if that row isn't there.
static func _move_option(tabs: Array, field: StringName, tab_id: StringName, row_name: StringName) -> void:
	var target = null
	for tab in tabs:
		if tab["id"] == tab_id:
			for row in tab["rows"]:
				if row["node_name"] == row_name:
					target = row
	if target == null:
		return
	for tab in tabs:
		for row in tab["rows"]:
			for option in row["options"]:
				if option["field"] == field and row != target:
					row["options"].erase(option)
					target["options"].append(option)
					return

## A tab's rows as upstream builds them, put into `groups`' order and rows.
static func regroup_for_frame(rows: Array, groups: Array) -> Array:
	var by_field := {}
	for row in rows:
		for option in row["options"]:
			by_field[option["field"]] = option
	var grouped: Array = []
	var placed := {}
	for group in groups:
		var options: Array = []
		for field in group[2]:
			if by_field.has(field):
				options.append(by_field[field])
				placed[field] = true
		var row := {"node_name": group[0], "options": options}
		if group[1] != "":
			row["title"] = group[1]
		grouped.append(row)
		placed[group[0]] = true
	# What the table doesn't name (options hidden on the Frame, and any new
	# one) keeps its row, after the groups. A row taken over by a group gets
	# another node name, since a name can only be used once.
	for row in rows:
		var rest: Array = row["options"].filter(func(option): return not placed.has(option["field"]))
		if rest.is_empty():
			continue
		var kept: Dictionary = row.duplicate()
		kept["options"] = rest
		if placed.has(row["node_name"]):
			kept["node_name"] = StringName(String(row["node_name"]) + "Rest")
		grouped.append(kept)
	return grouped

static func _upstream_tabs() -> Array:
	return [
	{
		"id": &"display",
		"node_name": &"TabDisplay",
		"rows": [
			{
				"node_name": &"DispRow1",
				"options": [
					_option(&"_ui_pt_btn", "Passthrough", "On", "Show your physical surroundings behind the screen.", TARGET_SETTINGS, &"toggle_passthrough"),
					_option(&"_ui_sbs_btn", "SBS", "Off", "Shows side-by-side 3D videos in 3D. Stretch: when both halves look squeezed.\nCrop: when both halves have black bars above and below.", TARGET_UI, &"on_sbs_toggled"),
					_option(&"_ui_3d_speed_btn", "AI 3D", "Off", ("Turn ordinary flat video into 3D." if _IS_FRAME else "Convert normal video into stereoscopic 3D using local depth inference."), TARGET_UI, &"on_ai_3d_speed_toggled"),
					(_slider(&"_ui_curve_btn", "Curve", "How much the screen curves.", TARGET_SCREEN, &"set_curve_amount") if _IS_FRAME else _option(&"_ui_curve_btn", "Curve", "Flat", "Change the physical curvature of the virtual screen.", TARGET_SCREEN, &"cycle_curvature")),
				] + ([
					# Steam Frame keeps Bezel here (rows of five); elsewhere it is on the Picture tab.
					_option(&"_ui_bezel_btn", "Bezel", "On", "Show or hide the frame around the screen. A curved screen has no frame.", TARGET_SCREEN, &"toggle_bezel"),
				] if _IS_FRAME else []),
			},
			{
				"node_name": &"DispRow2",
				"options": [
					_option(&"_ui_bg_btn", "Background", "Black", BACKGROUND_TIP_FRAME if _IS_FRAME else "Choose the virtual background used when passthrough is off.", TARGET_SETTINGS, &"cycle_background"),
					_option(&"_ui_ambient_btn", "Ambient", "Off", AMBIENT_TIP_FRAME if _IS_FRAME else "Add screen lighting using a fixed, slowly sampled, or live sampled color.", TARGET_SETTINGS, &"cycle_ambient_mode"),
					# Steam Frame: the Glow colour is in Advanced > Colors.
					_option(&"_ui_ambient_color_btn", "Color", "White", "Choose the fixed ambient color. Available in Static mode only.", TARGET_SETTINGS, &"cycle_ambient_color", not _IS_FRAME),
				] + ([
					# Steam Frame: glow sliders here (rows of five); PT Fade is on the Picture tab.
					_slider(&"_ui_glow_strength_btn", "Glow Strength", "How bright the ambient glow is.", TARGET_SETTINGS, &"set_glow_strength", true, 50),
					_slider(&"_ui_glow_size_btn", "Glow Size", "How far the ambient glow reaches.", TARGET_SETTINGS, &"set_glow_size", true, 35),
				] if _IS_FRAME else [
					_option(&"_ui_pt_fade_btn", "PT Fade", "Off", "Darken your surroundings in passthrough so the screen stands out.", TARGET_SETTINGS, &"cycle_passthrough_fade"),
				]),
			},
		],
	},
	{
		"id": &"stream",
		"node_name": &"TabStream",
		"rows": [
			{
				"node_name": &"StreamRow1",
				"options": [
					_option(&"_ui_res_btn", "Resolution", "100%", ("The size of the picture the PC sends.\nWith AI 3D on, 4K is sent as 1440p (2560x1440), unless 3D Mode is Standard." if _IS_FRAME else "Choose the resolution requested from the host."), TARGET_SETTINGS, &"cycle_resolution"),
					_option(&"_ui_fps_btn", "FPS", "60", fps_tooltip(), TARGET_SETTINGS, &"cycle_fps"),
					_option(&"_ui_bitrate_btn", "Bitrate", "Auto", "How much data the stream uses, in megabits a second. Auto picks it for you.\nHigher: a cleaner picture, but it needs a better connection.", TARGET_SETTINGS, &"cycle_bitrate"),
					_option(&"_ui_host_cursor_btn", "Host Cursor", "Off", "Show or hide the host operating system cursor when supported.", TARGET_SETTINGS, &"toggle_host_cursor"),
				],
			},
			{
				"node_name": &"StreamRow2",
				"options": [
					_option(&"_ui_codec_btn", "Codec", "HEVC", ("The video format the PC sends.\nOnly formats both the PC and the headset can use are offered." if _IS_FRAME else "Video codec. PyroWave suits fast 2D streaming; avoid it with AI 3D."), TARGET_SETTINGS, &"cycle_codec"),
					_option(&"_ui_hdr_btn", "HDR", "Off", "Request HDR when the host display uses it; tone-mapped for the headset.", TARGET_SETTINGS, &"toggle_hdr", OS.get_name() == "Android"),
					_option(&"_ui_audio_on_pc_btn", "Reconnect Stream", "", "Restarts the stream, to get sound or depth back if either has stopped coming through.", TARGET_SETTINGS, &"reconnect_audio", OS.get_name() == "Linux"),
					(_slider(&"_ui_audio_boost_btn", "Volume", "The stream's volume. All the way left mutes it.\nAbove Normal, very loud moments are softened.", TARGET_SETTINGS, &"set_volume", true, 80) if _IS_FRAME else _option(&"_ui_audio_boost_btn", "Volume", "Normal", "Stream volume on the headset (boosts above Normal softly limit loud peaks).", TARGET_SETTINGS, &"cycle_audio_boost")),
					_option(&"_ui_usb_link_btn", "USB Link", "Off", "Stream over a USB-C cable instead of Wi-Fi, once the host is reachable over it.", TARGET_SETTINGS, &"toggle_usb_link", OS.get_name() == "Android"),
				],
			},
		],
	},
	{
		"id": &"control",
		"node_name": &"TabControl",
		"rows": [
			{
				"node_name": &"ControlRow1",
				"options": [
					_option(&"_ui_cursor_btn", "Cursor Type", "Circle", ("Circle or Pointer: Nightfall draws its own cursor.\nPC Cursor: the PC's own cursor on the desktop screen." if _IS_FRAME else "Choose the appearance of the VR pointer, or hide it on the screen."), TARGET_SETTINGS, &"cycle_cursor_mode"),
					# Steam Frame's own "PC cursor follows the pointer"; elsewhere upstream's Follows Pointer (below) does it.
					_option(&"_ui_cursor_follow_btn", "Cursor Follow", "Off", "Off: the PC's cursor only moves when you click. Standard: it follows your pointer.\nCapacitive Touch: with your fingers off, Circle and Pointer go faint, PC Cursor stops.", TARGET_SETTINGS, &"cycle_cursor_follow", _IS_FRAME),
					_option(&"_ui_steady_btn", "Cursor Steady", "Low", "How much hand shake is taken out of the pointer.\nAdaptive steadies more the slower you move.", TARGET_SETTINGS, &"cycle_steady"),
					_option(&"_ui_hide_cursor_btn", "Hide PC Cursor", "Off", "On: the PC's own cursor is left out of the stream.\nIf the PC's cursor and this button disagree, hold this button for a second.", TARGET_SETTINGS, &"toggle_hide_pc_cursor", _IS_FRAME),
					# Last in its row, so it sits above Controller Models: the two things you
					# see of your controllers together, and the cursor options side by side.
					_option(&"_ui_pointer_ray_btn", "Pointer Ray", "On", "Show or hide the beam from your controller to the screen.", TARGET_SETTINGS, &"toggle_pointer_ray", _IS_FRAME),
					_option(&"_ui_hand_tracking_btn", "Tracking", "Off", "Enable or disable hand tracking.", TARGET_SETTINGS, &"toggle_hand_tracking", not _IS_FRAME),
					_option(&"_ui_mouse_follows_btn", "Follows Pointer", "Off", "Move the PC cursor wherever you point, without clicking.", TARGET_SETTINGS, &"toggle_mouse_follows_pointer", not _IS_FRAME),
				],
			},
			{
				"node_name": &"ControlRow2",
				"options": [
					_option(&"_ui_ctrl_mode_btn", "Game Controller", "Off", ("Use the controllers as a gamepad, or as keyboard and mouse, for PC games (see Emulate)." if _IS_FRAME else "Use the controllers as a gamepad or keyboard and mouse for games. If a game doesn't react, Alt+Tab to it once. If the desktop doesn't react after turning this off, Alt+Tab once."), TARGET_CONTROLLER, &"check_toggle_ui"),
					_option(&"_ui_ctrl_type_btn", "Emulate", "PAD-HAND", ("What the controllers act as on the PC. Gamepad needs the ViGEmBus driver on the PC.\nKeyboard+Mouse works without it." if _IS_FRAME else "Choose which controls are sent to the PC. Gamepad needs a gamepad driver for Sunshine (such as ViGEmBus); Keyboard+Mouse works without one."), TARGET_CONTROLLER, &"cycle_type"),
					_option(&"_ui_face_swap_btn", "Gamepad Layout", "Standard", "Standard: as labeled. Swapped: A/B and X/Y trade places.\nCustom: your own layout (Buttons tab > Custom Gamepad).", TARGET_SETTINGS, &"toggle_face_swap", _IS_FRAME),
					_option(&"_ui_btn_toggle_btn", "Alternate Mode", "Head", "Choose how the secondary button mapping is activated.", TARGET_CONTROLLER, &"cycle_btn_toggle", not _IS_FRAME),
					_option(&"_ui_primary_btn", "Primary Hand", "Right", "Which hand points and clicks. Auto: the controller whose trigger you pulled last.\nRight or Left: the other one can still grab and move things.", TARGET_CONTROLLER, &"cycle_primary_hand"),
					_option(&"_ui_ctrl_models_btn", "Controller Models", "On", "Show or hide the controllers in your view.", TARGET_SETTINGS, &"toggle_controller_models", _IS_FRAME),
				],
			},
		],
	},
	{
		"id": &"picture",
		"node_name": &"TabPicture",
		"rows": [
			{
				"node_name": &"PictureRow1",
				"options": [
					(_slider(&"_ui_brightness_btn", "Brightness", "Adjust the overall image brightness.", TARGET_SETTINGS, &"set_brightness", true, 50) if _IS_FRAME else _option(&"_ui_brightness_btn", "Brightness", "+0%", "Adjust the overall image brightness.", TARGET_SETTINGS, &"cycle_brightness")),
					(_slider(&"_ui_contrast_btn", "Contrast", "Adjust the difference between light and dark areas.", TARGET_SETTINGS, &"set_contrast", true, 50) if _IS_FRAME else _option(&"_ui_contrast_btn", "Contrast", "100%", "Adjust the difference between light and dark areas.", TARGET_SETTINGS, &"cycle_contrast")),
					(_slider(&"_ui_gamma_btn", "Gamma", "Makes the middle tones lighter or darker. Black and white stay as they are.", TARGET_SETTINGS, &"set_gamma", true, 50) if _IS_FRAME else _option(&"_ui_gamma_btn", "Gamma", "100%", "Makes the middle tones lighter or darker. Black and white stay as they are.", TARGET_SETTINGS, &"cycle_gamma")),
				] + ([
					_option(&"_ui_foveation_btn", "Foveation", "Off", "Experimental. What you aren't looking at is drawn less finely. It follows your eyes.\nOnly helps a 3D Scene screen: since SteamVR 2.19, SteamVR draws curved screens itself.", TARGET_SETTINGS, &"cycle_foveation"),
					# The 3D scene's resolution, changed live (SettingsController.SCENE_RES_WIDTHS).
					_option(&"_ui_scene_res_btn", "Render Resolution", "SteamVR", "How sharp the things Nightfall draws itself are, such as a 3D Scene screen.\nHigher: sharper, but hotter and harder on the battery. SteamVR: SteamVR's own setting.", TARGET_SETTINGS, &"cycle_scene_res"),
				] if _IS_FRAME else []),
			},
			{
				"node_name": &"PictureRow2",
				"options": [
					(_slider(&"_ui_sharpen_btn", "Sharpen", SHARPEN_TIP_FRAME, TARGET_SETTINGS, &"set_sharpen", true, 0, 5) if _IS_FRAME else _option(&"_ui_sharpen_btn", "Sharpen", "Off", "Apply native runtime sharpening to the streamed image.", TARGET_SETTINGS, &"cycle_sharpen_mode")),
				] + ([
					_option(&"_ui_flat_mode_btn", "Flat Screen", "Layer", "Layer: SteamVR draws the screen (curved ones too, since SteamVR 2.19).\n3D Scene: Nightfall draws it, so controllers can show in front of it.", TARGET_SETTINGS, &"toggle_flat_screen_mode"),
					_option(&"_ui_curved_filter_btn", "Curved Filter", "Fast", "How a 3D Scene screen is smoothed where it is shown smaller than the video. Fast: lighter.\nOnly for a 3D Scene screen: since SteamVR 2.19, SteamVR draws curved screens itself.", TARGET_SETTINGS, &"toggle_curved_filter"),
					_slider(&"_ui_pt_fade_btn", "PT Fade", "Passthrough fade: blends the background over your view of the room.\nAt 100%, the room is fully hidden.", TARGET_SETTINGS, &"set_passthrough_fade"),
				] if _IS_FRAME else [
					# Steam Frame has Bezel on the Display tab's first row instead.
					_option(&"_ui_bezel_btn", "Bezel", "On", "Show or hide the frame around the screen.", TARGET_SCREEN, &"toggle_bezel"),
				]),
			},
		],
	},
	{
		# Unlike the other tabs, Settings scrolls, so it can grow past the
		# two rows that fit the menu. Each row may carry a section title.
		"id": &"settings",
		"node_name": &"TabSettings",
		"scrollable": true,
		"rows": [
			{
				"node_name": &"SettingsDiagnosticsRow",
				"title": "Diagnostics",
				"options": [
					_option(&"_ui_log_btn", "Save Log", "", "Save diagnostic logs to Download/Nightfall.", TARGET_UI, &"on_export_logs_pressed", OS.get_name() == "Android"),
					_option(&"_ui_stats_btn", "Stats", "Off", "Show or hide live stream performance statistics.", TARGET_UI, &"on_stats_toggled"),
				] + ([] if OS.get_name() == "Android" else [
					# Android exposes this diagnostic on the AI 3D tab. The
					# desktop copy stays hidden, as it was on Advanced.
					_option(&"_ui_3d_debug_btn", "3D Debug", "Off", "Display intermediate AI depth data for troubleshooting.", TARGET_UI, &"on_ai_3d_debug_toggled", false, true),
				]),
			},
			{
				"node_name": &"SettingsAi3dRow",
				"title": "AI 3D",
				"options": [
					_option(&"_ui_3d_cursor_position_btn", "Cursor Position", "Default", "With AI 3D on, moves the drawn cursor left or right to line up with where your clicks land.\nIt moves the cursor you see, not the click.", TARGET_UI, &"on_ai_3d_cursor_position_toggled"),
					_option(&"_ui_3d_depth_sync_btn", "Depth Sync", "Off", "Delay video slightly so it matches the frame used by AI depth inference.", TARGET_UI, &"on_ai_3d_depth_sync_toggled", OS.get_name() == "Android"),
					_option(&"_ui_3d_edge_alignment_btn", "Edge Alignment", "On", "Align on-headset depth edges to colour. Meteor uses server controls.", TARGET_SETTINGS, &"toggle_ai_3d_edge_alignment", OS.get_name() == "Android"),
					_option(&"_ui_3d_contour_cleanup_btn", "Contour Cleanup", "On", "Smooth depth contours. Requires Edge Alignment.", TARGET_SETTINGS, &"toggle_ai_3d_contour_cleanup", OS.get_name() == "Android"),
				],
			},
			{
				"node_name": &"SettingsViewRow",
				"title": "View & Feel",
				"options": [
					_option(&"_ui_recenter_btn", "Recenter", "", "Brings the screen, menu and keyboard in front of where you're looking now.\nThe screen keeps its distance. The headset's own recenter button does the same.", TARGET_SETTINGS, &"recenter_view", _IS_FRAME),
					_option(&"_ui_head_lock_btn", "Head Lock", "Off", HEAD_LOCK_TIPS["Off"], TARGET_SETTINGS, &"toggle_head_lock", _IS_FRAME),
					_option(&"_ui_haptics_btn", "Vibration", "Clicks", "Clicks: a light controller tick when you click something, and a stronger one when you grab. Clicks + Hover: also a faint tick as the pointer moves onto a button or key.", TARGET_SETTINGS, &"toggle_haptics", _IS_FRAME),
					_option(&"_ui_mic_key_btn", "Keyboard Mic Key", "Nightfall", "What the keyboard's Mic key opens. Windows: Windows dictation (Win+H).\nNightfall: voice typing on the headset (tap to start and stop, or hold while talking).", TARGET_SETTINGS, &"cycle_mic_key_mode", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsVoiceRow",
				"title": "Voice Commands",
				"options": [
					_option(&"_ui_voice_list_btn", "Voice Commands", "", "Shows every voice command.\nTo use one while voice typing, say it on its own, not inside a sentence.", TARGET_SETTINGS, &"show_voice_commands", _IS_FRAME),
					_option(&"_ui_voice_commands_btn", "Commands", "On", VOICE_COMMANDS_TIPS["On"], TARGET_SETTINGS, &"toggle_voice_commands", _IS_FRAME),
					_option(&"_ui_voice_prefix_btn", "Require 'Nightfall'", "Off", "On: commands only run when you say 'Nightfall' first, as in 'Nightfall select all'.\nUse it if commands go off by accident. Off: you don't have to say it.", TARGET_SETTINGS, &"toggle_voice_prefix", _IS_FRAME),
					_option(&"_ui_voice_confirm_btn", "Confirm Commands", "On", "On: a short popup says what each voice command did. Off: commands run silently.", TARGET_SETTINGS, &"toggle_voice_confirm", _IS_FRAME),
					_option(&"_ui_voice_model_btn", "Speech Model", "Base", "Which speech model voice typing uses.\nSmall gets more words right but takes longer. Base is quicker.", TARGET_SETTINGS, &"cycle_voice_model", _IS_FRAME),
					_option(&"_ui_voice_ease_btn", "Faster Voice Typing", "On", "While your words are worked out, the 3D updates less often so typing is quicker.\nOnly matters when Runs On (AI 3D tab) is Processor.", TARGET_SETTINGS, &"toggle_voice_eases_depth", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsScreenPositionRow",
				"title": "Screen Position",
				"options": [
					_slider(&"_ui_start_distance_btn", "Screen Distance", "How far away the screen starts when Nightfall opens (At Launch: In Front).\nThe screen moves there when you let go, so you can see it.", TARGET_SETTINGS, &"set_screen_start_distance", _IS_FRAME, 56, 36),
					_slider(&"_ui_screen_size_btn", "Screen Size", "Makes the screen smaller or larger. Dragging a corner of the screen does the same;\nthis also brings back a screen that has grown out of reach.", TARGET_SETTINGS, &"set_screen_size", _IS_FRAME, 25, 100),
					_option(&"_ui_keep_room_btn", "At Launch", "In Front", "In Front: the screen starts in front of you each time.\nSame Spot: it starts where it was last time in your room (for a fixed setup).", TARGET_SETTINGS, &"toggle_keep_room_position", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsPositionsRow",
				"title": "Menu & Keyboard Position",
				"options": [
					_option(&"_ui_save_spots_btn", "Save As Default", "", "Remember where the menu and keyboard are now, relative to you.\nA long press on their grab bars puts them back there.", TARGET_SETTINGS, &"save_panel_spots", _IS_FRAME),
					_option(&"_ui_reset_spots_btn", "Original Default", "", "Forget your saved spots.\nThe menu and keyboard go back to Nightfall's own.", TARGET_SETTINGS, &"reset_panel_spots", _IS_FRAME),
					_option(&"_ui_room_hide_btn", "Hide Windows in Room View", "Off", "On: double-tapping the Steam button hides the screens, menu and keyboard.\nDouble-tap again to bring them back. Off: they stay in view.", TARGET_SETTINGS, &"toggle_hide_in_room_view", _IS_FRAME),
					_option(&"_ui_kb_follow_btn", "Menu & Keyboard Follow", "On", "On: moving the screen brings the menu and keyboard along. Their own bars move only them.\nOff: each moves separately.", TARGET_SETTINGS, &"toggle_keyboard_follows_screen", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsGeneralRow",
				"title": "General",
				"options": [
					_option(&"_ui_language_btn", "Language", "English", "Choose the language used by Nightfall's menus.", TARGET_UI, &"on_language_pressed"),
					# Steam Frame: the way back for someone whose settings have got into a mess.
					_option(&"_ui_reset_settings_btn", "Reset Settings", "", "Every setting in the menu goes back to Nightfall's defaults; then Nightfall restarts. Press twice.\nYour paired PCs, button mappings and profiles, language and speech models are kept.", TARGET_SETTINGS, &"reset_settings", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsInputRow",
				"title": "Input",
				"options": [
					# Steam Frame: hidden (grip is right click there; the Buttons tab has a Double Click action).
					_option(&"_ui_double_click_btn", "Double Click", "Click Twice", "Click Twice: pull the trigger twice quickly. Trigger + Grip: squeeze both together for one double-click.", TARGET_SETTINGS, &"cycle_double_click_mode", not _IS_FRAME),
					# What Cursor Follow: Capacitive Touch does with the VR cursor of a controller no finger is on.
					_option(&"_ui_put_down_btn", "Touch VR Cursor", "Dim", "Only with Cursor Follow: Capacitive Touch. When no finger is on the controller, the VR cursor:\nHide: goes away. Dim: faint, can't click. Stay Active: still works.", TARGET_SETTINGS, &"toggle_put_down_pointer", _IS_FRAME),
					# A curved main screen drawn sharp on layers (FrameSharpCurve), not offered.
					_option(&"_ui_curved_layer_btn", "Curved Screen", "3D Scene", "How a curved screen is drawn. 3D Scene: by Nightfall in the scene, a little softer.\nLayer (trial): drawn sharp on layers of its own; controllers go behind it.", TARGET_SETTINGS, &"toggle_curved_layer", _IS_FRAME and FrameSharpCurve.OFFERED),
					# Background Resolution (SettingsController.BG_RES_WIDTHS).
					_option(&"_ui_bg_res_btn", "Background Resolution", "Auto", "Background sharpness on SteamVR before 2.19, which drew backgrounds into the 3D scene.\nSince SteamVR 2.19, backgrounds are handed to SteamVR as layers and this has no effect.", TARGET_SETTINGS, &"cycle_bg_res", _IS_FRAME),
					# Nightfall's icon in SteamVR's dashboard bar, as the installer sets it (only where its helper is installed).
					_option(&"_ui_wifi_power_btn", "Wi-Fi Power Saving", "On", "Off (recommended): off while Nightfall runs, so you can reconnect right after.\nOn: left on. The Wi-Fi may then stop for a minute after a stream ends.", TARGET_SETTINGS, &"toggle_wifi_power", _IS_FRAME and SettingsController.wifi_power_offered()),
					_option(&"_ui_dashboard_icon_btn", "Dashboard Icon", "Off", "Nightfall's icon in SteamVR's dashboard bar, which opens Nightfall.\nOff takes it out of the bar; On puts it back.", TARGET_SETTINGS, &"toggle_dashboard_icon", _IS_FRAME and SettingsController.dashboard_icon_offered()),
					# The heat icon beside the signal bars (it opens the Headset page).
					# Copy and paste between the headset and the PC (ClipboardSharing).
					_option(&"_ui_clipboard_btn", "Clipboard Sharing", "On", "On: Copy and Paste carry text between the headset and the PC during a stream.\nThe PC's Meteor must allow it too. Copied text is never logged.", TARGET_SETTINGS, &"toggle_clipboard_sharing", _IS_FRAME),
					_option(&"_ui_heat_icon_btn", "Heat Icon", "Gauge", "The menu's heat icon, which opens the Headset page (temperatures, power).\nIt is amber while the headset slows down to cool off, red near a chip's limit.", TARGET_SETTINGS, &"cycle_heat_icon", _IS_FRAME),
					_option(&"_ui_battery_icon_btn", "Battery Icon", "Off", "A battery icon beside the heat icon, which opens the Headset page.\nNumber: the charge as a number inside it.", TARGET_SETTINGS, &"cycle_battery_icon", _IS_FRAME),
					# One popup when the headset starts slowing a chip down for heat.
					# Smooth Video (TextureUploader's SmoothVideoQueue) and voice typing's threads, not offered.
					_option(&"_ui_smooth_video_btn", "Smooth Video", "Off", "On: the PC's pictures are shown evenly, at the spacing the PC drew them, one headset\nframe later. For judder while dragging windows. A trial setting; Off is as before.", TARGET_SETTINGS, &"toggle_smooth_video", false),
					_option(&"_ui_voice_threads_btn", "Voice Threads", "4", "How many of the processor's cores work out what you said: 4, 3 or 2. A trial setting:\nfewer may type faster, or not, since the headset's other work shares those cores.", TARGET_SETTINGS, &"toggle_voice_threads", false),
					_option(&"_ui_heat_warning_btn", "Heat Warning", "Off", "A popup when the headset starts slowing itself down to cool off, with what can help.\nThe headset slows itself down safely either way; this only tells you when it does.", TARGET_SETTINGS, &"toggle_heat_warning", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsDisplayRow",
				"title": "Display",
				"options": [
					# Not on the Steam Frame: its display doesn't go that high.
					_option(&"_ui_high_refresh_btn", "High Refresh Rates", "Off", "Offer 200 and 207 Hz. They can glitch the headset.", TARGET_SETTINGS, &"toggle_high_refresh_rates", not _IS_FRAME),
					# Replaced by the Colors sliders; kept hidden (old voice commands, presets).
					_option(&"_ui_cursor_color_btn", "Cursor Color", "White", "Select the color of Nightfall's cursor.", TARGET_SETTINGS, &"cycle_cursor_color", false),
					_option(&"_ui_cursor_pick_btn", "Cursor", "Default", PICK_TIP, TARGET_SETTINGS, &"open_cursor_color", _IS_FRAME),
					_option(&"_ui_beam_pick_btn", "Beam", "Default", PICK_TIP, TARGET_SETTINGS, &"open_beam_color", _IS_FRAME),
					_option(&"_ui_controller_pick_btn", "Controllers", "Default", PICK_TIP, TARGET_SETTINGS, &"open_controller_color", _IS_FRAME),
					_option(&"_ui_glow_pick_btn", "Glow", "Default", PICK_TIP, TARGET_SETTINGS, &"open_glow_color", _IS_FRAME),
					_slider(&"_ui_cursor_hue_btn", "Cursor Hue", HUE_TIP, TARGET_SETTINGS, &"set_cursor_hue", false, -1, 100),
					_slider(&"_ui_cursor_shade_btn", "Cursor Shade", SHADE_TIP, TARGET_SETTINGS, &"set_cursor_shade", false, SHADE_DETENT, 40),
					_slider(&"_ui_beam_hue_btn", "Beam Hue", HUE_TIP, TARGET_SETTINGS, &"set_beam_hue", false, -1, 100),
					_slider(&"_ui_beam_shade_btn", "Beam Shade", SHADE_TIP, TARGET_SETTINGS, &"set_beam_shade", false, SHADE_DETENT, 40),
					_slider(&"_ui_controller_hue_btn", "Controller Hue", HUE_TIP, TARGET_SETTINGS, &"set_controller_hue", false, -1, 100),
					_slider(&"_ui_controller_shade_btn", "Controller Shade", SHADE_TIP, TARGET_SETTINGS, &"set_controller_shade", false, SHADE_DETENT, 40),
					_slider(&"_ui_glow_hue_btn", "Glow Hue", HUE_TIP, TARGET_SETTINGS, &"set_glow_hue", false, -1, 100),
					_slider(&"_ui_glow_shade_btn", "Glow Shade", SHADE_TIP, TARGET_SETTINGS, &"set_glow_shade", false, SHADE_DETENT, 40),
					_slider(&"_ui_cursor_size_btn", "Cursor Size", "The size of Nightfall's own cursor (Circle or Pointer).", TARGET_SETTINGS, &"set_cursor_size", _IS_FRAME, CURSOR_SIZE_DETENT),
					_option(&"_ui_eye_res_btn", "Screen Res", "Full", "Full: the screen is always drawn at the stream's full sharpness.\nAuto: a screen that looks small or far away is drawn with less, which is cooler.", TARGET_SETTINGS, &"toggle_eye_resolution", _IS_FRAME),
					_option(&"_ui_icon_backdrop_btn", "Icon Backdrop", "On", "The dark panel behind the icons under the screen.\nOff: the icons float on their own and are fainter.", TARGET_SETTINGS, &"toggle_icon_backdrop", _IS_FRAME),
					_slider(&"_ui_beam_fade_btn", "Beam Opacity", "How solid the beam is at your hand.\nIt fades to nothing at the tip.", TARGET_SETTINGS, &"set_beam_fade", _IS_FRAME, BEAM_FADE_DETENT, 9),
					_option(&"_ui_beam_style_btn", "Beam Style", "Even", "Where the beam fades. Even: steadily all the way.\nNear Hand: soon after your hand. Near Tip: stays solid, then fades at the tip.", TARGET_SETTINGS, &"cycle_beam_style", _IS_FRAME),
					_option(&"_ui_beam_color_btn", "Beam Color", "White", "Select the color of the controller beam.", TARGET_SETTINGS, &"cycle_beam_color", false),
					_option(&"_ui_beam_length_btn", "Beam Length", "Standard", BEAM_LENGTH_TIP, TARGET_SETTINGS, &"cycle_beam_length", _IS_FRAME),
					_option(&"_ui_controller_color_btn", "Controller Color", "Default", "Select the color of your Steam Frame controller models.", TARGET_SETTINGS, &"cycle_controller_color", false),
					_option(&"_ui_controller_finish_btn", "Controller Finish", "Matte", "How the controllers look. Matte: no shine. Glossy: SteamVR's own look.\nSoft: matte, with an even light on them.", TARGET_SETTINGS, &"cycle_controller_finish", _IS_FRAME),
					_option(&"_ui_controllers_front_btn", "Controllers in Front", "On", "The controllers are drawn in front of the screens, menu and keyboard.\nOff: they are drawn behind them.", TARGET_SETTINGS, &"toggle_controllers_in_front", _IS_FRAME),
					_option(&"_ui_rest_circles_btn", "Resting Circles", "On", "A faint circle where a controller you have put down is resting, to find it again.\nOff: no circles.", TARGET_SETTINGS, &"toggle_rest_circles", _IS_FRAME),
					_option(&"_ui_bar_hide_btn", "Grab Bar", "Auto-Hide", "What stays visible under the screen when you aren't pointing near it.\nAuto-Hide: nothing. Bar Shown: the grab bar. Bar and Icons: both.", TARGET_SETTINGS, &"toggle_bar_autohide", _IS_FRAME),
					_option(&"_ui_pad_ray_btn", "Game Mode Ray", "Shown", "Hidden: no pointer ray while the controllers act as a gamepad.\nIt comes back when you leave gamepad mode.", TARGET_SETTINGS, &"toggle_pad_ray", _IS_FRAME),
					_option(&"_ui_pad_icon_btn", "Gamepad Icon", "Auto-Hide", "The gamepad icon shown under the screen in game controller mode.\nAuto-Hide: it appears when you point at its place. Always Shown: it stays visible.", TARGET_SETTINGS, &"toggle_pad_icon", _IS_FRAME),
					_option(&"_ui_pad_sticks_btn", "Stick Click Shortcut", "On", "On: clicking both sticks turns game controller mode on; holding both for 1.5 s turns it off.\nOff: the sticks never switch it. Use the menu or the gamepad icon under the screen.", TARGET_SETTINGS, &"toggle_pad_sticks", _IS_FRAME),
					# Shown only while a camera add-on is fitted (SettingsController.refresh_addon_cameras()).
					_option(&"_ui_camera_limit_btn", "Camera FPS Limit", "Auto", "With a color camera add-on: 90 fps while Passthrough is on, so head turns don't hitch.\nAuto: only while the color camera is the one showing the room. On: whenever it is fitted.", TARGET_SETTINGS, &"cycle_camera_limit", _IS_FRAME),
					_option(&"_ui_bg_guard_btn", "Background Safeguard", "On", "On: Artemis backgrounds show as black at 120 and 144 Hz, so the frame rate holds.\nOff: they show at any rate. May cause dropped frames, tearing and heat.", TARGET_SETTINGS, &"toggle_bg_rate_guard", _IS_FRAME),
					_option(&"_ui_second_link_btn", "Stream Connection", "Multi-Link", FrameSecondLink.MODE_TIPS[0], TARGET_SETTINGS, &"cycle_link_mode", _IS_FRAME),
				],
			},
			{
				"node_name": &"SettingsConnectionRow",
				"title": "Connection",
				"options": [
					_option(&"_ui_reconnect_btn", "Auto-Reconnect", "On", "Reconnects by itself if the stream is interrupted.", TARGET_SETTINGS, &"cycle_auto_reconnect"),
					_option(&"_ui_idle_btn", "Idle Disconnect", "Off", "Ends the stream after this long without a click or button press.", TARGET_SETTINGS, &"cycle_idle_timeout"),
					_option(&"_ui_quick_start_btn", "Quick Start", "Off", ("When Nightfall starts, it connects by itself\nto the PC and app you used last." if _IS_FRAME else "Automatically reconnect to the most recently used host and application."), TARGET_SETTINGS, &"cycle_quick_start"),
					_option(&"_ui_fix_cursor_btn", "Fix PC Cursor Hide", "", "If the PC's cursor shows while Hide PC Cursor is On, or stays hidden while it is Off,\npress this once to put the two back in step.", TARGET_SETTINGS, &"fix_pc_cursor", _IS_FRAME),
					_option(&"_ui_forget_meteor_btn", "Forget Meteor Keys", "", "Rarely needed: only if Nightfall says Meteor's key changed after you reset Meteor yourself.\nIt then trusts the new key. Your PC stays paired.", TARGET_SETTINGS, &"forget_meteor_keys"),
				],
			},
			{
				"node_name": &"SettingsMicrophoneRow",
				"title": "Microphone",
				"options": [
					_option(&"_ui_microphone_btn", "Microphone", "Off", "Sends the headset's microphone to the PC through Meteor.\nNeeds VB-CABLE installed on the PC.", TARGET_SETTINGS, &"toggle_microphone"),
					_option(&"_ui_audio_output_btn", "Audio Output", "Native", "Compare Native / AudioTrack playback; reconnects. Test with Volume: Normal.", TARGET_SETTINGS, &"cycle_audio_output", OS.get_name() == "Android"),
				],
			},
			{
				"node_name": &"SettingsAboutRow",
				"title": "About",
				"options": [
					_option(&"_ui_licences_btn", "Licenses", "", "Show the licenses of Nightfall and the software it includes.", TARGET_UI, &"on_licences_pressed"),
					_option(&"_ui_source_btn", "Source Code", "GitHub", "Free software (GPLv3). Source code: github.com/Wrexlax/nightfall", TARGET_UI, &"on_source_pressed"),
					_option(&"_ui_logging_btn", "Logging", "On", LOGGING_TIPS["On"], TARGET_SETTINGS, &"toggle_logging", _IS_FRAME),
					# Shows the Legacy section (AppSettings.frame_legacy_shown).
					_option(&"_ui_legacy_btn", "Legacy Options", "Disabled", LEGACY_TIP, TARGET_SETTINGS, &"toggle_legacy_options", _IS_FRAME),
					_option(&"_ui_safeguards_btn", "Performance Safeguards", "Enabled", SAFEGUARDS_TIP, TARGET_SETTINGS, &"toggle_safeguards_shown", _IS_FRAME),
				],
			},
		],
	},
]

# A slider in option-button form: drag across it (or click a spot) to set
# 0-100. The action is called as action(value: int, commit: bool).
## `detent` (0-100, the bar's fill) marks the default value, which is easier to land on.
static func _slider(field: StringName, label: String, tooltip: String, target: StringName, action: StringName, visible: bool = true, detent: int = -1, steps: int = 20) -> Dictionary:
	var o := _option(field, label, "", tooltip, target, action, visible)
	o["slider"] = true
	o["detent"] = detent
	o["steps"] = steps
	return o

## The Frame has no runtime sharpening (SteamVR offers none): Nightfall's own.
const SHARPEN_TIP_FRAME := "Sharpen the fine detail of the stream. Off shows the picture as the PC sends it."

## Cursor Size runs 50% to 250% in 10% steps; 100% is the mark.
const CURSOR_SIZE_DETENT := 25

## Colors and Beam Length.
## Steam Frame: the Static color is under Advanced Settings, not beside Ambient.
const AMBIENT_TIP_FRAME := "A glow around the screen. Static: one color (Advanced Settings > Colors > Glow).\nSlow and Live: the picture's own colors. Slow changes gently, Live follows quickly."
const PICK_TIP := "Opens the color picker: a color map, fine-tuning sliders and a hex code."
const HUE_TIP := "Far left: Default, then Gray, then the colors.\nDefault is white; for the controllers, their own look."
const SHADE_TIP := "Left: black. Middle: the full color. Right: white.\nMoving it while on Default changes the color to Gray."
## Shade's mark: the full colour, in the middle.
const SHADE_DETENT := 50
const BEAM_LENGTH_TIP := "Standard: a short beam that fades out.\nAdaptive: goes 90% of the way to your target, then fades out."

## Beam Opacity runs 10% to 100% in 10% steps; 50% is the mark.
const BEAM_FADE_DETENT := 44

## The FPS option's tooltip; SettingsController.refresh_pcvr_timing_ui() puts
## it back after PCVR has borrowed the button.
const FPS_TOOLTIP := "Choose the stream frame rate and matching headset refresh rate."
const FPS_TOOLTIP_FRAME := "The stream's frame rate, and the headset's display rate with it. Lower is cooler.\nWith a camera add-on, Passthrough holds it at 90 (Advanced > Performance)."

static func fps_tooltip() -> String:
	return FPS_TOOLTIP_FRAME if _IS_FRAME else FPS_TOOLTIP

static func _option(
	field: StringName,
	label: String,
	value: String,
	tooltip: String,
	target: StringName,
	action: StringName,
	visible: bool = true,
	disabled: bool = false
) -> Dictionary:
	return {
		"field": field,
		"label": label,
		"value": value,
		"tooltip": tooltip,
		"target": target,
		"action": action,
		"visible": visible,
		"disabled": disabled,
	}

static func _tab_button(
	field: StringName,
	label: String,
	index: int,
	tooltip: String,
	visible: bool = true,
	disabled: bool = false,
	alpha: float = 1.0
) -> Dictionary:
	return {
		"field": field,
		"label": label,
		"index": index,
		"tooltip": tooltip,
		"visible": visible,
		"disabled": disabled,
		"alpha": alpha,
	}

static func get_tab(id: StringName) -> Dictionary:
	for tab in get_tabs():
		if tab["id"] == id:
			return tab
	return {}

static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var tab_ids := {}
	var fields := {}
	var valid_targets := {
		TARGET_UI: true,
		TARGET_SETTINGS: true,
		TARGET_SCREEN: true,
		TARGET_CONTROLLER: true,
	}
	var tab_indexes := {}
	for button in get_tab_buttons():
		var tab_index: int = button.get("index", -1)
		if tab_index < 0 or tab_indexes.has(tab_index):
			errors.append("Menu tab indexes must be non-negative and unique: %d" % tab_index)
		tab_indexes[tab_index] = true
		if button.get("field", &"") == &"" or button.get("label", "") == "" or button.get("tooltip", "") == "":
			errors.append("Menu tab buttons require a field, label, and tooltip")
	for tab in get_tabs():
		var tab_id: StringName = tab.get("id", &"")
		if tab_id == &"" or tab_ids.has(tab_id):
			errors.append("Menu tab IDs must be non-empty and unique: %s" % tab_id)
		tab_ids[tab_id] = true
		for row in tab.get("rows", []):
			var options: Array = row.get("options", [])
			# What counts is what shows on this device: the Steam Frame port
			# adds options that are hidden elsewhere, and its wider menu
			# takes rows of five.
			var shown := 0
			for option in options:
				if option.get("visible", true):
					shown += 1
			var most := 5 if _IS_FRAME else 4
			if options.is_empty() or shown > most:
				errors.append("Menu row %s must contain one to %d visible options" % [row.get("node_name", &""), most])
			for option in options:
				var field: StringName = option.get("field", &"")
				if field == &"" or fields.has(field):
					errors.append("Menu option fields must be non-empty and unique: %s" % field)
				fields[field] = true
				if not valid_targets.has(option.get("target", &"")):
					errors.append("Menu option %s has an unknown command target" % field)
				if option.get("action", &"") == &"":
					errors.append("Menu option %s has no command" % field)
				if option.get("tooltip", "") == "":
					errors.append("Menu option %s has no tooltip" % field)
	return errors
