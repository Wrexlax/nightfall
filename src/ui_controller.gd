class_name UIController
extends RefCounted
## The icons at the menu's top left (recenter, heat, signal, gear) at one
## size: each about TOOLBAR_GLYPH px tall, centred in a 60 px wide button.
## (The dot is a letter; this font size makes it about 24 px.)
const TOOLBAR_GLYPH := 24.0
const TOOLBAR_ICON := 26
const TOOLBAR_DOT_FONT := 30

const PCVRVideoSettings = preload("res://src/pcvr_stream_settings.gd")
const PCVRTelemetry = preload("res://src/pcvr_stream_telemetry.gd")

var main: Node3D
var _tab_display: Control
var _tab_stream: Control
var _tab_control: Control
var _tab_monitors: Control
var _screen_source_status: Label
var _open_browser_btn: Button
var _close_browser_btn: Button
var _browser_resolution_btn: Button
var _browser_screens_btn: Button
var _tab_ai3d: Control
var _tab_picture: Control
var _tab_settings: Control
var _tab_btn_display: Button
var _tab_btn_stream: Button
var _tab_btn_control: Button
var _tab_btn_buttons: Button
var _tab_buttons: Control
var _tab_btn_monitors: Button
var _tab_btn_ai3d: Button
var _tab_btn_picture: Button
var _tab_btn_settings: Button
var _settings_gear_btn: Button
var _pcvr_link: Button
var _connection: FrameConnectionPanel
var _headset: FrameHeadsetPanel
var _pcvr_refresh_elapsed := 0.0
var _vr_library: VBoxContainer
var _vr_library_open := false
var _pcvr_page: VBoxContainer
var _pcvr_info: Label
var _pcvr_resolution_btn: Button
var _pcvr_resolution_range_btn: Button
var _pcvr_bitrate_btn: Button
var _pcvr_sharpen_btn: Button
var _pcvr_sampling_btn: Button
var _pcvr_foveation_btn: Button
var _pcvr_status: Label
var _pcvr_exit_btn: Button
var _pcvr_telemetry := PCVRTelemetry.new()
var _pcvr_video := PCVRVideoSettings.new()
var _desktop_tab_before_pcvr := 0
var _settings_scroll: ScrollContainer
var _brand_label: Label
# Hidden while Advanced Settings is open, so its page can use the whole menu
# below the top row: the tab bar, the status line and the grab bar.
var _settings_hidden_chrome: Array[Control] = []
var _tab_before_settings: int = 0
var _bottom_margin: Control
var _language_grid: GridContainer
var _licences: VBoxContainer
var _licence_index := 0
var _licence_lines := PackedStringArray()
var _licence_page := 0
const LICENCE_PAGE_LINES := 80
# Drag-to-scroll state for the Settings page (see _on_scroll_drag_input()).
var _scroll_drag_start_y: float = 0.0
var _scroll_drag_last_y: float = 0.0
var _scroll_drag_pending_travel: float = 0.0
var _scroll_dragged: bool = false
var _preset_row: HBoxContainer
var _current_tab: int = 0
var _temporary_status_generation: int = 0
var _temporary_status_active: bool = false
var _tooltip_panel: PanelContainer
var _tooltip_label: Label
var _tooltip_candidate: Button
var _tooltip_visible_target: Button
var _tooltip_generation: int = 0

const PRESET_CARD_SIZE := Vector2(96, 62)
const PRESET_DIAGRAM_SIZE := Vector2(84, 42)
const PRESET_PRIMARY_COLOR := Color(0.55, 0.78, 1.0, 0.9)
const PRESET_SECONDARY_COLOR := Color(1, 1, 1, 0.35)
const TOOLTIP_META := &"nightfall_tooltip"
const TOOLTIP_DELAY_SEC := 0.55
# Two lines tall (fits the 102 px strip above the menu) so longer tips wrap
# instead of being cut off.
const TOOLTIP_VIEWPORT_SIZE := Vector2i(1160, 96)
const SETTINGS_TAB := 6
const PCVR_PAGE := 7 # Replacement page, deliberately not an ordinary tab.
# Steam Frame's Buttons tab. It was 7 before upstream 0.9 took 7 for PCVR_PAGE.
const BUTTONS_TAB := 8
# Steam Frame: the Connection page, a replacement page like Advanced Settings.
const CONNECTION_PAGE := 9
# Steam Frame: the Headset page (temperatures, power), opened by the thermometer.
const HEADSET_PAGE := 10
## The colour picker, opened from Advanced > Colors.
const COLOR_PAGE := 11
var _color_page: ColorPickerPage
var _scroll_before_color := 0
# Space under the menu's last row; the Settings page only needs to clear the
# rounded corners, since it is already inset 24px from the sides.
const MENU_BOTTOM_MARGIN_PX := 32
const SETTINGS_BOTTOM_MARGIN_PX := 12
# Pointer travel (UI pixels, about 1 mm each) before a press on the Settings
# page becomes a scroll instead of a click.
const SCROLL_DRAG_THRESHOLD_PX := 16.0
const OPTION_LABEL_META := &"nightfall_option_label"
const OPTION_VALUE_META := &"nightfall_option_value"
# Keep the AI depth inspection controls available for future troubleshooting
# without exposing them in release UI.
# Temporary model-validation build: expose the raw depth-map selector while
# keeping the separate post-processing-stage control hidden. The standard-head
# ZipDepth experiment needs direct visual confirmation of its OpenCL output.
const SHOW_AI3D_DEPTH_DEBUG := false
const SHOW_AI3D_PROCESS_DEBUG := false

func _init(owner: Node3D):
	main = owner

func set_hovered_tooltip(button: Button) -> void:
	if button != null and (not is_instance_valid(button) or not button.is_visible_in_tree()):
		button = null
	if button != null and String(button.get_meta(TOOLTIP_META, "")).is_empty():
		button = null
	if button == _tooltip_candidate:
		return
	_tooltip_candidate = button
	_tooltip_generation += 1
	var generation := _tooltip_generation
	if button == null:
		_hide_tooltip()
		return
	if _tooltip_visible_target != null:
		_show_tooltip(button)
		return
	await main.get_tree().create_timer(TOOLTIP_DELAY_SEC).timeout
	if generation != _tooltip_generation or button != _tooltip_candidate:
		return
	if not is_instance_valid(button) or not button.is_visible_in_tree() or not main.ui_visible:
		return
	_show_tooltip(button)

func clear_tooltip() -> void:
	_tooltip_candidate = null
	_tooltip_generation += 1
	_hide_tooltip()

func _show_tooltip(button: Button) -> void:
	if not _tooltip_panel or not _tooltip_label:
		return
	var tooltip := String(button.get_meta(TOOLTIP_META, ""))
	if tooltip.is_empty():
		_hide_tooltip()
		return
	_tooltip_visible_target = button
	_tooltip_label.text = Localization.t(tooltip)
	_tooltip_panel.visible = true

func _hide_tooltip() -> void:
	_tooltip_visible_target = null
	if _tooltip_panel:
		_tooltip_panel.visible = false

const EXIT_TIP_FRAME := "Close Nightfall. Press twice: the first press asks, the second closes."
const EXIT_CONFIRM_SEC := 3.0
var _exit_armed := false

## Exit: at once elsewhere; on the Frame the first press turns it into
## "Exit?" for a few seconds, and only a press on that closes Nightfall.
func _exit_pressed() -> void:
	if not MenuSchema._IS_FRAME or _exit_armed:
		main.exit_app()
		return
	_exit_armed = true
	var btn: Button = main._ui_exit_btn
	btn.text = "Exit?"
	await main.get_tree().create_timer(EXIT_CONFIRM_SEC).timeout
	_disarm_exit()

func _disarm_exit() -> void:
	_exit_armed = false
	if main._ui_exit_btn and is_instance_valid(main._ui_exit_btn):
		main._ui_exit_btn.text = "Exit"

func _set_button_tooltip(button: Button, tooltip: String) -> Button:
	button.set_meta(TOOLTIP_META, tooltip)
	# Suppress Godot's separate desktop tooltip; Nightfall renders one shared
	# bar for both mouse and projected XR pointers.
	button.tooltip_text = ""
	# A button whose tooltip follows its setting (Quality on the Steam Frame)
	# is pressed with the pointer on it: the bar showing its old tooltip is
	# rewritten there and then, not when the pointer next comes back.
	if button == _tooltip_visible_target:
		_show_tooltip(button)
	return button

func _build_tooltip_surface() -> void:
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "TooltipBar"
	_tooltip_panel.position = Vector2((main._ui_viewport_size.x - TOOLTIP_VIEWPORT_SIZE.x) / 2.0, 0)
	_tooltip_panel.size = TOOLTIP_VIEWPORT_SIZE
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tooltip_style := StyleBoxFlat.new()
	tooltip_style.bg_color = Color(0.06, 0.06, 0.10, 0.45)
	tooltip_style.set_corner_radius_all(30)
	tooltip_style.content_margin_left = 24
	tooltip_style.content_margin_right = 24
	tooltip_style.content_margin_top = 8
	tooltip_style.content_margin_bottom = 8
	_tooltip_panel.add_theme_stylebox_override("panel", tooltip_style)
	_tooltip_label = Label.new()
	_tooltip_label.add_theme_font_size_override("font_size", 24)
	_tooltip_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	if main.get("device_is_steam_frame") == true:
		# As solid as the menu itself: the faint bar was hard to read over a
		# bright room or picture.
		tooltip_style.bg_color = Color(0.06, 0.06, 0.10, 0.92)
		_tooltip_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_tooltip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tooltip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.max_lines_visible = 2
	_tooltip_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_child(_tooltip_label)
	_tooltip_panel.visible = false
	# The first 102 pixels extend above the unchanged 580px menu body. This
	# control ignores pointer events; only the original menu body has a hitbox.
	main.ui_viewport.add_child(_tooltip_panel)

# ":" added (2026-08-26) so an optional custom port can be typed directly
# into %IPInput as "ip:port" - see main.gd's parse_ip_port().
func setup_numpad():
	var keys = ["7","8","9","4","5","6","1","2","3",".","0",":","DEL"]
	for key in keys:
		var btn = Button.new()
		btn.text = key
		btn.custom_minimum_size = Vector2(120, 70)
		btn.size_flags_stretch_ratio = 1.0
		btn.pressed.connect(on_numpad_key.bind(key))
		main.get_node("%Numpad").add_child(btn)

# Max length raised from 15 (bare "255.255.255.255") to 21
# ("255.255.255.255:65535", the longest possible ip:port string) to fit an
# optional port suffix.
func on_numpad_key(key: String):
	if key == "DEL":
		var text = main.get_node("%IPInput").text
		if text.length() > 0:
			main.get_node("%IPInput").text = text.substr(0, text.length() - 1)
	elif main.get_node("%IPInput").text.length() < 21:
		main.get_node("%IPInput").text += key

func on_ipinput_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		main.get_node("%Numpad").visible = true

func on_sbs_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_sbs_mode()

func on_ai_3d_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_model()

func on_ai_3d_gpu_api_toggled():
	main.settings_controller.cycle_ai_3d_gpu_api()

# Main-page On/Off toggle (2026-08-28) - was the old Off/Auto/Fast/Standard
# cycle; that tier selection moved to on_ai_3d_mode_toggled() below.
func on_ai_3d_speed_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.toggle_ai_3d_enabled()

func on_ai_3d_mode_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_mode()

func on_ai_3d_type_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_type()

func on_ai_3d_hz_cap_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_hz_cap()

func on_ai_3d_separation_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_separation()

func on_ai_3d_convergence_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_convergence()

func on_ai_3d_cursor_position_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_cursor_position()

func on_ai_3d_depth_sync_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.toggle_ai_3d_depth_sync()

func on_ai_3d_depth_view_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.toggle_ai_3d_depth_view()

func on_ai_3d_reset_pressed():
	main.settings_controller.reset_ai_3d_effect_settings()

func on_ai_3d_debug_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_debug()

func on_ai_3d_process_debug_toggled():
	main.auto_detect_enabled = false
	main.settings_controller.cycle_ai_3d_process_debug()

func on_ai_3d_priority_toggled():
	main.settings_controller.cycle_ai_3d_gpu_priority()

func update_stereo_shader():
	if main.screen_mesh.material_override is ShaderMaterial:
		main.screen_mesh.material_override.set_shader_parameter("stereo_mode",
			main.settings_controller.get_stereo_mode() if main.primary_media_active() else 0)
	update_option_btn(main._ui_sbs_btn, main.settings_controller.sbs_labels[main.settings.host.sbs_mode])
	# Main-page control is a plain On/Off toggle now (2026-08-28) - tier
	# selection moved to the AI 3D tab's own "3D Mode" control below.
	update_option_btn(main._ui_3d_speed_btn, "On" if main.settings.host.ai_3d_speed != 0 else "Off")
	update_option_btn(main._ui_3d_enable_btn, "On" if main.settings.host.ai_3d_speed != 0 else "Off")
	# Shows main.settings.host.ai_3d_last_mode while Off (disabled/greyed, but still
	# reflects what the main-page toggle will restore to when turned back on).
	update_option_btn(main._ui_3d_mode_btn, main.settings_controller.ai_3d_speed_labels[main.settings.host.ai_3d_speed if main.settings.host.ai_3d_speed != 0 else main.settings.host.ai_3d_last_mode])
	# get_depth_backend_label() already resolves Auto/no-GPU-variant
	# fallback correctly (see settings_controller.gd's get_depth_backend_index()) -
	# no separate Auto-display special-casing needed here.
	update_option_btn(main._ui_3d_type_btn, main.settings_controller.get_depth_backend_label())
	# Auto's model is policy-driven rather than the persisted manual slot. Ask
	# SettingsController for the effective label so Linux displays its real
	# ZipDepth-384/Vulkan default (or MiDaS-256 after an explicit CPU choice).
	update_option_btn(main._ui_3d_btn, main.settings_controller.get_depth_model_label())
	if main._ui_3d_gpu_api_btn:
		update_option_btn(main._ui_3d_gpu_api_btn, main.settings_controller.get_ai_3d_gpu_api_label())
	update_option_btn(main._ui_3d_hz_cap_btn, main.settings_controller.hz_cap_label())
	# Separation/Convergence are never Auto-overridden (they stay live under
	# Auto - see update_3d_btn_state()), so no Auto-aware branching needed.
	update_option_btn(main._ui_3d_separation_btn, main.settings_controller.get_ai_3d_separation_label())
	update_option_btn(main._ui_3d_convergence_btn, main.settings_controller.get_ai_3d_convergence_label())
	main.settings_controller.refresh_ai_3d_sliders()
	update_option_btn(main._ui_3d_cursor_position_btn, main.settings_controller.get_ai_3d_cursor_position_label())
	update_option_btn(main._ui_3d_depth_sync_btn, "On" if main.settings.host.ai_3d_depth_sync else "Off")
	update_option_btn(main._ui_3d_edge_alignment_btn, "On" if main.settings.host.ai_3d_edge_alignment else "Off")
	update_option_btn(main._ui_3d_contour_cleanup_btn, "On" if main.settings.host.ai_3d_contour_cleanup else "Off")
	update_option_btn(main._ui_3d_depth_view_btn, "On" if main.settings.host.ai_3d_depth_view else "Off")
	update_option_btn(main._ui_3d_debug_btn, main.settings_controller.ai_3d_debug_labels[main.settings.host.ai_3d_debug])
	if main._ui_3d_process_debug_btn:
		update_option_btn(main._ui_3d_process_debug_btn,
			main.settings_controller.ai_3d_process_debug_labels[main.settings.host.ai_3d_process_debug])
	update_3d_btn_state()

var _last_3d_state_log := ""
var _ai3d_toggle_btn: Button = null

## Steam Frame: the note at the top of the AI 3D page, "" for none. Without
## depth on the headset, AI 3D needs Meteor. With it: while Meteor is the
## chosen depth and the headset's own model is doing the work instead,
## because the PC's Meteor has its depth switched off (`through_meteor` and
## not `offered`) or its maps have stopped arriving (`filling_in`).
## Shown on the AI 3D page while the stream doesn't pass through Meteor at
## all: the headset's own depth works, and nothing else would tell a new user
## that Meteor's is sharper and lighter. A click on it hides it for good:
## nobody wants that note forever.
const METEOR_HINT := "For sharper 3D that is lighter on the headset, install Nightfall Frame Meteor on your PC.\nUntil then the headset's own model is in use. Click this note to hide it for good."

static func frame_ai3d_note(headset_depth: bool, streaming: bool, ai3d_on: bool, through_meteor: bool,
		offered: bool, declined: bool, filling_in: bool, hint: bool = false) -> String:
	if not headset_depth:
		return "" if offered else "AI 3D on the Steam Frame uses Nightfall Frame Meteor on your PC.\nStart Meteor on the PC, then reconnect."
	if not streaming or not ai3d_on or declined:
		return ""
	if through_meteor and not offered:
		return "Meteor on your PC has its depth switched off (its menu: Host depth). The headset's model is in use."
	if filling_in:
		return "Not receiving depth from Meteor on your PC. The headset's model is filling in until it returns."
	if hint and not through_meteor:
		return METEOR_HINT
	return ""

func refresh_ai3d_note() -> void:
	var note = _tab_ai3d.get_node_or_null("Ai3dNotice") if _tab_ai3d else null
	if note == null or main.get("device_is_steam_frame") != true:
		return
	var sc = main.settings_controller
	var depth = main.get("depth_estimator")
	var text := frame_ai3d_note(sc.frame_depth_available(), main.is_streaming, main.settings.host.ai_3d_speed != 0,
		_through_meteor(), sc.meteor_depth_offered(), main.settings.host.ai_3d_meteor_declined,
		depth != null and depth.has_method("headset_filling_in") and depth.headset_filling_in(),
		not main.settings.frame_meteor_hint_hidden)
	if not text.is_empty():
		note.text = text
	note.visible = not text.is_empty()
	# Only the suggestion takes clicks: a button lies over it then. A click on
	# anything in the menu that isn't a button moves the menu.
	var over = note.get_node_or_null("Ai3dNoticeHide")
	if over:
		over.visible = text == METEOR_HINT

func _on_ai3d_hint_pressed() -> void:
	var note = _tab_ai3d.get_node_or_null("Ai3dNotice") if _tab_ai3d else null
	if note == null or note.text != METEOR_HINT:
		return
	main.settings.frame_meteor_hint_hidden = true
	main.state_manager.save_state()
	main._log("[AI3D] the suggestion to install Meteor was hidden for good")
	refresh_ai3d_note()

func update_3d_btn_state():
	# With several screens AI-3D still runs, on the primary only (see
	# SettingsController.toggle_ai_3d_enabled()), so it stays adjustable.
	var disabled = main.settings.host.sbs_mode > 0
	if _ai3d_toggle_btn:
		update_option_btn(_ai3d_toggle_btn, "On" if main.settings.host.ai_3d_speed != 0 else "Off")
		_ai3d_toggle_btn.disabled = disabled
	var state_log = "[AI3D] controls: speed=%d sbs_mode=%d screens=%d -> %s" % [
		main.settings.host.ai_3d_speed, main.settings.host.sbs_mode, main.screens.size(),
		"locked (SBS)" if disabled else ("off" if main.settings.host.ai_3d_speed == 0 else "on")]
	if state_log != _last_3d_state_log:
		_last_3d_state_log = state_log
		main._log(state_log)
	for enable_btn in [main._ui_3d_speed_btn, main._ui_3d_enable_btn]:
		if enable_btn:
			enable_btn.disabled = disabled
			enable_btn.modulate.a = 0.3 if disabled else 1.0
	# Android retains the Standard/GPU locks, but exposes its production
	# ZipDepth Model and GPU API selectors.
	var locked = main.settings_controller.ai3d_options_locked()
	if _tab_ai3d:
		var ai3d_row1 = _tab_ai3d.get_node_or_null("Ai3dRow1")
		var ai3d_gap1 = _tab_ai3d.get_node_or_null("Ai3dGap1")
		if ai3d_row1:
			ai3d_row1.visible = true
		if ai3d_gap1:
			ai3d_gap1.visible = true
	# 3D Mode: greyed whenever AI-3D itself is off - unlike Type/Model/Hz
	# Cap below, NOT additionally greyed under Auto, since it's the only
	# control that can switch OUT of Auto.
	var mode_disabled = disabled or main.settings.host.ai_3d_speed == 0 or locked
	refresh_ai3d_note()
	if main._ui_3d_mode_btn:
		# 3D Mode (Auto, Fast, Standard): the warp's quality tier, and Fast's
		# stream size cap at 4K. Hidden on the Frame while only Meteor made
		# depth; it applies to the headset's own warp, so it is back.
		main._ui_3d_mode_btn.visible = not locked
		main._ui_3d_mode_btn.disabled = mode_disabled
		main._ui_3d_mode_btn.modulate.a = 0.3 if mode_disabled else 1.0
	# Model and Hz Cap are meaningless whenever AI-3D is off or Auto is
	# choosing them. Android's platform lock applies only to Model: Standard is
	# enforced there, but its explicit Hz Cap remains user-adjustable.
	var model_disabled = disabled or main.settings.host.ai_3d_speed == 0 or (OS.get_name() != "Android" and main.settings.host.ai_3d_speed == 1)
	if main.settings_controller.frame_depth_available():
		# The Frame has no Auto tier: Model always picks between Meteor and
		# the headset's own models. Its text follows whichever is in force
		# (Meteor comes and goes with the PC).
		# It has nothing to choose while the PC makes the depth.
		model_disabled = disabled or main.settings.host.ai_3d_speed == 0 or main.settings_controller.meteor_depth_selected()
		update_option_btn(main._ui_3d_btn, main.settings_controller.get_depth_model_label())
		if main._ui_3d_type_btn:
			update_option_btn(main._ui_3d_type_btn, main.settings_controller.get_depth_backend_label())
	var hz_disabled = disabled or main.settings.host.ai_3d_speed == 0 or main.settings.host.ai_3d_speed == 1
	# Type is NOT included above (2026-08-30) - Auto was always meant to let
	# you pick GPU or CPU yourself (GPU as the default), not force GPU
	# unconditionally - only tier+model are the table's job. Only greys with
	# the same base conditions Mode itself uses (AI-3D off / sbs conflict),
	# same as effect_disabled below. See get_depth_backend_index()'s Auto
	# branch, which now reads main.settings.host.ai_3d_backend_pref instead of hardcoding
	# GPU.
	var type_disabled = disabled or main.settings.host.ai_3d_speed == 0 or locked
	if main._ui_3d_type_btn:
		# Steam Frame: on-headset depth isn't available yet (Meteor makes the
		# depth on the PC), so the headset-only depth options are hidden.
		main._ui_3d_type_btn.visible = not locked and not main.device_is_steam_frame
		if main.settings_controller.frame_depth_available():
			# On the Frame it says where the depth is made (the PC, or one of
			# the headset's two chips).
			main._ui_3d_type_btn.visible = true
			type_disabled = disabled or main.settings.host.ai_3d_speed == 0
		main._ui_3d_type_btn.disabled = type_disabled
		main._ui_3d_type_btn.modulate.a = 0.3 if type_disabled else 1.0
	if main._ui_3d_btn:
		main._ui_3d_btn.visible = not locked or OS.get_name() == "Android"
		main._ui_3d_btn.disabled = model_disabled
		main._ui_3d_btn.modulate.a = 0.3 if model_disabled else 1.0
	if main._ui_3d_gpu_api_btn:
		var api_disabled = disabled or main.settings.host.ai_3d_speed == 0 or main.settings_controller.is_android_ai3d_auto()
		main._ui_3d_gpu_api_btn.disabled = api_disabled
		main._ui_3d_gpu_api_btn.modulate.a = 0.3 if api_disabled else 1.0
	if main._ui_3d_priority_btn:
		var priority_disabled = disabled or main.settings.host.ai_3d_speed == 0 or main.settings_controller.get_depth_backend_index() != 2 or not main.settings_controller.depth_gpu_priority_available() or (OS.get_name() == "Android" and main.settings_controller.get_ai_3d_gpu_api_effective() != 0)
		main._ui_3d_priority_btn.disabled = priority_disabled
		if main.device_is_steam_frame:
			main._ui_3d_priority_btn.visible = false
		main._ui_3d_priority_btn.modulate.a = 0.3 if priority_disabled else 1.0
	if main._ui_3d_hz_cap_btn:
		# Steam Frame: this caps the depth model on the headset, so it shows
		# only while that is the one in use. With Meteor the PC's rate is set
		# in Meteor's own menu (Rate).
		var headset_depth: bool = main.settings_controller.frame_depth_available() and not main.settings_controller.meteor_depth_selected()
		main._ui_3d_hz_cap_btn.visible = not main.device_is_steam_frame or headset_depth
		if headset_depth:
			hz_disabled = disabled or main.settings.host.ai_3d_speed == 0
		main._ui_3d_hz_cap_btn.disabled = hz_disabled
		main._ui_3d_hz_cap_btn.modulate.a = 0.3 if hz_disabled else 1.0
	# Separation/Convergence/Cursor Position stay live under Auto - they're
	# visual tuning controls, not something the Auto table decides. They grey
	# out whenever AI-3D itself is off; Cursor Position also has no rendering
	# effect outside the AI stereo modes (see main.gd's cursor update).
	var effect_disabled = disabled or main.settings.host.ai_3d_speed == 0
	if main._ui_3d_separation_btn:
		main._ui_3d_separation_btn.disabled = effect_disabled
		main._ui_3d_separation_btn.modulate.a = 0.3 if effect_disabled else 1.0
	if main._ui_3d_convergence_btn:
		main._ui_3d_convergence_btn.disabled = effect_disabled
		main._ui_3d_convergence_btn.modulate.a = 0.3 if effect_disabled else 1.0
	if main._ui_3d_cursor_position_btn:
		main._ui_3d_cursor_position_btn.disabled = effect_disabled
		main._ui_3d_cursor_position_btn.modulate.a = 0.3 if effect_disabled else 1.0
	if main._ui_3d_depth_sync_btn:
		main._ui_3d_depth_sync_btn.disabled = effect_disabled
		main._ui_3d_depth_sync_btn.modulate.a = 0.3 if effect_disabled else 1.0
	var refinement_disabled: bool = effect_disabled or OS.get_name() != "Android" \
		or (main.depth_estimator != null and main.depth_estimator.meteor_in_use())
	if main._ui_3d_edge_alignment_btn:
		main._ui_3d_edge_alignment_btn.disabled = refinement_disabled
		main._ui_3d_edge_alignment_btn.modulate.a = 0.3 if refinement_disabled else 1.0
	if main._ui_3d_contour_cleanup_btn:
		var cleanup_disabled: bool = refinement_disabled or not main.settings.host.ai_3d_edge_alignment
		main._ui_3d_contour_cleanup_btn.disabled = cleanup_disabled
		main._ui_3d_contour_cleanup_btn.modulate.a = 0.3 if cleanup_disabled else 1.0
	if main._ui_3d_depth_view_btn:
		main._ui_3d_depth_view_btn.disabled = effect_disabled
		main._ui_3d_depth_view_btn.modulate.a = 0.3 if effect_disabled else 1.0
	# Debug views depend on AI-3D producing depth, but are independent of the
	# Android model/type/mode lock. The lock hides selectors that cannot be
	# changed on Android; it must not disable this diagnostic control too.
	# Visibility is fixed at build time: shown on Android's AI 3D tab when
	# SHOW_AI3D_DEPTH_DEBUG is set, hidden on the desktop Settings page.
	if main._ui_3d_debug_btn:
		main._ui_3d_debug_btn.disabled = effect_disabled
		main._ui_3d_debug_btn.modulate.a = 0.3 if effect_disabled else 1.0
	if main._ui_3d_process_debug_btn:
		main._ui_3d_process_debug_btn.disabled = effect_disabled
		main._ui_3d_process_debug_btn.modulate.a = 0.3 if effect_disabled else 1.0

func update_stats_btn_state():
	update_option_btn(main._ui_stats_btn, "On" if main.settings.performance_overlay_enabled else "Off")

func update_language_btn():
	update_option_btn(main._ui_language_btn, Localization.language_name(Localization.current()))
	if _language_grid:
		for button in _language_grid.get_children():
			var selected: bool = button.get_meta(&"language_code", "") == Localization.current()
			button.add_theme_color_override("font_color",
				Color(0.35, 0.65, 1.0, 1.0) if selected else Color(1, 1, 1, 0.85))

func on_stats_toggled():
	main.toggle_performance_overlay()

func on_export_logs_pressed():
	main.export_diagnostics()

# The Language option opens a grid of languages beneath it on the Settings
# page; with this many languages, cycling through them would be tedious.
func on_language_pressed():
	if not _language_grid:
		return
	_language_grid.get_parent().visible = not _language_grid.get_parent().visible
	if _language_grid.get_parent().visible:
		_reveal_language_grid.call_deferred()
	_cull_settings_page.call_deferred()

# Hides the Settings page's buttons and labels only once they are completely
# outside the scroll area (the page clips the rest; see _build_scroll_page()). Keeping
# partially visible rows gives the page natural document-style scrolling
# instead of making whole two-row sections pop in and out. Alpha, not
# visibility, keeps the page's layout stable.
func _cull_settings_page():
	if not _settings_scroll or not is_instance_valid(_settings_scroll):
		return
	_cull_outside(_settings_scroll.get_child(0), _settings_scroll.get_global_rect())

func _cull_outside(node: Node, view: Rect2) -> void:
	for child in node.get_children():
		if child is Button or child is Label:
			child.modulate.a = 1.0 if view.intersects(child.get_global_rect()) else 0.0
		elif child is Control:
			_cull_outside(child, view)

## About > Source Code: its address, for a few seconds (as upstream).
const SOURCE_ADDRESS := "github.com/Wrexlax/nightfall"
func on_source_pressed():
	show_temporary_status(SOURCE_ADDRESS, 8.0)
	if main.comp and main.comp.has_method("show_notice"):
		main.comp.show_notice(SOURCE_ADDRESS, 8.0)

# Licences opens a grid of components beneath it, built on first use; the
# chosen component's licence shows below the grid, a page at a time.
func on_licences_pressed():
	if not _settings_scroll:
		return
	if not _licences:
		_build_licences(_settings_scroll.get_child(0))
	_licences.visible = not _licences.visible
	if _licences.visible:
		_reveal_licences.call_deferred()
	_cull_settings_page.call_deferred()

# Voice Commands opens a list of every command beneath its row, built on
# first use.
var _voice_list: VBoxContainer = null
var _voice_list_language := ""

func on_voice_commands_pressed():
	if not _settings_scroll:
		return
	# The list is in the menu's language: made again after that has changed.
	if _voice_list and _voice_list_language != Localization.current():
		var was_open := _voice_list.visible
		_voice_list.get_parent().remove_child(_voice_list)
		_voice_list.queue_free()
		_voice_list = null
		_build_voice_list(_settings_scroll.get_child(0))
		# The toggle below then opens or closes it as the press asks.
		_voice_list.visible = was_open
	if not _voice_list:
		_build_voice_list(_settings_scroll.get_child(0))
	_voice_list.visible = not _voice_list.visible
	if _voice_list.visible:
		refresh_voice_commands()
		_reveal_voice_list.call_deferred()
	_cull_settings_page.call_deferred()

func _reveal_voice_list():
	if _settings_scroll and _voice_list:
		_settings_scroll.ensure_control_visible(_voice_list.get_child(1))

func refresh_voice_commands():
	if not _voice_list:
		return
	var note := _voice_list.get_node("VoiceNote") as Label
	var pack := VoicePacks.current()
	if not pack.is_empty():
		var words: Dictionary = pack["list"]
		note.text = String(words.get("note_off", "")) if not main.settings.voice_commands else \
			String(words.get("note_prefix" if main.settings.voice_require_prefix else "note", ""))
		return
	if not main.settings.voice_commands:
		note.text = "Voice commands are off (Commands: Off, above): everything you say is typed."
		return
	note.text = ("Start every command with \"Nightfall\" (Require 'Nightfall' is on), e.g. \"Nightfall select all\"." \
		if main.settings.voice_require_prefix else \
		"Hold your voice button and say a command on its own. Saying \"Nightfall\" first also works.") \
		+ " The name alone switches an on/off setting: \"depth view\", \"passthrough\", \"gamepad mode\"."

## The Voice Commands list: [[title, [[say, what it does]]]]. In English,
## every hand-written command and the menu rule; in another language, what
## its pack holds, with the menu rule shown on the menu's own names.
static func voice_list_sections(pack: Dictionary) -> Array:
	if pack.is_empty():
		var sections: Array = []
		for g in VoiceCommands.GROUPS:
			var rows: Array = []
			for e in g[1]:
				rows.append([e[2], e[3]])
			sections.append([g[0], rows])
		sections.append(["Any other menu button", VoiceMenu.HELP])
		sections.append(["While typing", VoiceCommands.TYPING_HELP])
		return sections
	var help: Array = pack["help"]
	var off := String(pack["off"][0]) if not pack["off"].is_empty() else "off"
	var next := String(pack["next"][0]) if not pack["next"].is_empty() else "next"
	return VoicePacks.list_sections(pack, [
		["%s %s" % [Localization.t("Bezel").to_lower(), off], help[0]],
		["%s %s" % [next, Localization.t("Codec").to_lower()], help[1]],
		[Localization.t("Reconnect Stream").to_lower(), help[2]],
	])

static func _voice_label(text: String, size: int, color: Color, width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0.0:
		l.custom_minimum_size = Vector2(width, 0)
	return l

## The Voice Commands list is two pairs of columns side by side: a command
## and what it does, twice. Each cell keeps to its width and wraps; without
## that a long line would widen its whole column and push the right-hand one
## off the page. Four cells and three
## gaps of 18 come to 1314 of the page's 1352.
const VOICE_LIST_COMMAND_WIDTH := 270.0
const VOICE_LIST_NOTE_WIDTH := 360.0

static func _voice_cell(text: String, size: int, color: Color, width: float) -> Label:
	var cell := _voice_label(text, size, color, width)
	cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return cell

func _build_voice_list(content: Control) -> void:
	var row := content.find_child("SettingsVoiceRow", false, false)
	_voice_list = VBoxContainer.new()
	_voice_list.name = "VoiceCommandsList"
	_voice_list.add_theme_constant_override("separation", 6)
	_voice_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voice_list.visible = false
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voice_list.add_child(gap)
	var note := _voice_label("", 18, Color(1, 1, 1, 0.75))
	note.name = "VoiceNote"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(1200, 0)
	note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_voice_list.add_child(note)
	_voice_list_language = Localization.current()
	var sections := voice_list_sections(VoicePacks.current())
	for sec in sections:
		_voice_list.add_child(_voice_label(sec[0], 20, Color(0.55, 0.78, 1.0, 1.0)))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 4)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for r in sec[1]:
			grid.add_child(_voice_cell("\"%s\"" % r[0], 17, Color(1, 1, 1, 0.95), VOICE_LIST_COMMAND_WIDTH))
			grid.add_child(_voice_cell(r[1], 16, Color(1, 1, 1, 0.55), VOICE_LIST_NOTE_WIDTH))
		_voice_list.add_child(grid)
	content.add_child(_voice_list)
	if row:
		content.move_child(_voice_list, row.get_index() + 1)

func _reveal_licences():
	if _settings_scroll and _licences:
		_settings_scroll.ensure_control_visible(_licences.get_child(1))

func _build_licences(content: Control) -> void:
	var about_row := content.find_child("SettingsAboutRow", false, false)
	_licences = VBoxContainer.new()
	_licences.name = "Licences"
	_licences.add_theme_constant_override("separation", 8)
	_licences.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_licences.visible = false
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_licences.add_child(gap)
	var grid := GridContainer.new()
	grid.name = "LicenceGrid"
	# Three across: the longest names make buttons up to about 400 px, and
	# four of those were wider than the page (the fourth column was cut off
	# and the whole page shifted right).
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_licences.add_child(grid)
	var names := Licences.names(main.device_is_steam_frame)
	for i in names.size():
		var button := make_action_btn(names[i])
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size = Vector2(230, 56)
		grid.add_child(button)
		_make_scroll_friendly(button)
		var entry_index: int = i
		button.pressed.connect(_on_scroll_friendly_pressed.bind(func(): _show_licence(entry_index)))

	var nav := HBoxContainer.new()
	nav.name = "LicencePager"
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 12)
	nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.visible = false
	for step in [-1, 1]:
		var button := make_action_btn("<" if step < 0 else ">")
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size = Vector2(120, 56)
		_make_scroll_friendly(button)
		var direction: int = step
		button.pressed.connect(_on_scroll_friendly_pressed.bind(func(): _turn_licence_page(direction)))
		nav.add_child(button)
	var page_label := Label.new()
	page_label.name = "Page"
	page_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	page_label.add_theme_font_size_override("font_size", 20)
	page_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	page_label.custom_minimum_size = Vector2(360, 0)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(page_label)
	nav.move_child(page_label, 1)
	_licences.add_child(nav)

	# One Label per line, so _cull_settings_page() hides the text line by line.
	var text := VBoxContainer.new()
	text.name = "LicenceText"
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in LICENCE_PAGE_LINES:
		var label := Label.new()
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		label.custom_minimum_size = Vector2(0, 24)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.visible = false
		text.add_child(label)
	_licences.add_child(text)
	content.add_child(_licences)
	if about_row:
		content.move_child(_licences, about_row.get_index() + 1)

func _show_licence(index: int) -> void:
	_licence_index = index
	_licence_lines = Licences.lines(index, main.device_is_steam_frame)
	_licence_page = 0
	var grid := _licences.get_node("LicenceGrid")
	for i in grid.get_child_count():
		grid.get_child(i).add_theme_color_override("font_color",
			Color(0.35, 0.65, 1.0, 1.0) if i == index else Color(1, 1, 1, 0.85))
	_render_licence_page()
	_settings_scroll.ensure_control_visible.call_deferred(_licences.get_node("LicencePager"))

func _turn_licence_page(step: int) -> void:
	var pages := ceili(_licence_lines.size() / float(LICENCE_PAGE_LINES))
	_licence_page = clampi(_licence_page + step, 0, maxi(pages - 1, 0))
	_render_licence_page()
	_settings_scroll.ensure_control_visible.call_deferred(_licences.get_node("LicencePager"))

func _render_licence_page() -> void:
	var pages := maxi(ceili(_licence_lines.size() / float(LICENCE_PAGE_LINES)), 1)
	var nav := _licences.get_node("LicencePager")
	nav.visible = true
	nav.get_node("Page").text = "%s  %d / %d" % [Licences.names(main.device_is_steam_frame)[_licence_index], _licence_page + 1, pages]
	nav.get_child(0).disabled = _licence_page == 0
	nav.get_child(2).disabled = _licence_page >= pages - 1
	var text := _licences.get_node("LicenceText")
	var first := _licence_page * LICENCE_PAGE_LINES
	for i in LICENCE_PAGE_LINES:
		var label: Label = text.get_child(i)
		var line := first + i
		label.visible = line < _licence_lines.size()
		label.text = _licence_lines[line] if label.visible else ""
	_cull_settings_page.call_deferred()

func _reveal_language_grid():
	if _settings_scroll and _language_grid:
		_settings_scroll.ensure_control_visible(_language_grid)

func _build_language_grid(content: Control) -> void:
	var general_row := content.find_child("SettingsGeneralRow", false, false)
	if general_row == null:
		return
	var holder := VBoxContainer.new()
	holder.name = "LanguageGridHolder"
	holder.add_theme_constant_override("separation", 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = false
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(gap)
	_language_grid = GridContainer.new()
	_language_grid.name = "LanguageGrid"
	_language_grid.columns = 4
	_language_grid.add_theme_constant_override("h_separation", 12)
	_language_grid.add_theme_constant_override("v_separation", 8)
	_language_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_language_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_language_grid)
	content.add_child(holder)
	content.move_child(holder, general_row.get_index() + 1)
	for language in Localization.LANGUAGES:
		var button := make_action_btn(language["name"])
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.custom_minimum_size = Vector2(230, 56)
		button.set_meta(&"language_code", language["code"])
		_language_grid.add_child(button)
		_make_scroll_friendly(button)
		var code: String = language["code"]
		button.pressed.connect(_on_scroll_friendly_pressed.bind(func():
			holder.visible = false
			main.settings_controller.set_language(code)))

## Re-applies the current language to text composed at runtime. Plain Labels
## and Buttons hold their English key and translate themselves.
func retranslate():
	# An open Voice Commands list is made again in the new language, still open.
	if _voice_list and _voice_list.visible and _voice_list_language != Localization.current():
		var scroll_at := _settings_scroll.scroll_vertical
		_voice_list.get_parent().remove_child(_voice_list)
		_voice_list.queue_free()
		_voice_list = null
		_build_voice_list(_settings_scroll.get_child(0))
		_voice_list.visible = true
		refresh_voice_commands()
		_settings_scroll.set_deferred("scroll_vertical", scroll_at)
		_cull_settings_page.call_deferred()
	var buttons := []
	_collect_option_buttons(main.get_node("%UIRoot"), buttons)
	for button in buttons:
		_compose_option_text(button)
	# Names so long in these languages that on one line they made the whole
	# menu wider than its picture.
	for long_name in [[main._ui_ctrl_models_btn, ["ru", "uk"]], [main._ui_ctrl_mode_btn, ["ru"]], [main._ui_3d_depth_view_btn, ["pt_BR"]]]:
		if long_name[0]:
			long_name[0].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if Localization.current() in long_name[1] else TextServer.AUTOWRAP_OFF
	update_language_btn()
	if _tooltip_visible_target != null and is_instance_valid(_tooltip_visible_target):
		_show_tooltip(_tooltip_visible_target)

func _collect_option_buttons(node: Node, result: Array) -> void:
	if node is Button and node.has_meta(OPTION_LABEL_META):
		result.append(node)
	for child in node.get_children():
		_collect_option_buttons(child, result)

func update_ambient_btn_state():
	var supported = main.comp != null and main.comp.ambient_supported()
	update_option_btn(main._ui_ambient_btn, main.ambient_mode_labels[clampi(main.settings.ambient_mode, 0, main.ambient_mode_labels.size() - 1)])
	update_option_btn(main._ui_ambient_color_btn, main.ambient_color_labels[clampi(main.settings.ambient_color, 0, main.ambient_color_labels.size() - 1)])

	if main._ui_ambient_btn:
		main._ui_ambient_btn.disabled = not supported
		main._ui_ambient_btn.modulate.a = 1.0 if supported else 0.3
	var tuning_disabled = not supported or main.settings.ambient_mode == 0
	# Static uses the selected colour; Slow/Live derive their colour from the
	# rendered screen edges, so allowing this control there would be misleading.
	var color_disabled = not supported or main.settings.ambient_mode != 1
	if main._ui_ambient_color_btn:
		main._ui_ambient_color_btn.disabled = color_disabled
		main._ui_ambient_color_btn.modulate.a = 0.3 if color_disabled else 1.0

## Steam Frame, Screens tab: shown while the PC's host gives Nightfall no list
## of monitors to choose from (Sunshine and most others).
const SCREENS_HOST_NOTICE := "Using additional screens requires Meteor's built-in streaming host.\nPlease connect to the appropriate host."
var _screens_host_notice: Label = null

func _build_screen_sources(parent: VBoxContainer) -> void:
	_screen_source_status = Label.new()
	_screen_source_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_source_status.add_theme_font_size_override("font_size", 28)
	_screen_source_status.custom_minimum_size.y = 50
	_screen_source_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	row.add_child(_screen_source_status)
	_open_browser_btn = make_action_btn("Open Browser")
	_set_button_tooltip(_open_browser_btn, "Open a browser on the primary screen without a PC.")
	_open_browser_btn.button_down.connect(func():
		main.screen_sources.choose_source(ScreenContentTab.BROWSER)
		update_screen_sources())
	row.add_child(_open_browser_btn)
	_close_browser_btn = make_action_btn("Close Browser")
	_set_button_tooltip(_close_browser_btn, "Close the browser tab and return to the welcome screen.")
	_close_browser_btn.button_down.connect(func():
		main.screen_sources.choose_source(ScreenContentTab.STREAM)
		update_screen_sources())
	row.add_child(_close_browser_btn)
	_browser_resolution_btn = make_option_btn("Browser Res", "1080p")
	_set_button_tooltip(_browser_resolution_btn, "Browser rendering resolution: 1080p for performance, 1440p for sharper detail. Close the browser before changing this setting; it applies when reopened. Video services choose their own streaming resolution.")
	_browser_resolution_btn.button_down.connect(func():
		if main.browser_prototype.active or main.browser_prototype.closing:
			return
		main.settings.browser_resolution = (main.settings.browser_resolution + 1) % 2
		main.state_manager.save_state()
		update_screen_sources())
	row.add_child(_browser_resolution_btn)
	# Steam Frame: no in-headset browser, so this row (what Screen 1 shows,
	# and the browser's buttons) has nothing to offer. In its place: why the
	# controls below are greyed out when the PC's host can't do this.
	row.visible = not MenuSchema._IS_FRAME
	if MenuSchema._IS_FRAME:
		_screens_host_notice = Label.new()
		_screens_host_notice.name = "ScreensHostNotice"
		_screens_host_notice.text = SCREENS_HOST_NOTICE
		_screens_host_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_screens_host_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_screens_host_notice.add_theme_font_size_override("font_size", 24)
		# The colour the menu's other notices use (AI 3D's), so it reads as one.
		_screens_host_notice.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
		_screens_host_notice.custom_minimum_size = Vector2(1300, 70)
		_screens_host_notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_screens_host_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screens_host_notice.visible = false
		parent.add_child(_screens_host_notice)
	update_screen_sources()

func update_screen_sources() -> void:
	# Browsers use the same layout/preset slots as captured monitors.
	if main.screen_sources != null:
		main.settings_controller._clear_staged_preset_if_mismatched()
		update_monitor_tab()
	if _open_browser_btn == null or main.screen_sources == null:
		return
	var browser_active: bool = main.browser_prototype != null and main.browser_prototype.active
	_open_browser_btn.disabled = browser_active or not main.screen_sources.can_open_browser()
	_close_browser_btn.disabled = not browser_active
	if _browser_resolution_btn:
		update_option_btn(_browser_resolution_btn, "1440p" if main.settings.browser_resolution == 1 else "1080p")
		_browser_resolution_btn.disabled = browser_active or main.browser_prototype.closing
	var source := "Browser" if browser_active else ("PC Stream" if main.is_streaming else "Welcome")
	_screen_source_status.text = Localization.t("Screen 1: %s") % Localization.t(source)

func update_monitor_tab():
	if not main._ui_apply_preset_btn:
		return
	update_option_btn(main._ui_monitors_btn, "%d" % main._staged_physical_count)
	update_option_btn(main._ui_virtual_monitors_btn, "%d" % main._staged_virtual_count)
	if _browser_screens_btn:
		update_option_btn(_browser_screens_btn, "%d" % main.settings_controller.browser_screen_count())
	update_option_btn(main._ui_grid_mode_btn, "On" if main.settings.grid_mode_enabled else "Off")
	_refresh_preset_row()
	var selected = main._staged_preset_id != &""
	var selected_preset = MonitorPresets.find_preset(String(main._staged_preset_id)) if selected else {}
	# Multi-monitor capture/selection is Polaris-only (see
	# SettingsController.detect_polaris_host()) - every other host (Sunshine,
	# etc.) has no manifest to pick real monitors from, so none of this tab's
	# controls do anything meaningful for it. Grey the whole tab out rather
	# than let it look interactive and silently no-op (or restart the stream
	# for a change that can never actually take effect). Revisit once/if
	# non-Polaris multi-monitor selection is supported.
	var polaris = main.settings.host.is_polaris_host
	var vdd = main.settings.host.virtual_display_installed
	if _screens_host_notice and _screens_host_notice.visible == polaris:
		_screens_host_notice.visible = not polaris
		main._log("[SCREENS] the host %s; the note about the built-in host is %s" % [
			"offers its monitors" if polaris else "offers no monitors to choose from", "hidden" if polaris else "shown"])
	main._ui_monitors_btn.disabled = not polaris
	main._ui_virtual_monitors_btn.disabled = not polaris or not vdd
	main._ui_apply_preset_btn.disabled = not polaris
	main._ui_save_preset_btn.disabled = not polaris
	main._ui_grid_mode_btn.disabled = not polaris
	main._ui_remove_preset_btn.disabled = not polaris or not selected or selected_preset.get("built_in", true)
	for card in _preset_row.get_children():
		if card is Button:
			card.disabled = not polaris

func _cycle_monitors_btn():
	var real_total = maxi(1, mini(main.settings_controller._real_monitor_count(), main.settings_controller.monitor_screen_capacity()))
	var n = main._staged_physical_count + 1
	if n > real_total:
		n = main.settings_controller.min_physical_count()
	main.settings_controller.stage_monitor_count(n)
	update_monitor_tab()

func _cycle_virtual_btn():
	# The client allows up to 4 in total, but never more than the host reports it can make.
	var host_max: int = main.settings.host.virtual_display_max_count
	var max_virtual = maxi(0, mini(host_max, main.settings_controller.monitor_screen_capacity() - main._staged_physical_count))
	var n = main._staged_virtual_count + 1
	if n > max_virtual:
		n = 0
	main.settings_controller.stage_virtual_count(n)
	update_monitor_tab()

func _on_apply_preset_pressed():
	main.settings_controller.apply_staged_monitor_config()
	update_monitor_tab()

func _on_save_preset_pressed():
	main.settings_controller.save_current_as_preset()
	update_monitor_tab()
	_refresh_preset_row(true)

func _on_remove_preset_pressed():
	main.settings_controller.remove_selected_preset()
	update_monitor_tab()

# Rebuilds Row 2 with one card per preset whose screen_count matches what's
# currently staged (Row 1) - a screen-count mismatch between a picked preset
# and the staged Monitors/Virtual total can then never happen through the UI,
# which is what lets apply_staged_monitor_config() apply a preset's positions
# directly without needing to reconcile a mismatch at Apply time.
## What the cards were last built for. Opening the menu refreshes this tab,
## and rebuilding every card (and then gathering every button in the menu for
## the pointer) each time would cost a frame, so it is done only on a change.
var _preset_row_key := ""

func _refresh_preset_row(even_if_unchanged: bool = false):
	if not _preset_row:
		return
	var key := "%d|%s|%d|%s" % [main.settings_controller.staged_total(), String(main._staged_preset_id),
		MonitorPresets.all_presets().size(), TranslationServer.get_locale()]
	if key == _preset_row_key and not even_if_unchanged:
		return
	_preset_row_key = key
	for c in _preset_row.get_children():
		_preset_row.remove_child(c)
		c.queue_free()
	var total = main.settings_controller.staged_total()
	for preset in MonitorPresets.all_presets():
		if preset.get("screen_count", -1) != total:
			continue
		var is_selected = preset.get("id", "") == String(main._staged_preset_id)
		_preset_row.add_child(_build_preset_card(preset, is_selected))
	refresh_ui_buttons()

# Presets have no display name (per spec, identified purely by their layout
# picture) - each card is just a small grid diagram: one block per screen,
# light blue for primary (matching the primary grab bar color), dim white for
# secondaries.
func _build_preset_card(preset: Dictionary, is_selected: bool) -> Button:
	var card = Button.new()
	_set_button_tooltip(card, "Choose this layout, then press Apply.")
	card.focus_mode = Control.FOCUS_NONE
	card.text = ""
	card.custom_minimum_size = PRESET_CARD_SIZE
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.16) if is_selected else Color(1, 1, 1, 0.04)
	style.set_corner_radius_all(10)
	if is_selected:
		style.set_border_width_all(2)
		style.border_color = PRESET_PRIMARY_COLOR
	card.add_theme_stylebox_override("normal", style)
	var hover = style.duplicate()
	hover.bg_color = Color(1, 1, 1, 0.22)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)

	var diagram = Control.new()
	diagram.custom_minimum_size = PRESET_DIAGRAM_SIZE
	diagram.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	diagram.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	diagram.position = (PRESET_CARD_SIZE - PRESET_DIAGRAM_SIZE) * 0.5
	_draw_preset_blocks(diagram, preset)
	card.add_child(diagram)

	var id = preset.get("id", "")
	card.set_meta(&"preset_id", id)
	card.button_down.connect(func():
		main.settings_controller.select_monitor_preset(StringName(id))
		# The whole tab, so Remove lights up for a picked saved layout
		# (it used to wait for Apply).
		update_monitor_tab()
	)
	return card

func _draw_preset_blocks(diagram: Control, preset: Dictionary):
	var cols = float(MonitorGrid.COLS)
	var rows = float(MonitorGrid.ROWS)
	var span = float(MonitorGrid.SPAN)
	var size = PRESET_DIAGRAM_SIZE
	var margin = 1.5
	for entry in preset.get("screens", []):
		var is_grid = entry.get("grid_mode", true)
		var gx = 3
		var gy = 1
		if is_grid and entry.get("grid_pos") != null:
			var gp: Array = entry["grid_pos"]
			gx = gp[0]
			gy = gp[1]
		# Free-mode entries have no grid cell - approximated at the grid
		# center purely for the picker's diagram (dimmed to signal it's not
		# exact); this never affects actual placement.
		var rect = ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var x0 = (gx / cols) * size.x
		var y0 = (gy / rows) * size.y
		var w = (span / cols) * size.x
		var h = (span / rows) * size.y
		rect.position = Vector2(x0 + margin, y0 + margin)
		rect.size = Vector2(w - margin * 2, h - margin * 2)
		rect.color = PRESET_PRIMARY_COLOR if entry.get("is_primary", false) else PRESET_SECONDARY_COLOR
		if not is_grid:
			rect.color.a *= 0.5
		diagram.add_child(rect)

## The gear opens Advanced Settings; pressed again, it returns to the tab that
## was open before.
func toggle_settings_page():
	_toggle_page(SETTINGS_TAB)

## Steam Frame: the signal icon opens the Connection page the same way.
func toggle_connection_page():
	_toggle_page(CONNECTION_PAGE)

## Steam Frame: the heat icon opens the Headset page the same way.
func toggle_headset_page():
	_toggle_page(HEADSET_PAGE)

## Advanced Settings > Heat Icon changed (or the settings loaded).
func apply_heat_icon() -> void:
	if _headset == null:
		return
	_headset.apply_style()
	_headset.button.visible = _current_tab != PCVR_PAGE and _headset.shown()
	_headset.apply_battery_style()
	if _headset.battery_button:
		_headset.battery_button.visible = _current_tab != PCVR_PAGE and _headset.battery_style() != 0

func _toggle_page(page: int) -> void:
	if _current_tab == page:
		switch_tab(_tab_before_settings)
		return
	# From one of these pages to the other: the tab to go back to stays.
	if _current_tab not in [SETTINGS_TAB, CONNECTION_PAGE, HEADSET_PAGE, COLOR_PAGE]:
		_tab_before_settings = _current_tab
	switch_tab(page)

## Advanced > Colors > Cursor, Beam, Controllers or Glow.
func open_color_page(kind: String) -> void:
	if _color_page == null:
		return
	_scroll_before_color = _settings_scroll.scroll_vertical if _settings_scroll else 0
	_color_page.open(kind)
	switch_tab(COLOR_PAGE)

## Back to Advanced Settings, where you were on it.
func close_color_page() -> void:
	switch_tab(SETTINGS_TAB)
	if _settings_scroll:
		_settings_scroll.set_deferred("scroll_vertical", _scroll_before_color)
		_cull_settings_page.call_deferred()

## A key of Nightfall's keyboard while the picker's hex code is being typed.
func color_page_takes(key_code: int) -> bool:
	return _color_page != null and _color_page.take_key(key_code)

## A colour's button: its code, and the colour along the bottom.
func set_color_btn(btn: Button, text: String, c: Color, no_color: bool) -> void:
	if btn == null:
		return
	update_option_btn(btn, text)
	var strip := btn.get_node_or_null("ColorStrip") as ColorRect
	if strip == null:
		strip = ColorRect.new()
		strip.name = "ColorStrip"
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(strip)
		strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		strip.offset_left = SLIDER_MARGIN
		strip.offset_right = -SLIDER_MARGIN
		strip.offset_top = -26
		strip.offset_bottom = -12
	strip.visible = not no_color
	strip.color = c

## The Buttons tab's "Connection Page": the menu, open at that page.
func open_connection_page() -> void:
	if _connection == null:
		return
	if not main.ui_visible:
		main._toggle_ui()
	if _current_tab != CONNECTION_PAGE:
		_toggle_page(CONNECTION_PAGE)

func process_connection(delta: float) -> void:
	if _connection:
		_connection.process(delta)
	if _headset:
		_headset.process(delta)

func update_ui():
	main.get_node("%Crosshair").visible = (not main.is_xr_active and not main.mouse_captured_by_stream)
	main.get_node("%Laser").visible = main.is_xr_active
	refresh_pcvr_menu()

func pcvr_settings_available() -> bool:
	# Steam Frame: the headset's part of PC VR is not in this build (it
	# is Android's), so the PCVR link beside the settings toggle led nowhere.
	if main.get("device_is_steam_frame") == true:
		return false
	return main.pcvr_handover.state == main.pcvr_handover.State.ACTIVE or (main.get("welcome_screen") != null and main.welcome_screen.xr_settings_available())

func process_pcvr_menu(delta: float) -> void:
	_pcvr_refresh_elapsed += delta
	if _pcvr_refresh_elapsed < 0.25: return
	_pcvr_refresh_elapsed = 0.0
	refresh_pcvr_menu()

func refresh_pcvr_menu() -> void:
	if not is_instance_valid(_pcvr_link): return
	if _pcvr_resolution_range_btn:
		update_option_btn(_pcvr_resolution_range_btn, "On" if _pcvr_video.extended_resolution_range else "Off")
	if main.get("settings_controller") != null:
		main.settings_controller.refresh_pcvr_timing_ui()
	var active: bool = main.pcvr_handover.state == main.pcvr_handover.State.ACTIVE
	if not pcvr_settings_available() and _current_tab == PCVR_PAGE:
		switch_tab(_desktop_tab_before_pcvr)
	_pcvr_link.visible = pcvr_settings_available() or _current_tab == PCVR_PAGE
	_pcvr_link.text = "Desktop" if _current_tab == PCVR_PAGE else "PCVR"
	var link_color := Color(0.35, 1.0, 0.5) if active else Color(1, 1, 1, 0.6)
	if not _pcvr_link.has_theme_color_override("font_color") or _pcvr_link.get_theme_color("font_color") != link_color:
		_pcvr_link.add_theme_color_override("font_color", link_color)
	if _pcvr_exit_btn: _pcvr_exit_btn.visible = active
	if _current_tab == PCVR_PAGE and is_instance_valid(_pcvr_info):
		var backend = main.pcvr_test.backend
		var status: Dictionary = backend.get_test_status() if backend else {}
		_pcvr_info.text = "Resolution: next session • Bitrate / foveation / filters: live" if active else "Ready for XR • Preferences apply to your next session."
		var xr_control = main.welcome_screen.get_xr_control()
		if not active and xr_control.state not in ["watching", "prepared"]:
			_pcvr_info.text = "PCVR setup • Connect and approve this headset in Meteor on your PC."
		if _pcvr_resolution_btn:
			var recommended := PCVRVideoSettings.reference_eye_dimensions(backend, main.get("stream_backend"))
			var max_frame: Vector2i = xr_control.encoder_max_frame() if xr_control.has_method("encoder_max_frame") else Vector2i.ZERO
			var size := _pcvr_video.effective_eye_dimensions(512, recommended, max_frame)
			var label := "%d%%" % _pcvr_video.resolution_percent if _pcvr_video.resolution_percent > 0 else "Custom"
			var running := Vector2i(int(status.get("projection_eye_size", 0)), int(status.get("projection_eye_height", status.get("projection_eye_size", 0))))
			if active and running.x > 0 and running.y > 0 and size != running:
				label += " (restart)"
				_pcvr_info.text += "\nNext session: %d × %d / eye (restart required)" % [size.x, size.y]
			update_option_btn(_pcvr_resolution_btn, label)
			if not active and recommended.x > 0: _pcvr_info.text += "\nNext session: %d × %d / eye" % [size.x, size.y]
		if _pcvr_foveation_btn:
			var foveation_supported: bool = main.welcome_screen.xr_foveation_available()
			update_option_btn(_pcvr_foveation_btn, "On" if _pcvr_video.foveated_encoding and foveation_supported else "Off")
			_pcvr_foveation_btn.disabled = not foveation_supported
			_set_button_tooltip(_pcvr_foveation_btn, "Fixed-centre encoding preserves centre quality and compresses the edges more. Not eye-tracked. Applies live. Default Off." if foveation_supported else "Foveated encoding is unavailable with this host encoder. Your preference is retained for supported encoders.")
			var encoder_caps: Dictionary = main.welcome_screen.xr_encoder_capabilities()
			if active and not foveation_supported:
				_pcvr_info.text = _pcvr_info.text.replace("Bitrate / foveation / filters: live", "Filters: live • Foveated encoding: unavailable")
				if encoder_caps.get("live_bitrate", true) == false: _pcvr_info.text += " • Bitrate: next session"
		if _pcvr_bitrate_btn:
			update_option_btn(_pcvr_bitrate_btn, "%d Mbps" % _pcvr_video.bitrate_mbps if _pcvr_video.bitrate_mbps else "Auto")
		if _pcvr_status:
			if active:
				_pcvr_telemetry.sample(status, Time.get_ticks_msec())
				_pcvr_status.text = _pcvr_telemetry.describe(status, main.display_refresh_rate, Engine.get_frames_per_second())
				if main.get("welcome_screen") != null:
					var bitrate_text: String = main.welcome_screen.xr_bitrate_message()
					if not bitrate_text.is_empty(): _pcvr_status.text += "\n" + bitrate_text
			else:
				_pcvr_telemetry = PCVRTelemetry.new()
				_pcvr_status.text = "No XR session running"
				if not xr_control.message.is_empty(): _pcvr_status.text = xr_control.message
		var supported := bool(status.get("pcvr_post_processing_supported", false))
		for button in [_pcvr_sharpen_btn, _pcvr_sampling_btn]:
			if button: button.disabled = not supported
		if _pcvr_sharpen_btn: update_option_btn(_pcvr_sharpen_btn, ["Off", "Normal", "Quality"][_pcvr_video.sharpen] if supported else "Unavailable")
		if _pcvr_sampling_btn: update_option_btn(_pcvr_sampling_btn, ["Off", "Normal", "Quality"][_pcvr_video.sampling] if supported else "Unavailable")
		if backend and backend.has_method("set_pcvr_post_processing"):
			backend.set_pcvr_post_processing(_pcvr_video.sharpen, _pcvr_video.sampling)

func _cycle_pcvr_post(sharpen: bool) -> void:
	var pending := PCVRVideoSettings.new(main.get("device_is_quest3") == true)
	pending.load_from()
	if sharpen: pending.sharpen = (pending.sharpen + 1) % 3
	else: pending.sampling = (pending.sampling + 1) % 3
	if pending.save_to() != OK:
		main._log("[PCVR] Could not save post-processing preferences")
		return
	_pcvr_video = pending
	refresh_pcvr_menu()

static func square_toolbar_button(button: Button) -> void:
	button.size_flags_vertical = Control.SIZE_FILL
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style = button.get_theme_stylebox(state)
		if style is StyleBoxFlat:
			style = style.duplicate()
			style.set_corner_radius_all(0)
			button.add_theme_stylebox_override(state, style)

func _cycle_pcvr_video(resolution: bool) -> void:
	var pending := PCVRVideoSettings.new(main.get("device_is_quest3") == true)
	pending.load_from()
	if resolution:
		pending.cycle_resolution()
	else:
		pending.cycle_bitrate()
	if pending.save_to() != OK:
		main._log("[PCVR] Could not save video preferences")
		return
	_pcvr_video = pending
	if resolution and main.pcvr_handover.state == main.pcvr_handover.State.ACTIVE:
		var running: Dictionary = main.pcvr_test.backend.get_test_status()
		main._log("[PCVR] Resolution %d%% saved for next XR session; active %dx%d unchanged" % [pending.resolution_percent, int(running.get("projection_eye_size", 0)), int(running.get("projection_eye_height", running.get("projection_eye_size", 0)))])
	if not resolution and main.pcvr_handover.state == main.pcvr_handover.State.ACTIVE:
		if not main.welcome_screen.update_xr_bitrate(pending.bitrate_mbps):
			main._log("[PCVR] Live bitrate unavailable; preference saved for next session")
	refresh_pcvr_menu()

func toggle_pcvr_resolution_range() -> void:
	var pending := PCVRVideoSettings.new(main.get("device_is_quest3") == true)
	pending.load_from()
	pending.extended_resolution_range = not pending.extended_resolution_range
	if pending.save_to() != OK:
		main._log("[PCVR] Could not save resolution range")
		return
	_pcvr_video = pending
	refresh_pcvr_menu()

func toggle_pcvr_foveation() -> void:
	if not main.welcome_screen.xr_foveation_available(): return
	var pending := PCVRVideoSettings.new(main.get("device_is_quest3") == true)
	pending.load_from()
	pending.foveated_encoding = not pending.foveated_encoding
	if pending.save_to() != OK:
		main._log("[PCVR] Could not save foveated encoding")
		return
	_pcvr_video = pending
	if main.pcvr_handover.state == main.pcvr_handover.State.ACTIVE:
		if not main.welcome_screen.update_xr_foveation(pending.foveated_encoding):
			main._log("[PCVR] Live foveation unavailable; saved for next session")
	refresh_pcvr_menu()

func toggle_pcvr_page() -> void:
	if _current_tab != PCVR_PAGE and not pcvr_settings_available(): return
	if _current_tab == PCVR_PAGE:
		switch_tab(_desktop_tab_before_pcvr)
	else:
		_desktop_tab_before_pcvr = _current_tab
		switch_tab(PCVR_PAGE)
	refresh_pcvr_menu()

func is_pcvr_page_open() -> bool:
	return _current_tab == PCVR_PAGE

func open_pcvr_page() -> void:
	_vr_library_open = false
	if _vr_library: _vr_library.visible = false
	if _current_tab != PCVR_PAGE:
		_desktop_tab_before_pcvr = _current_tab
	switch_tab(PCVR_PAGE)
	refresh_pcvr_menu()

func open_vr_apps() -> void:
	if not pcvr_settings_available(): return
	if main.pcvr_handover.state == main.pcvr_handover.State.ACTIVE:
		main.pcvr_handover.open_pcvr_menu()
	else:
		open_pcvr_page()
		if not main.ui_visible: main._toggle_ui()
	_vr_library_open = true
	_pcvr_page.visible = false
	_vr_library.visible = true
	_vr_library.open_library()

func close_vr_apps() -> void:
	_vr_library_open = false
	if _vr_library: _vr_library.visible = false
	_pcvr_page.visible = _current_tab == PCVR_PAGE

func switch_tab(tab: int):
	clear_tooltip()
	_current_tab = tab
	_tab_display.visible = (tab == 0)
	_tab_stream.visible = (tab == 1)
	if _tab_control: _tab_control.visible = (tab == 2)
	if _tab_buttons: _tab_buttons.visible = (tab == BUTTONS_TAB)
	if _tab_monitors: _tab_monitors.visible = (tab == 5)
	if _tab_ai3d: _tab_ai3d.visible = (tab == 3)
	if _tab_picture: _tab_picture.visible = (tab == 4)
	if _tab_settings: _tab_settings.visible = (tab == SETTINGS_TAB)
	if tab != PCVR_PAGE: _vr_library_open = false
	if _vr_library: _vr_library.visible = tab == PCVR_PAGE and _vr_library_open
	if _pcvr_page: _pcvr_page.visible = (tab == PCVR_PAGE and not _vr_library_open)
	if _connection:
		_connection.set_active(tab == CONNECTION_PAGE)
		_connection.button.visible = tab != PCVR_PAGE
	if _headset:
		_headset.set_active(tab == HEADSET_PAGE)
		_headset.button.visible = tab != PCVR_PAGE and _headset.shown()
	if _color_page:
		_color_page.set_active(tab == COLOR_PAGE)
	if _settings_gear_btn: _settings_gear_btn.visible = tab != PCVR_PAGE
	if main._ui_exit_btn: main._ui_exit_btn.visible = tab != PCVR_PAGE
	if main._ui_disconnect_btn: main._ui_disconnect_btn.visible = main.is_streaming and tab != PCVR_PAGE
	var tab_active_style = StyleBoxFlat.new()
	tab_active_style.bg_color = Color(1, 1, 1, 0.12)
	tab_active_style.set_corner_radius_all(16)
	tab_active_style.set_content_margin_all(12)
	var tab_inactive_style = StyleBoxFlat.new()
	tab_inactive_style.bg_color = Color(1, 1, 1, 0.04)
	tab_inactive_style.set_corner_radius_all(16)
	tab_inactive_style.set_content_margin_all(12)
	_tab_btn_display.add_theme_stylebox_override("normal", tab_active_style if tab == 0 else tab_inactive_style)
	_tab_btn_display.add_theme_stylebox_override("hover", tab_active_style)
	_tab_btn_stream.add_theme_stylebox_override("normal", tab_active_style if tab == 1 else tab_inactive_style)
	_tab_btn_stream.add_theme_stylebox_override("hover", tab_active_style)
	if _tab_btn_control:
		_tab_btn_control.add_theme_stylebox_override("normal", tab_active_style if tab == 2 else tab_inactive_style)
		_tab_btn_control.add_theme_stylebox_override("hover", tab_active_style)
		_tab_btn_control.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == 2 else Color(1, 1, 1, 0.5))
	if _tab_btn_buttons:
		_tab_btn_buttons.add_theme_stylebox_override("normal", tab_active_style if tab == BUTTONS_TAB else tab_inactive_style)
		_tab_btn_buttons.add_theme_stylebox_override("hover", tab_active_style)
		_tab_btn_buttons.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == BUTTONS_TAB else Color(1, 1, 1, 0.5))
	if _tab_btn_monitors:
		_tab_btn_monitors.add_theme_stylebox_override("normal", tab_active_style if tab == 5 else tab_inactive_style)
		_tab_btn_monitors.add_theme_stylebox_override("hover", tab_active_style)
		_tab_btn_monitors.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == 5 else Color(1, 1, 1, 0.5))
	if _tab_btn_ai3d:
		_tab_btn_ai3d.add_theme_stylebox_override("normal", tab_active_style if tab == 3 else tab_inactive_style)
		_tab_btn_ai3d.add_theme_stylebox_override("hover", tab_active_style)
		_tab_btn_ai3d.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == 3 else Color(1, 1, 1, 0.5))
	if _tab_btn_picture:
		_tab_btn_picture.add_theme_stylebox_override("normal", tab_active_style if tab == 4 else tab_inactive_style)
		_tab_btn_picture.add_theme_stylebox_override("hover", tab_active_style)
		_tab_btn_picture.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == 4 else Color(1, 1, 1, 0.5))
	# Every state uses the same margins, so pressing or hovering a tab never
	# changes its size (which pushed the whole menu down a little).
	for b in [_tab_btn_display, _tab_btn_stream, _tab_btn_control, _tab_btn_buttons, _tab_btn_monitors, _tab_btn_ai3d, _tab_btn_picture]:
		if b:
			for state in ["pressed", "hover_pressed", "disabled", "focus"]:
				b.add_theme_stylebox_override(state, tab_active_style if state != "disabled" else tab_inactive_style)
	if _settings_gear_btn:
		# The gear stands in for the Settings tab button, so it carries the
		# active-tab highlight instead.
		_settings_gear_btn.add_theme_color_override("icon_normal_color",
			Color(0.35, 0.65, 1.0, 1.0) if tab == SETTINGS_TAB else Color(1, 1, 1, 0.5))
	if tab == SETTINGS_TAB and _settings_scroll:
		_settings_scroll.scroll_vertical = 0
		_cull_settings_page.call_deferred()
		_log_settings_width.call_deferred()
	for node in _settings_hidden_chrome:
		if is_instance_valid(node):
			node.visible = tab not in [SETTINGS_TAB, PCVR_PAGE, CONNECTION_PAGE, HEADSET_PAGE, COLOR_PAGE]
	if _brand_label:
		_brand_label.text = _page_title(tab) if _page_title(tab) != "" else "Nightfall"
		update_brand_label.call_deferred()
	if _bottom_margin:
		_bottom_margin.custom_minimum_size.y = SETTINGS_BOTTOM_MARGIN_PX if tab == SETTINGS_TAB else MENU_BOTTOM_MARGIN_PX
	_tab_btn_display.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == 0 else Color(1, 1, 1, 0.5))
	_tab_btn_stream.add_theme_color_override("font_color", Color(1, 1, 1, 1.0) if tab == 1 else Color(1, 1, 1, 0.5))
	_refresh_status_line()

	refresh_link_tip()
	if tab == 5:
		# What is live, not what was staged in an earlier visit or app run.
		main.settings_controller.sync_staged_from_current_layout()
		update_screen_sources()
		update_monitor_tab()

	var ui_buttons = []
	_collect_buttons(main.get_node("%UIRoot"), ui_buttons)
	main.xr_interaction.populate_ui_buttons(ui_buttons)

func build_ui():
	clear_tooltip()
	main.ui_panel_3d.mesh.size = main._ui_mesh_size + Vector2(0, main.UI_TOOLTIP_STRIP_METERS)
	main.ui_panel_3d.mesh.center_offset = Vector3(0, main.UI_TOOLTIP_STRIP_METERS * 0.5, 0)
	main.ui_viewport.size = main._ui_viewport_size + Vector2i(0, main.UI_TOOLTIP_STRIP_PX)
	var col_shape = main.ui_panel_3d.get_node("Area3D/CollisionShape3D")
	if col_shape and col_shape.shape:
		# Increase the hitbox size by 0.2m on width and height to make clicking much easier
		col_shape.shape.size = Vector3(main._ui_mesh_size.x + 0.20, main._ui_mesh_size.y + 0.20, 0.05)
	var root = main.get_node("%UIRoot")
	root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2(0, main.UI_TOOLTIP_STRIP_PX)
	root.size = main._ui_viewport_size
	for child in root.get_children():
		if child.name != "IPInput" and child.name != "Numpad":
			child.queue_free()
	_build_tooltip_surface()

	main._btn_style = StyleBoxFlat.new()
	main._btn_style.bg_color = Color(1, 1, 1, 0.06)
	main._btn_style.set_corner_radius_all(20)
	main._btn_style.set_content_margin_all(16)

	main._btn_hover = StyleBoxFlat.new()
	main._btn_hover.bg_color = Color(1, 1, 1, 0.12)
	main._btn_hover.set_corner_radius_all(20)
	main._btn_hover.set_content_margin_all(16)

	var panel_bg = StyleBoxFlat.new()
	panel_bg.bg_color = Color(0.06, 0.06, 0.1, 0.92)
	panel_bg.set_corner_radius_all(32)
	panel_bg.set_content_margin_all(0)

	var panel = PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", panel_bg)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)

	var brand = Label.new()
	_brand_label = brand
	brand.name = "Brand"
	brand.text = "Nightfall"
	brand.add_theme_font_size_override("font_size", 30)
	brand.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	brand.anchor_left = 0.0
	brand.anchor_right = 1.0
	brand.anchor_top = 0.0
	brand.anchor_bottom = 0.0
	brand.offset_top = 0.0
	brand.offset_bottom = 30.0
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(brand)

	var vbox = VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 0)
	vbox.size_flags_vertical = Control.SIZE_FILL
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vbox)

	# PanelContainer always stretches each direct child across its full content
	# rectangle. Use one full-size plain Control as the overlay root so the
	# toolbar and Advanced page can have independent, respected bounds inside
	# it instead of both being expanded to the entire menu height.
	var overlay = Control.new()
	overlay.name = "MenuOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(overlay)

	# Reserve the toolbar's place in the VBox, but host the real toolbar as a
	# later sibling of the VBox. Advanced Settings cannot use normal clipping
	# under GLES, so this makes the toolbar a genuine overlay above the entire
	# scrolling subtree for both drawing and GUI hit testing.
	var top_row_space = Control.new()
	top_row_space.name = "TopRowSpace"
	top_row_space.custom_minimum_size = Vector2(0, 60)
	top_row_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_row_space)

	var top_row = HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_row.offset_bottom = 60
	# The removed host label used to contribute a 60px minimum height, which
	# implicitly kept every toolbar button at this height. Preserve that layout
	# explicitly now that the duplicate host text is gone.
	top_row.custom_minimum_size = Vector2(0, 60)
	top_row.add_theme_constant_override("separation", 0)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(top_row)

	main._ui_center_btn = Button.new()
	main._ui_center_btn.text = "\u25C9"
	_set_button_tooltip(main._ui_center_btn, "Puts the main screen straight ahead and level, at the distance set in Screen Distance.\nCloses the menu and keyboard, and forgets where you moved them.")
	main._ui_center_btn.focus_mode = Control.FOCUS_NONE
	main._ui_center_btn.custom_minimum_size = Vector2(60, 36)
	main._ui_center_btn.add_theme_font_size_override("font_size", TOOLBAR_DOT_FONT)
	main._ui_center_btn.add_theme_color_override("font_color", Color(0.5, 0.7, 1.0, 0.6))
	main._ui_center_btn.add_theme_color_override("font_hover_color", Color(0.6, 0.8, 1.0, 1.0))
	var center_style = main._btn_style.duplicate()
	center_style.content_margin_left = 10
	center_style.content_margin_right = 10
	center_style.content_margin_top = 2
	center_style.content_margin_bottom = 2
	center_style.set_corner_radius_all(0)
	center_style.set_corner_radius(CORNER_TOP_LEFT, 32)
	var center_hover = main._btn_hover.duplicate()
	center_hover.content_margin_left = 10
	center_hover.content_margin_right = 10
	center_hover.content_margin_top = 2
	center_hover.content_margin_bottom = 2
	center_hover.bg_color = Color(0.2, 0.5, 0.86, 0.3)
	center_hover.set_corner_radius_all(0)
	center_hover.set_corner_radius(CORNER_TOP_LEFT, 32)
	main._ui_center_btn.add_theme_stylebox_override("normal", center_style)
	main._ui_center_btn.add_theme_stylebox_override("hover", center_hover)
	main._ui_center_btn.add_theme_stylebox_override("pressed", center_hover)
	top_row.add_child(main._ui_center_btn)
	_pcvr_link = make_action_btn("PCVR")
	_pcvr_link.name = "PCVRMenuLink"
	square_toolbar_button(_pcvr_link)
	_pcvr_link.custom_minimum_size = Vector2(110, 36)
	_pcvr_link.add_theme_color_override("font_color", Color(0.35, 1.0, 0.5))
	_pcvr_link.visible = false
	_set_button_tooltip(_pcvr_link, "Switch between PCVR and desktop settings without changing screen visibility.")
	_pcvr_link.pressed.connect(toggle_pcvr_page)
	top_row.add_child(_pcvr_link)

	# Logs and Stats used to sit here; they moved onto the Settings page,
	# which this gear opens in place of a seventh tab button.
	_settings_gear_btn = Button.new()
	_settings_gear_btn.name = "SettingsGear"
	_settings_gear_btn.icon = load("res://src/assets/gear_icon.svg")
	_settings_gear_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_set_button_tooltip(_settings_gear_btn, "Advanced Settings: screen, controllers, performance, voice, connection, language and logs.")
	_settings_gear_btn.focus_mode = Control.FOCUS_NONE
	_settings_gear_btn.custom_minimum_size = Vector2(60, 36)
	_settings_gear_btn.expand_icon = true
	_settings_gear_btn.add_theme_constant_override("icon_max_width", TOOLBAR_ICON)
	_settings_gear_btn.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.5))
	_settings_gear_btn.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 1))
	_settings_gear_btn.add_theme_color_override("icon_pressed_color", Color(1, 1, 1, 1))
	var gear_style = main._btn_style.duplicate()
	gear_style.content_margin_left = 10
	gear_style.content_margin_right = 10
	gear_style.content_margin_top = 2
	gear_style.content_margin_bottom = 2
	gear_style.set_corner_radius_all(0)
	gear_style.set_corner_radius(CORNER_BOTTOM_RIGHT, 32)
	var gear_hover = main._btn_hover.duplicate()
	gear_hover.content_margin_left = 10
	gear_hover.content_margin_right = 10
	gear_hover.content_margin_top = 2
	gear_hover.content_margin_bottom = 2
	gear_hover.set_corner_radius_all(0)
	gear_hover.set_corner_radius(CORNER_BOTTOM_RIGHT, 32)
	_settings_gear_btn.add_theme_stylebox_override("normal", gear_style)
	_settings_gear_btn.add_theme_stylebox_override("hover", gear_hover)
	_settings_gear_btn.add_theme_stylebox_override("pressed", gear_hover)
	if MenuSchema._IS_FRAME:
		# Steam Frame: signal bars beside the gear; they open the Connection page.
		# A thermometer before them opens the Headset page.
		_headset = FrameHeadsetPanel.new(self, main)
		var headset_btn := _headset.build_button()
		_set_button_tooltip(headset_btn, "Headset: temperatures, power and how hard the chips are working.\nIcon: amber while slowing down to cool off, red near a chip's limit.")
		for state in ["normal", "hover", "pressed"]:
			var square_h: StyleBoxFlat = (gear_style if state == "normal" else gear_hover).duplicate()
			square_h.set_corner_radius_all(0)
			headset_btn.add_theme_stylebox_override(state, square_h)
		headset_btn.button_down.connect(toggle_headset_page)
		# The battery icon (Advanced Settings > Battery Icon) before it.
		var battery_btn := _headset.build_battery_button()
		_set_button_tooltip(battery_btn, "Headset battery: its charge (green while charging, amber at 20%, red at 10%).\nOpens the Headset page.")
		for state in ["normal", "hover", "pressed"]:
			var square_b: StyleBoxFlat = (gear_style if state == "normal" else gear_hover).duplicate()
			square_b.set_corner_radius_all(0)
			battery_btn.add_theme_stylebox_override(state, square_b)
		battery_btn.button_down.connect(toggle_headset_page)
		top_row.add_child(battery_btn)
		top_row.add_child(headset_btn)
		_connection = FrameConnectionPanel.new(self, main)
		var connection_btn := _connection.build_button()
		_set_button_tooltip(connection_btn, "Connection: Choose whether Wi-Fi, adapter, or Multi-Link carries the stream.\nProvides information about signal quality, stream performance, and network management.")
		# The gear keeps the group's rounded end; this one is square beside it.
		for state in ["normal", "hover", "pressed"]:
			var square: StyleBoxFlat = (gear_style if state == "normal" else gear_hover).duplicate()
			square.set_corner_radius_all(0)
			connection_btn.add_theme_stylebox_override(state, square)
		connection_btn.button_down.connect(toggle_connection_page)
		top_row.add_child(connection_btn)
	top_row.add_child(_settings_gear_btn)

	var left_spacer = Control.new()
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(left_spacer)

	var right_spacer = Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(right_spacer)

	# Steam Frame: shown only while the stream's sound is muted (Stream >
	# Volume), so nobody sits in silence wondering why. Pressing it unmutes.
	_mute_btn = Button.new()
	_mute_btn.name = "MutedButton"
	_mute_btn.text = "Muted"
	_set_button_tooltip(_mute_btn, "The stream's sound is muted in Nightfall. Press to unmute.")
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.custom_minimum_size = Vector2(110, 36)
	_mute_btn.add_theme_font_size_override("font_size", 22)
	_mute_btn.add_theme_color_override("font_color", MUTED_COLOR)
	_mute_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.6, 0.55, 1.0))
	# While shown it is the left end of the Exit / Disconnect group, so it
	# takes the group's rounded lower-left corner and sits flush against Exit
	# (see _shape_exit_corner()).
	var mute_style = main._btn_style.duplicate()
	mute_style.content_margin_left = 14
	mute_style.content_margin_right = 12
	mute_style.content_margin_top = 2
	mute_style.content_margin_bottom = 2
	mute_style.set_corner_radius_all(0)
	mute_style.set_corner_radius(CORNER_BOTTOM_LEFT, 32)
	for state in ["normal", "hover", "pressed"]:
		_mute_btn.add_theme_stylebox_override(state, mute_style)
	_mute_btn.visible = false
	_mute_btn.button_down.connect(func(): main.settings_controller.step_volume("mute"))
	top_row.add_child(_mute_btn)

	main._ui_exit_btn = Button.new()
	main._ui_exit_btn.text = "Exit"
	# On the Frame, Exit takes two presses: a menu can open with Exit where the
	# pointer is, and the next trigger press would close Nightfall.
	_set_button_tooltip(main._ui_exit_btn, EXIT_TIP_FRAME if MenuSchema._IS_FRAME else "Close Nightfall.")
	main._ui_exit_btn.focus_mode = Control.FOCUS_NONE
	main._ui_exit_btn.custom_minimum_size = Vector2(100, 36)
	main._ui_exit_btn.add_theme_font_size_override("font_size", 22)
	main._ui_exit_btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	main._ui_exit_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var exit_style = main._btn_style.duplicate()
	exit_style.content_margin_left = 14
	exit_style.content_margin_right = 14
	exit_style.content_margin_top = 2
	exit_style.content_margin_bottom = 2
	exit_style.set_corner_radius_all(0)
	exit_style.set_corner_radius(CORNER_BOTTOM_LEFT, 32)
	var exit_hover = main._btn_hover.duplicate()
	exit_hover.content_margin_left = 14
	exit_hover.content_margin_right = 14
	exit_hover.content_margin_top = 2
	exit_hover.content_margin_bottom = 2
	exit_hover.set_corner_radius_all(0)
	exit_hover.set_corner_radius(CORNER_BOTTOM_LEFT, 32)
	main._ui_exit_btn.add_theme_stylebox_override("normal", exit_style)
	main._ui_exit_btn.add_theme_stylebox_override("hover", exit_hover)
	main._ui_exit_btn.add_theme_stylebox_override("pressed", exit_hover)
	_exit_styles = [exit_style, exit_hover]
	top_row.add_child(main._ui_exit_btn)

	main._ui_disconnect_btn = Button.new()
	main._ui_disconnect_btn.text = "Disconnect"
	_set_button_tooltip(main._ui_disconnect_btn, "End the stream and go back to the start page.")
	main._ui_disconnect_btn.focus_mode = Control.FOCUS_NONE
	main._ui_disconnect_btn.custom_minimum_size = Vector2(140, 36)
	main._ui_disconnect_btn.add_theme_font_size_override("font_size", 22)
	main._ui_disconnect_btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	main._ui_disconnect_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var disc_style = main._btn_style.duplicate()
	disc_style.content_margin_left = 10
	disc_style.content_margin_right = 10
	disc_style.content_margin_top = 2
	disc_style.content_margin_bottom = 2
	disc_style.set_corner_radius_all(0)
	var disc_hover = main._btn_hover.duplicate()
	disc_hover.content_margin_left = 10
	disc_hover.content_margin_right = 10
	disc_hover.content_margin_top = 2
	disc_hover.content_margin_bottom = 2
	disc_hover.set_corner_radius_all(0)
	main._ui_disconnect_btn.add_theme_stylebox_override("normal", disc_style)
	main._ui_disconnect_btn.add_theme_stylebox_override("hover", disc_hover)
	main._ui_disconnect_btn.add_theme_stylebox_override("pressed", disc_hover)
	main._ui_disconnect_btn.visible = false
	top_row.add_child(main._ui_disconnect_btn)

	main._ui_close_btn = Button.new()
	main._ui_close_btn.text = "\u2715"
	_set_button_tooltip(main._ui_close_btn, "Close the settings menu.")
	main._ui_close_btn.focus_mode = Control.FOCUS_NONE
	main._ui_close_btn.custom_minimum_size = Vector2(60, 36)
	main._ui_close_btn.add_theme_font_size_override("font_size", 22)
	main._ui_close_btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	main._ui_close_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var close_style = main._btn_style.duplicate()
	close_style.content_margin_left = 10
	close_style.content_margin_right = 10
	close_style.content_margin_top = 2
	close_style.content_margin_bottom = 2
	close_style.set_corner_radius_all(0)
	close_style.set_corner_radius(CORNER_TOP_RIGHT, 32)
	var close_hover = main._btn_hover.duplicate()
	close_hover.content_margin_left = 10
	close_hover.content_margin_right = 10
	close_hover.content_margin_top = 2
	close_hover.content_margin_bottom = 2
	close_hover.bg_color = Color(0.86, 0.2, 0.2, 0.3)
	close_hover.set_corner_radius_all(0)
	close_hover.set_corner_radius(CORNER_TOP_RIGHT, 32)
	main._ui_close_btn.add_theme_stylebox_override("normal", close_style)
	main._ui_close_btn.add_theme_stylebox_override("hover", close_hover)
	main._ui_close_btn.add_theme_stylebox_override("pressed", close_hover)
	top_row.add_child(main._ui_close_btn)

	var top_margin = Control.new()
	top_margin.custom_minimum_size = Vector2(0, 44)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(top_margin)

	var tab_bar = HBoxContainer.new()
	tab_bar.name = "TabBar"
	tab_bar.add_theme_constant_override("separation", 8)
	tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tab_bar)

	_build_tab_buttons(tab_bar)

	var tab_margin = Control.new()
	tab_margin.custom_minimum_size = Vector2(0, 12)
	tab_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tab_margin)

	# Uniform option grids are data-driven. AI 3D and Monitors remain custom
	# below because their rows are rearranged dynamically or contain non-option
	# controls.
	_tab_display = _build_menu_tab(vbox, MenuSchema.get_tab(&"display"))
	_tab_stream = _build_menu_tab(vbox, MenuSchema.get_tab(&"stream"))
	_tab_control = _build_menu_tab(vbox, MenuSchema.get_tab(&"control"))
	if main.button_bindings:
		_tab_buttons = VBoxContainer.new()
		_tab_buttons.name = "TabButtons"
		_tab_buttons.add_theme_constant_override("separation", 0)
		_tab_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tab_buttons.visible = false
		vbox.add_child(_tab_buttons)
		# No top margin: the first row sits where the other tabs' rows do, and
		# two rows fit without a scrollbar (pages with more rows still scroll).
		var page := _build_scroll_page(_tab_buttons, 0)
		_build_button_binding_rows(page)

	_tab_ai3d = VBoxContainer.new()
	_tab_ai3d.name = "TabAi3d"
	_tab_ai3d.add_theme_constant_override("separation", 0)
	_tab_ai3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_ai3d.visible = false
	vbox.add_child(_tab_ai3d)
	# Steam Frame: AI 3D needs Nightfall Frame Meteor on the PC; say so instead of
	# only greying everything out.
	var ai3d_notice := Label.new()
	ai3d_notice.name = "Ai3dNotice"
	ai3d_notice.text = "AI 3D on the Steam Frame uses Nightfall Frame Meteor on your PC.\nStart Meteor on the PC, then reconnect."
	ai3d_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ai3d_notice.add_theme_font_size_override("font_size", 24)
	ai3d_notice.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
	# One of its texts is a single long line (refresh_ai3d_note()).
	ai3d_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ai3d_notice.custom_minimum_size = Vector2(1300, 0)
	ai3d_notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ai3d_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ai3d_notice.visible = false
	# The suggestion to install Meteor is hidden by clicking it; this is what
	# takes that click (see refresh_ai3d_note()).
	var hide_hint := Button.new()
	hide_hint.name = "Ai3dNoticeHide"
	hide_hint.flat = true
	hide_hint.focus_mode = Control.FOCUS_NONE
	hide_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide_hint.visible = false
	hide_hint.pressed.connect(_on_ai3d_hint_pressed)
	ai3d_notice.add_child(hide_hint)
	_tab_ai3d.add_child(ai3d_notice)

	var ai3d_row1 = HBoxContainer.new()
	ai3d_row1.name = "Ai3dRow1"
	ai3d_row1.add_theme_constant_override("separation", 12)
	ai3d_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	ai3d_row1.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ai3d_row1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ai3d_row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_ai3d.add_child(ai3d_row1)

	main._ui_3d_mode_btn = make_option_btn("3D Mode", "Auto")
	_set_button_tooltip(main._ui_3d_mode_btn, "How accurately the headset uses the depth map to make the 3D image. Auto picks for you.\nStandard: the most accurate. Fast: less accurate, but lighter on the headset.")
	# Hidden on Android (updated for real by update_3d_btn_state(), which
	# also runs during this same init - set here too so there's no
	# one-frame flash before that first fires, matching 3D Debug's own
	# construction-time pattern below).
	var ai3d_options_locked = main.settings_controller.ai3d_options_locked()
	ai3d_row1.visible = not ai3d_options_locked
	main._ui_3d_mode_btn.visible = not ai3d_options_locked
	ai3d_row1.add_child(main._ui_3d_mode_btn)
	# (The Steam Frame port had its own AI 3D on/off switch in this row. Upstream
	# 0.9 added the same switch to the row below (_ui_3d_enable_btn), so that
	# one is used on every device and _ai3d_toggle_btn stays unset.)
	main._ui_3d_type_btn = make_option_btn("Runs On" if main.device_is_steam_frame else "Type", "GPU")
	if main.device_is_steam_frame:
		_set_button_tooltip(main._ui_3d_type_btn, FRAME_DEPTH_CHIP_TIP)
	else:
		_set_button_tooltip(main._ui_3d_type_btn, "For depth made on the headset: run the AI model on the headset's CPU, or on its graphics chip (GPU, via Vulkan). Not used when Meteor makes the depth on your PC.")
	main._ui_3d_type_btn.visible = not ai3d_options_locked
	ai3d_row1.add_child(main._ui_3d_type_btn)
	main._ui_3d_btn = make_option_btn("Quality", main.settings_controller.ai_3d_models[0].label)
	if main.device_is_steam_frame:
		# Replaced by the tooltip for the choice showing as soon as the label
		# is set (update_option_btn).
		_set_button_tooltip(main._ui_3d_btn, frame_depth_quality_tip(""))
	else:
		_set_button_tooltip(main._ui_3d_btn, "Choose an automatic, production, or experimental AI depth quality.")
	main._ui_3d_btn.visible = not ai3d_options_locked
	ai3d_row1.add_child(main._ui_3d_btn)
	if OS.get_name() == "Android":
		main._ui_3d_gpu_api_btn = make_option_btn("Backend", "OpenCL")
		_set_button_tooltip(main._ui_3d_gpu_api_btn, "Choose OpenCL, OpenGL, or CPU (frees the GPU entirely). Auto selects the backend for you.")
		ai3d_row1.add_child(main._ui_3d_gpu_api_btn)
	main._ui_3d_priority_btn = make_option_btn("GPU Priority", main.settings_controller.ai_3d_gpu_priority_labels[main.settings.ai_3d_gpu_priority])
	_set_button_tooltip(main._ui_3d_priority_btn, "For depth made on the headset: choose whether the headset's graphics chip favours the video stream or the AI depth model.")
	if not ai3d_options_locked:
		ai3d_row1.add_child(main._ui_3d_priority_btn)
	var ai3d_gap1 = Control.new()
	ai3d_gap1.name = "Ai3dGap1"
	ai3d_gap1.custom_minimum_size = Vector2(0, 20)
	ai3d_gap1.visible = not ai3d_options_locked
	ai3d_gap1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_ai3d.add_child(ai3d_gap1)

	var ai3d_row2 = HBoxContainer.new()
	ai3d_row2.name = "Ai3dRow2"
	ai3d_row2.add_theme_constant_override("separation", 12)
	ai3d_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	ai3d_row2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ai3d_row2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ai3d_row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_ai3d.add_child(ai3d_row2)

	# The same On/Off as the Display tab's AI 3D button, where people looking
	# for it in this tab didn't find it.
	main._ui_3d_enable_btn = make_option_btn("AI 3D", "Off")
	_set_button_tooltip(main._ui_3d_enable_btn, "Turn ordinary flat video into 3D." if MenuSchema._IS_FRAME else "Convert normal video into stereoscopic 3D using local depth inference.")
	ai3d_row2.add_child(main._ui_3d_enable_btn)
	main._ui_3d_hz_cap_btn = make_option_btn("Hz Cap", "20hz")
	_set_button_tooltip(main._ui_3d_hz_cap_btn, FRAME_DEPTH_RATE_TIP if main.settings_controller.frame_depth_available()
		else "Limit how often the depth model runs each second.")
	ai3d_row2.add_child(main._ui_3d_hz_cap_btn)
	main._ui_3d_separation_btn = make_option_btn("Separation", "75% (Default)")
	_set_button_tooltip(main._ui_3d_separation_btn, "Adjust the perceived strength of the stereoscopic depth.")
	ai3d_row2.add_child(main._ui_3d_separation_btn)
	main._ui_3d_convergence_btn = make_option_btn("Convergence", "50% (Default)")
	_set_button_tooltip(main._ui_3d_convergence_btn, "Which depth sits right on the screen. Lower: more of the picture pops out toward you. Higher: more of it sits behind the screen.")
	ai3d_row2.add_child(main._ui_3d_convergence_btn)
	if main.device_is_steam_frame:
		# Sliders with a wider range (Separation 25-400%, Convergence 0-100%),
		# and tooltips that fit the bar's two lines.
		make_slider_btn(main._ui_3d_separation_btn, MenuSchema.TARGET_SETTINGS, &"set_ai_3d_separation", SettingsController.AI3D_SEPARATION_SLIDER_STEPS, 13)
		_set_button_tooltip(main._ui_3d_separation_btn, "How strong the 3D is.\nHigher pushes near and far further apart, but edges stretch more.")
		make_slider_btn(main._ui_3d_convergence_btn, MenuSchema.TARGET_SETTINGS, &"set_ai_3d_convergence", 20, 50)
		_set_button_tooltip(main._ui_3d_convergence_btn, "How near or far the whole 3D picture sits.\nLower: closer to you. Higher: farther back, behind the screen.")
	if OS.get_name() == "Android" or main.device_is_steam_frame:
		main._ui_3d_depth_view_btn = make_option_btn("Depth View", "Off")
		_set_button_tooltip(main._ui_3d_depth_view_btn,
			"Shows the depth map used by AI 3D.")
		ai3d_row2.add_child(main._ui_3d_depth_view_btn)
	if OS.get_name() == "Android" and SHOW_AI3D_DEPTH_DEBUG:
		main._ui_3d_debug_btn = make_option_btn("3D Debug", "Off")
		_set_button_tooltip(main._ui_3d_debug_btn,
			"Inspect the processed depth map, raw model output, or model input.")
		ai3d_row2.add_child(main._ui_3d_debug_btn)
	if OS.get_name() == "Android" and SHOW_AI3D_PROCESS_DEBUG:
		main._ui_3d_process_debug_btn = make_option_btn("3D Process", "Full")
		_set_button_tooltip(main._ui_3d_process_debug_btn,
			"Progressively enable the AI 3D warp stages for troubleshooting.")
		ai3d_row2.add_child(main._ui_3d_process_debug_btn)
	if main.device_is_steam_frame:
		# As on Android, how the 3D is made is on top: Quality, Runs On, 3D Mode,
		# Hz Cap; below, AI 3D, Separation, Convergence, Depth View.
		ai3d_row1.move_child(main._ui_3d_btn, 0)
		ai3d_row1.move_child(main._ui_3d_type_btn, 1)
		main._ui_3d_hz_cap_btn.reparent(ai3d_row1, false)
	if ai3d_options_locked:
		# Android: Model, Backend, GPU Priority, Hz Cap / four controls below.
		ai3d_row2.remove_child(main._ui_3d_hz_cap_btn)
		ai3d_row1.add_child(main._ui_3d_priority_btn)
		ai3d_row1.add_child(main._ui_3d_hz_cap_btn)

	_tab_picture = _build_menu_tab(
		vbox,
		MenuSchema.get_tab(&"picture"),
		{&"_ui_sharpen_btn": main.settings_controller.get_sharpen_label(main.settings.sharpen_mode)}
	)

	_tab_monitors = VBoxContainer.new()
	_tab_monitors.name = "TabMonitors"
	_tab_monitors.add_theme_constant_override("separation", 0)
	_tab_monitors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_monitors.visible = false
	vbox.add_child(_tab_monitors)
	_build_screen_sources(_tab_monitors)
	# Screens extends the existing monitor UI; keep its layout controls visible.
	# Host-specific capability checks still apply to PC monitor creation.
	var legacy_monitors := VBoxContainer.new()
	legacy_monitors.name = "LegacyMonitorControls"
	legacy_monitors.visible = true
	legacy_monitors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_monitors.add_child(legacy_monitors)

	var mon_row1 = HBoxContainer.new()
	mon_row1.name = "MonRow1"
	mon_row1.add_theme_constant_override("separation", 12)
	mon_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	mon_row1.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mon_row1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mon_row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legacy_monitors.add_child(mon_row1)

	main._ui_monitors_btn = make_compact_option_btn("Monitors", "1")
	_set_button_tooltip(main._ui_monitors_btn, "How many of the PC's own monitors to show.")
	mon_row1.add_child(main._ui_monitors_btn)
	main._ui_virtual_monitors_btn = make_compact_option_btn("Virtual", "0")
	_set_button_tooltip(main._ui_virtual_monitors_btn, "How many virtual monitors to add. Windows decides where a new one sits on its desktop.\nArrange it once in Windows display settings, and it's remembered.")
	mon_row1.add_child(main._ui_virtual_monitors_btn)
	_browser_screens_btn = make_compact_option_btn("Browsers", "0")
	_browser_screens_btn.disabled = true
	_set_button_tooltip(_browser_screens_btn, "Open browser screens. Add or close browser screens using their screen menus.")
	mon_row1.add_child(_browser_screens_btn)
	_browser_screens_btn.visible = not MenuSchema._IS_FRAME

	var mon_gap1 = Control.new()
	mon_gap1.custom_minimum_size = Vector2(0, 10)
	mon_gap1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legacy_monitors.add_child(mon_gap1)

	_preset_row = HBoxContainer.new()
	_preset_row.name = "PresetRow"
	_preset_row.add_theme_constant_override("separation", 10)
	_preset_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_preset_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_preset_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preset_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legacy_monitors.add_child(_preset_row)

	var mon_gap2 = Control.new()
	mon_gap2.custom_minimum_size = Vector2(0, 10)
	mon_gap2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legacy_monitors.add_child(mon_gap2)

	var mon_actions_row1 = HBoxContainer.new()
	mon_actions_row1.name = "MonActionsRow1"
	mon_actions_row1.add_theme_constant_override("separation", 12)
	mon_actions_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	mon_actions_row1.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mon_actions_row1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mon_actions_row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legacy_monitors.add_child(mon_actions_row1)

	main._ui_apply_preset_btn = make_action_btn("Apply")
	_set_button_tooltip(main._ui_apply_preset_btn, "Apply the selected monitor layout.")
	mon_actions_row1.add_child(main._ui_apply_preset_btn)
	main._ui_save_preset_btn = make_action_btn("Save")
	_set_button_tooltip(main._ui_save_preset_btn, "Save this layout as a card, to pick it again later.")
	mon_actions_row1.add_child(main._ui_save_preset_btn)
	main._ui_remove_preset_btn = make_action_btn("Remove")
	_set_button_tooltip(main._ui_remove_preset_btn, "Delete the layout you saved and picked.")
	mon_actions_row1.add_child(main._ui_remove_preset_btn)
	main._ui_grid_mode_btn = make_compact_option_btn("Grid Mode", "On")
	_set_button_tooltip(main._ui_grid_mode_btn, "On: the screens sit in a grid and move as one.\nOff: move each screen on its own. Moving the main screen still brings the others along.")
	mon_actions_row1.add_child(main._ui_grid_mode_btn)

	_tab_settings = _build_menu_tab(vbox, MenuSchema.get_tab(&"settings"))
	_style_scroll_bar(_settings_scroll.get_v_scroll_bar(), SCROLL_BAR_LIFT)
	_build_pcvr_advanced(_settings_scroll.get_child(0))
	_build_xr_workspace_probe(_settings_scroll.get_child(0))
	_build_language_grid(_settings_scroll.get_child(0))
	if MenuSchema._IS_FRAME:
		# Steam Frame: which build this is, at the foot of the page.
		var version_gap := Control.new()
		version_gap.custom_minimum_size = Vector2(0, 20)
		version_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_settings_scroll.get_child(0).add_child(version_gap)
		var version_label := Label.new()
		version_label.name = "FrameVersionLine"
		version_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		version_label.text = main.frame_version_line(main.frame_build_name())
		version_label.add_theme_font_size_override("font_size", 20)
		version_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_settings_scroll.get_child(0).add_child(version_label)
	var settings_end_space := Control.new()
	settings_end_space.name = "SettingsEndSpace"
	settings_end_space.custom_minimum_size = Vector2(0, 24)
	settings_end_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_scroll.get_child(0).add_child(settings_end_space)
	# Advanced Settings is an overlay page rather than part of the normal menu
	# stack. Give it an explicit viewport below the fixed toolbar: when it lived
	# in the VBox, the unclipped GLES scroll workaround could let its scrollbar
	# occupy the toolbar's full-height region after the other chrome was hidden.
	vbox.remove_child(_tab_settings)
	overlay.add_child(_tab_settings)
	_tab_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tab_settings.offset_top = 60.0
	_tab_settings.offset_bottom = -SETTINGS_BOTTOM_MARGIN_PX
	_pcvr_page = VBoxContainer.new()
	_pcvr_page.name = "PCVRSettings"
	_pcvr_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pcvr_page.offset_top = 76
	_pcvr_page.offset_left = 24
	_pcvr_page.offset_right = -24
	_pcvr_page.offset_bottom = -24
	_pcvr_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pcvr_page.visible = false
	overlay.add_child(_pcvr_page)
	if _connection:
		overlay.add_child(_connection.build_page())
	if _headset:
		overlay.add_child(_headset.build_page())
	if MenuSchema._IS_FRAME:
		_color_page = ColorPickerPage.new(self, main)
		overlay.add_child(_color_page.build_page())
	_pcvr_info = Label.new()
	_pcvr_info.add_theme_font_size_override("font_size", 22)
	_pcvr_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pcvr_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pcvr_page.add_child(_pcvr_info)
	var library_button := make_action_btn("VR Apps")
	library_button.pressed.connect(open_vr_apps)
	_set_button_tooltip(library_button, "Browse installed Steam VR apps.")
	_pcvr_page.add_child(library_button)
	_vr_library = preload("res://src/pcvr_app_library.gd").new()
	_vr_library.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vr_library.offset_top = 76
	_vr_library.offset_left = 24; _vr_library.offset_right = -24; _vr_library.offset_bottom = -24
	_vr_library.visible = false
	_vr_library.setup(self)
	overlay.add_child(_vr_library)
	_pcvr_video = PCVRVideoSettings.new(main.get("device_is_quest3") == true)
	_pcvr_video.load_from()
	var video_row := HBoxContainer.new()
	video_row.add_theme_constant_override("separation", 16)
	_pcvr_page.add_child(video_row)
	_pcvr_resolution_btn = make_option_btn("Resolution", "Host profile")
	_pcvr_resolution_btn.pressed.connect(func(): _cycle_pcvr_video(true))
	_set_button_tooltip(_pcvr_resolution_btn, "100% uses the native panel resolution on Quest 2/3/3S; other headsets use OpenXR's recommendation. 75–135% in 5% steps; Advanced Settings offers 50–150% in 10% steps. Rounded up to 16 pixels for encoding. Applies next XR session; actual dimensions appear in status.")
	video_row.add_child(_pcvr_resolution_btn)
	_pcvr_bitrate_btn = make_option_btn("Bitrate", "Auto")
	_pcvr_bitrate_btn.pressed.connect(func(): _cycle_pcvr_video(false))
	_set_button_tooltip(_pcvr_bitrate_btn, "PCVR video target bitrate. Updates live during XR; status confirms when applied. Auto uses the current session resolution's default.")
	video_row.add_child(_pcvr_bitrate_btn)
	var post_row := HBoxContainer.new()
	post_row.add_theme_constant_override("separation", 16)
	_pcvr_page.add_child(post_row)
	_pcvr_sharpen_btn = make_option_btn("Sharpen", "Off")
	_set_button_tooltip(_pcvr_sharpen_btn, "Live OpenXR compositor sharpening, as used by WiVRn. Not an AI upscaler; may add halos. Requires runtime support.")
	_pcvr_sharpen_btn.pressed.connect(func(): _cycle_pcvr_post(true))
	post_row.add_child(_pcvr_sharpen_btn)
	_pcvr_sampling_btn = make_option_btn("Supersampling", "Off")
	_set_button_tooltip(_pcvr_sampling_btn, "Live compositor anti-aliasing, as used by WiVRn and ALVR. Reduces edge shimmer when downsampling high-resolution video. Does not increase game resolution or recover missing detail; the runtime may ignore this hint.")
	_pcvr_sampling_btn.pressed.connect(func(): _cycle_pcvr_post(false))
	post_row.add_child(_pcvr_sampling_btn)
	_pcvr_foveation_btn = make_option_btn("Foveated Encode", "Off")
	_set_button_tooltip(_pcvr_foveation_btn, "Fixed-centre NVENC encoding: preserves centre quality and compresses the edges more. Not eye-tracked. Keeps the same render/decoder resolution; does not reduce game rendering cost. Applies live during XR streaming. Default Off.")
	_pcvr_foveation_btn.pressed.connect(toggle_pcvr_foveation)
	post_row.add_child(_pcvr_foveation_btn)
	_pcvr_exit_btn = make_action_btn("Exit PCVR")
	_set_button_tooltip(_pcvr_exit_btn, "Stop the XR session and restore your desktop or welcome screen.")
	_pcvr_exit_btn.pressed.connect(func(): main.pcvr_handover.request_stop("PCVR menu exit"))
	_pcvr_page.add_child(_pcvr_exit_btn)
	var pcvr_space := Control.new()
	pcvr_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pcvr_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pcvr_page.add_child(pcvr_space)
	_pcvr_status = Label.new()
	_pcvr_status.name = "PCVRStatusBar"
	_pcvr_status.add_theme_font_size_override("font_size", 20)
	_pcvr_status.add_theme_color_override("font_color", Color(1,1,1,0.6))
	_pcvr_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pcvr_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pcvr_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pcvr_page.add_child(_pcvr_status)
	# Keep the real toolbar last among the panel's children so its drawing and
	# hit testing stay above the scroll page.
	overlay.move_child(top_row, overlay.get_child_count() - 1)

	main._ui_status_label = Label.new()
	main._ui_status_label.name = "StatusLabel"
	main._ui_status_label.text = Localization.t("Ready")
	main._ui_status_label.add_theme_font_size_override("font_size", 22)
	main._ui_status_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
	main._ui_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main._ui_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	main._ui_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._ui_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main._ui_status_label.clip_text = false
	# clip_contents was true here - a leaf Label has no children to clip, so
	# this only risked the compatibility renderer computing a bad/zero clip
	# rect for its own text draw call (2026-08-24: this label was invisible
	# under GLES despite fully correct layout/visibility/alpha - every other
	# Label in the menu, e.g. the host-address label, works fine and none of
	# them set clip_contents). Removed as the prime suspect.
	main._ui_status_label.custom_minimum_size = Vector2(0, 56)
	main._ui_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(main._ui_status_label)

	var grab_gap = Control.new()
	grab_gap.custom_minimum_size = Vector2(0, 16)
	grab_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(grab_gap)

	var grab_bar_center = HBoxContainer.new()
	grab_bar_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grab_bar_center.add_theme_constant_override("separation", 0)
	vbox.add_child(grab_bar_center)

	var grab_left_spacer = Control.new()
	grab_left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grab_left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grab_bar_center.add_child(grab_left_spacer)

	var grab_bar = PanelContainer.new()
	grab_bar.name = "CompGrabBar"
	grab_bar.custom_minimum_size = Vector2(0, 24)
	grab_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grab_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grab_style = StyleBoxFlat.new()
	grab_style.bg_color = Color(1, 1, 1, 0.08)
	grab_style.set_corner_radius_all(14)
	grab_bar.add_theme_stylebox_override("panel", grab_style)
	grab_bar_center.add_child(grab_bar)

	var grab_right_spacer = Control.new()
	grab_right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grab_right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grab_bar_center.add_child(grab_right_spacer)

	_settings_hidden_chrome = [top_margin, tab_bar, tab_margin, main._ui_status_label, grab_gap, grab_bar_center]

	var bottom_margin = Control.new()
	_bottom_margin = bottom_margin
	bottom_margin.custom_minimum_size = Vector2(0, MENU_BOTTOM_MARGIN_PX)
	bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(bottom_margin)

	main._ui_exit_btn.button_down.connect(_exit_pressed)
	main._ui_disconnect_btn.button_down.connect(func(): main.disconnect_stream())
	main._ui_close_btn.button_down.connect(func(): main._toggle_ui())
	main._ui_center_btn.button_down.connect(func(): main._reset_positions())
	_settings_gear_btn.button_down.connect(toggle_settings_page)
	main._ui_disconnect_btn.visible = main.is_streaming
	update_stats_btn_state()
	update_language_btn()
	main._ui_3d_mode_btn.button_down.connect(func(): on_ai_3d_mode_toggled())
	main._ui_3d_type_btn.button_down.connect(func(): on_ai_3d_type_toggled())
	main._ui_3d_btn.button_down.connect(func(): on_ai_3d_toggled())
	if main._ui_3d_gpu_api_btn:
		main._ui_3d_gpu_api_btn.button_down.connect(func(): on_ai_3d_gpu_api_toggled())
	main._ui_3d_enable_btn.button_down.connect(func(): on_ai_3d_speed_toggled())
	main._ui_3d_hz_cap_btn.button_down.connect(func(): on_ai_3d_hz_cap_toggled())
	if not main._ui_3d_separation_btn.has_meta("slider"):
		main._ui_3d_separation_btn.button_down.connect(func(): on_ai_3d_separation_toggled())
	if not main._ui_3d_convergence_btn.has_meta("slider"):
		main._ui_3d_convergence_btn.button_down.connect(func(): on_ai_3d_convergence_toggled())
	if main._ui_3d_depth_view_btn:
		main._ui_3d_depth_view_btn.button_down.connect(func(): on_ai_3d_depth_view_toggled())
	if main._ui_3d_debug_btn and OS.get_name() == "Android":
		main._ui_3d_debug_btn.button_down.connect(func(): on_ai_3d_debug_toggled())
	if main._ui_3d_process_debug_btn:
		main._ui_3d_process_debug_btn.button_down.connect(func(): on_ai_3d_process_debug_toggled())
	main._ui_3d_priority_btn.button_down.connect(func(): on_ai_3d_priority_toggled())
	main._ui_monitors_btn.button_down.connect(func(): _cycle_monitors_btn())
	main._ui_virtual_monitors_btn.button_down.connect(func(): _cycle_virtual_btn())
	main._ui_apply_preset_btn.button_down.connect(func(): _on_apply_preset_pressed())
	main._ui_save_preset_btn.button_down.connect(func(): _on_save_preset_pressed())
	main._ui_remove_preset_btn.button_down.connect(func(): _on_remove_preset_pressed())
	main._ui_grid_mode_btn.button_down.connect(func(): main.settings_controller.toggle_grid_mode())
	switch_tab(0)
	update_ctrl_mode_btn()
	update_ctrl_type_btn()
	update_host_cursor_btn_state()

	var ui_buttons = []
	_collect_buttons(root, ui_buttons)
	main.xr_interaction.populate_ui_buttons(ui_buttons)

func _build_pcvr_advanced(content: VBoxContainer) -> void:
	var section := VBoxContainer.new()
	section.name = "PCVRAdvancedSettings"
	# Steam Frame: PC VR is not in this build, so its option is not shown.
	section.visible = not MenuSchema._IS_FRAME
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(section)
	section.add_child(_make_section_title("PCVR"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(row)
	_pcvr_resolution_range_btn = make_option_btn("Extended Resolution", "Off")
	_set_button_tooltip(_pcvr_resolution_range_btn, "Off: 75–135% in 5% steps. On: 50–150% in 10% steps. Changes the resolution choices only; keeps your current resolution until you select another value.")
	row.add_child(_pcvr_resolution_range_btn)
	_make_scroll_friendly(_pcvr_resolution_range_btn)
	_pcvr_resolution_range_btn.pressed.connect(_on_scroll_friendly_pressed.bind(toggle_pcvr_resolution_range))

func _build_xr_workspace_probe(content: VBoxContainer) -> void:
	# Explicitly provisioned DEV builds only; no new XR composition layers.
	var control_script = preload("res://src/meteor_xr_control.gd")
	if not main.pcvr_test.entry_visible() or not FileAccess.file_exists(control_script.config_path()): return
	var control = main.welcome_screen.get_xr_control()
	var section := VBoxContainer.new()
	section.name = "DevXRHandover"
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(section)
	content.move_child(section, 0)
	section.add_child(_make_section_title("DEV: Meteor XR handover"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(row)
	var start := make_action_btn("Connect XR")
	var cancel := make_action_btn("Cancel XR")
	_set_button_tooltip(start, "Prepare the fixed XR demo, then accept to hand over this desktop. Hold B/Y for one second to return.")
	_set_button_tooltip(cancel, "Cancel XR preparation without disconnecting the desktop stream.")
	for button in [start, cancel]:
		row.add_child(button)
		_make_scroll_friendly(button)
	start.pressed.connect(_on_scroll_friendly_pressed.bind(main.welcome_screen.request_xr_control))
	cancel.pressed.connect(_on_scroll_friendly_pressed.bind(main.welcome_screen.cancel_xr_control))
	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(status)
	var update := func():
		if not is_instance_valid(start): return
		start.text = "Accept XR" if control.state == "offered" else "Connect XR"
		start.disabled = control.state not in ["idle", "failed", "offered"] or not control_script.supported()
		cancel.disabled = control.state == "idle"
		status.text = control.message if not control.message.is_empty() else "Fixed demo; desktop returns on exit"
	control.changed.connect(update)
	update.call()
# Steam Frame controller bindings: a small step-by-step menu inside the Control
# tab - controller -> button -> category -> action, with Back at every step.
var _bind_box: VBoxContainer

func _build_button_binding_rows(content: VBoxContainer) -> void:
	_bind_box = VBoxContainer.new()
	_bind_box.name = "BindingsMenu"
	_bind_box.add_theme_constant_override("separation", 12)
	_bind_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_bind_box)
	_bind_show("root")

const ACTION_BTN_WIDTH := 320.0

func _bind_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bind_box.add_child(row)
	return row

func _bind_btn(row: BoxContainer, label: String, value: String, tip: String, action: Callable) -> Button:
	var b := make_option_btn(label, value)
	_set_button_tooltip(b, tip)
	# Names are longer in some languages: they take a second line rather than
	# make the menu wider than its picture.
	if Localization.current() != Localization.DEFAULT_LANGUAGE:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(b)
	_make_scroll_friendly(b)
	# Deferred: most binding actions rebuild the page, and freeing the button
	# that is mid-click confuses the menu's input handling.
	b.pressed.connect(func():
		if not _scroll_dragged:
			action.call_deferred())
	return b

## Back, in the last row of buttons when it has room (fewer than `per_row`),
## otherwise in a row of its own.
func _bind_back(target: Callable, per_row: int = 5) -> void:
	var n := _bind_box.get_child_count()
	var last: Node = _bind_box.get_child(n - 1) if n > 0 else null
	var row: HBoxContainer = (last as HBoxContainer) if last is HBoxContainer and last.get_child_count() > 0 and last.get_child_count() < per_row else null
	_bind_btn(row if row else _bind_row(), "< Back", "", "Go back one page.", target)

func _bind_grid(items: Array, mapping: bool = false, color: Color = MAP_COLOR) -> void:
	# items: [[label, value, tip, Callable], ...] laid out five to a row (the
	# Frame's wider menu).
	# mapping: draw as "physical control (small, grey) -> what it does (big, blue)".
	var row: HBoxContainer = null
	for i in items.size():
		if i % 5 == 0:
			row = _bind_row()
		var it: Array = items[i]
		if mapping:
			_bind_map_btn(row, it[0], it[1], it[2], it[3], it[4] if it.size() > 4 else color)
		else:
			_bind_btn(row, it[0], it[1], it[2], it[3])

# A mapping button: the controller button on top in small grey capitals, and
# what it does underneath, larger and blue, so input and output can't be mixed up.
## Chord's pages show what a button does with the chord held in amber.
const CHORD_COLOR := Color(1.0, 0.72, 0.3, 1)
const MAP_COLOR := Color(0.55, 0.8, 1.0, 1)

func _bind_map_btn(row: BoxContainer, input: String, output: String, tip: String, action: Callable, color: Color = MAP_COLOR) -> Button:
	var b := make_option_btn("", "")
	b.text = ""
	_set_button_tooltip(b, tip)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := Label.new()
	top.text = Localization.upper(Localization.t(input))
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A long name in another language is drawn smaller, to stay inside the button.
	var top_size := 19
	while top_size > 13 and ThemeDB.fallback_font.get_string_size(top.text, HORIZONTAL_ALIGNMENT_LEFT, -1, top_size).x > b.custom_minimum_size.x - 16.0:
		top_size -= 1
	top.add_theme_font_size_override("font_size", top_size)
	top.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bottom := Label.new()
	bottom.text = Localization.t(output)
	bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_theme_font_size_override("font_size", _map_font_size(bottom.text, b.custom_minimum_size.x))
	bottom.add_theme_color_override("font_color", color)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	box.add_child(bottom)
	b.add_child(box)
	row.add_child(b)
	_make_scroll_friendly(b)
	b.pressed.connect(func():
		if not _scroll_dragged:
			action.call_deferred())
	return b

## The size at which a job's name keeps to two lines, with no word cut in two.
func _map_font_size(text: String, width: float) -> int:
	var font := ThemeDB.fallback_font
	var size := 28
	while size > 18 and Localization.current() != Localization.DEFAULT_LANGUAGE:
		var fits := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, size).y <= font.get_height(size) * 2.5
		for word in text.split(" "):
			fits = fits and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width - 16.0
		if fits:
			break
		size -= 1
	return size

## "X presses: Y", for the pages that pick what a button presses.
func _presses(control: String, output: String) -> String:
	return Localization.t("%s presses: %s") % [Localization.t(control), Localization.t(output)]

## The controller button a page is about, with the grip in front on Chord's.
func _bind_control(control: String) -> String:
	var shown := Localization.t(ButtonBindings.control_name(control))
	return Localization.t("Grip + %s") % shown if _bind_chord else shown

## Names are longer in other languages: wider buttons keep them to two lines and
## the page to its height. For rows of up to four.
func _widen_translated(rows: Array) -> void:
	if Localization.current() == Localization.DEFAULT_LANGUAGE:
		return
	for row in rows:
		for b in row.get_children():
			b.custom_minimum_size.x = 325

func _bind_header(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bind_box.add_child(l)
	return l

var _profile_name_text := ""
# Page to return to after naming a profile (Reset All's "Save Profile First").
var _after_profile_save := ""

func _take_after_save() -> String:
	var page := _after_profile_save if _after_profile_save != "" else "profiles"
	_after_profile_save = ""
	return page
var _name_label: Label = null

# Typing updates the name in place instead of rebuilding the page: rebuilding
# freed the key that was being clicked, which left the menu half-responsive
# (tabs needed several clicks). Shift/Clear still rebuild, but deferred.
func _name_refresh() -> void:
	if is_instance_valid(_name_label):
		_name_label.text = Localization.t("Name: %s") % (_profile_name_text + "_")
var _name_shift := true

# A small on-menu keyboard for naming profiles.
func _bind_name_keys(parent: Container, edit_keys: Container) -> void:
	var bb = main.button_bindings
	var rows := ["1234567890", "QWERTYUIOP", "ASDFGHJKL-", "ZXCVBNM_"]
	for keys in rows:
		var grid := HBoxContainer.new()
		grid.add_theme_constant_override("separation", 6)
		grid.alignment = BoxContainer.ALIGNMENT_CENTER
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(grid)
		for ch in keys:
			var label: String = ch if _name_shift else ch.to_lower()
			grid.add_child(_name_key(label, func():
				if _profile_name_text.length() < bb.PROFILE_NAME_MAX:
					_profile_name_text += label
				_name_refresh()
				if _name_shift:
					_name_shift = false
					_bind_show.call_deferred("name")))
	edit_keys.add_child(_name_key("Shift", func():
		_name_shift = not _name_shift
		_bind_show.call_deferred("name"), 120))
	edit_keys.add_child(_name_key("Space", func():
		if _profile_name_text.length() < bb.PROFILE_NAME_MAX:
			_profile_name_text += " "
		_name_refresh(), 120))
	edit_keys.add_child(_name_key("Del", func():
		_profile_name_text = _profile_name_text.left(maxi(0, _profile_name_text.length() - 1))
		_name_refresh(), 120))
	edit_keys.add_child(_name_key("Clear", func():
		_profile_name_text = ""
		_name_shift = true
		_bind_show.call_deferred("name"), 120))

# Key grid for Game Keys: one press picks the key.
## The keys to pick from. With `picked`, a key goes there (the Custom
## gamepad layout); without, it is the Game Key `id`.
func _bind_key_picker(id: String, picked: Callable = Callable()) -> void:
	var bb = main.button_bindings
	# Three blocks side by side, four rows high (the other keys five, with
	# Insert to Page Down), so the whole picker
	# fits the menu without scrolling under its status line: the letters and
	# numbers, the F keys over the arrows, and the other keys.
	var blocks := [
		[
			[["1", KEY_1], ["2", KEY_2], ["3", KEY_3], ["4", KEY_4], ["5", KEY_5], ["6", KEY_6], ["7", KEY_7], ["8", KEY_8], ["9", KEY_9], ["0", KEY_0]],
			[["Q", KEY_Q], ["W", KEY_W], ["E", KEY_E], ["R", KEY_R], ["T", KEY_T], ["Y", KEY_Y], ["U", KEY_U], ["I", KEY_I], ["O", KEY_O], ["P", KEY_P]],
			[["A", KEY_A], ["S", KEY_S], ["D", KEY_D], ["F", KEY_F], ["G", KEY_G], ["H", KEY_H], ["J", KEY_J], ["K", KEY_K], ["L", KEY_L]],
			[["Z", KEY_Z], ["X", KEY_X], ["C", KEY_C], ["V", KEY_V], ["B", KEY_B], ["N", KEY_N], ["M", KEY_M]],
		],
		[
			[["F1", KEY_F1], ["F2", KEY_F2], ["F3", KEY_F3], ["F4", KEY_F4]],
			[["F5", KEY_F5], ["F6", KEY_F6], ["F7", KEY_F7], ["F8", KEY_F8]],
			[["F9", KEY_F9], ["F10", KEY_F10], ["F11", KEY_F11], ["F12", KEY_F12]],
			[["←", KEY_LEFT], ["↑", KEY_UP], ["↓", KEY_DOWN], ["→", KEY_RIGHT]],
		],
		[
			[["Esc", KEY_ESCAPE], ["Tab", KEY_TAB], ["Bksp", KEY_BACKSPACE]],
			[["Shift", KEY_SHIFT], ["Ctrl", KEY_CTRL], ["Alt", KEY_ALT]],
			[["Space", KEY_SPACE], ["Enter", KEY_ENTER], ["Windows", KEY_META]],
			# The six keys above the arrows, as on a keyboard.
			[["Ins", KEY_INSERT], ["Home", KEY_HOME], ["PgUp", KEY_PAGEUP]],
			[["Del", KEY_DELETE], ["End", KEY_END], ["PgDn", KEY_PAGEDOWN]],
		],
	]
	var all_blocks := HBoxContainer.new()
	all_blocks.add_theme_constant_override("separation", 22)
	all_blocks.alignment = BoxContainer.ALIGNMENT_CENTER
	all_blocks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bind_box.add_child(all_blocks)
	for block_index in blocks.size():
		var block: Array = blocks[block_index]
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all_blocks.add_child(column)
		for keys in block:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 6)
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			column.add_child(line)
			for k in keys:
				var code: int = k[1]
				var label := String(k[0])
				var w := 100 if block_index == 2 else 52
				var b := _name_key(label, func():
					if picked.is_valid():
						picked.call(code)
					else:
						bb.set_game_key(id, code)
						_bind_show.call_deferred("game"), w)
				b.custom_minimum_size.y = PICKER_KEY_HEIGHT
				b.add_theme_font_size_override("font_size", 24)
				line.add_child(b)

const PICKER_KEY_HEIGHT := 46

## A picker page's header with Back (and any other buttons) beside it,
## above the keys, so leaving needs no scrolling.
func _bind_header_row(text: String, buttons: Array) -> void:
	var row := _bind_row()
	for item in buttons:
		var b := _name_key(item[0], item[2], 150)
		b.custom_minimum_size.y = PICKER_KEY_HEIGHT
		_set_button_tooltip(b, item[1])
		row.add_child(b)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)

const NAME_KEY_HEIGHT := 50

## Steam Frame, AI 3D tab: what Quality and Hz Cap say once the headset can
## make the depth itself.
## The Quality button's tooltip on the Steam Frame, by the choice it shows
## (the labels are SettingsController.FRAME_DEPTH_LABELS, "Meteor", and
## "Needs Meteor" for a build without on-headset depth). Two lines at most.
const FRAME_DEPTH_SIZE_TIP := "How much detail the 3D depth has. More detail is more work for the headset,\nso it runs warmer and the 3D follows fast motion later."
const FRAME_DEPTH_QUALITY_TIPS := {
	"Meteor": "Made on your PC by Meteor, so it costs the headset the least.\nChoose the model in Meteor's menu on the PC.",
	"Headset: Light 256": FRAME_DEPTH_SIZE_TIP,
	"Headset: Balanced 384": FRAME_DEPTH_SIZE_TIP,
	"Headset: Detail 512": FRAME_DEPTH_SIZE_TIP,
	"Headset: Fine 672": FRAME_DEPTH_SIZE_TIP,
	"Needs Meteor": "Where the depth comes from. This build makes none on the headset,\nso it needs Nightfall Frame Meteor on your PC.",
}

## Shown in place of the above while the stream passes through a Meteor
## that isn't offering depth, which is why "Meteor" is not among the choices.
const FRAME_DEPTH_METEOR_OFF_TIP := "Meteor on your PC isn't offering depth: \"Host depth\" is switched off in its menu, or still loading.\nUntil it is, depth is made on the headset. Press to change between the headset's models."

func _through_meteor() -> bool:
	var manager = main.get("stream_manager")
	return manager != null and manager.has_method("through_meteor") and manager.through_meteor()

## Steam Frame: Stream Connection's tooltip again, for a stream that has started or
## stopped (it says so when the stream isn't going through Meteor).
func refresh_link_tip() -> void:
	var btn = main.get("_ui_second_link_btn")
	if main.get("device_is_steam_frame") == true and btn is Button and is_instance_valid(btn):
		update_option_btn(btn, FrameSecondLink.MODE_LABELS[main.settings.frame_link_mode])

func _meteor_without_depth() -> bool:
	var manager = main.get("stream_manager")
	if manager == null or main.get("is_streaming") != true or not manager.has_method("meteor_address"):
		return false
	return not manager.meteor_address().is_empty() and MeteorDepthReceiver.is_supported() and manager.meteor_depth_info().is_empty()

static func frame_depth_quality_tip(choice: String) -> String:
	return FRAME_DEPTH_QUALITY_TIPS.get(choice, "Where the 3D depth is made: on your PC by Nightfall Frame Meteor, or on the headset by one of its own models.")
## The Runs On button (the original's Type) on the Steam Frame.
const FRAME_DEPTH_CHIP_TIP := "Where the 3D depth is made. PC (Meteor): on your PC.\nGraphics Chip: on the headset. Processor: on the headset too, but typically slower and hotter."
const FRAME_DEPTH_RATE_TIP := "How often a second the headset makes new depth. Auto starts at 20 and slows if needed.\nLower is cooler and steadier, but the 3D follows fast motion later."

## The Buttons tab's entry for the custom gamepad layout's button mapping.
const CUSTOM_GAMEPAD_LABEL := "Custom Gamepad"

func _name_key(label: String, action: Callable, width: int = 64) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, NAME_KEY_HEIGHT)
	b.add_theme_font_size_override("font_size", 26)
	_make_scroll_friendly(b)
	b.pressed.connect(_on_scroll_friendly_pressed.bind(action))
	return b

var _bind_page := "root"

# The menu's status line (stream figures that keep changing) is a distraction
# on the Buttons tab's pages past the first (naming a profile, the key and
# button pickers), so it shows there only on the first page. Hidden, not only
# see-through: its place goes to the page, whose last row was cut off without it.
func _refresh_status_line() -> void:
	if main._ui_status_label and _current_tab == BUTTONS_TAB:
		main._ui_status_label.visible = _bind_page == "root"

## The category and action pages are choosing a chorded job.
var _bind_chord := false

var _bind_args := ["", "", ""]

## A custom macro was made, changed or deleted on the keyboard: the page that
## shows it is made again. (Not a page someone may be typing on.)
func macros_changed() -> void:
	if _bind_page in ["hand", "chord", "category", "action"]:
		_bind_show.callv([_bind_page] + _bind_args)

func _bind_show(page: String, hand: String = "", control: String = "", category: String = "") -> void:
	if not _bind_box:
		return
	var bb = main.button_bindings
	_bind_page = page
	_bind_args = [hand, control, category]
	_refresh_status_line()
	for ch in _bind_box.get_children():
		_bind_box.remove_child(ch)
		ch.queue_free()
	bb.buttons.clear()
	bb.enabled_button = null
	var hand_name := Localization.t("Right Controller" if hand == "right" else "Left Controller")
	match page:
		"root":
			var r1 := _bind_row()
			bb.enabled_button = _bind_btn(r1, "Custom Buttons", "On" if bb.enabled else "Off",
				"Off: every button does its original job. Your own layout is kept for when you turn this on.\nGamepad and Keyboard+Mouse modes use the buttons their own way.", bb.toggle_enabled)
			_bind_btn(r1, "Reset Buttons", "", "Reset the custom buttons, Keyboard+Mouse keys or gamepad layout.\nYou can save a profile first.", _bind_show.bind("confirm_reset"))
			_bind_btn(r1, "Profiles", bb.current_profile if bb.current_profile != "" else "None",
				"Save the current buttons as a named profile, or load, update or delete a saved one.", _bind_show.bind("profiles"))
			var r2 := _bind_row()
			# What the page is for, not a list of the buttons on it.
			_bind_btn(r2, "Left Controller", "Desktop Buttons", "Choose what the left controller's buttons do while pointing at the PC.\nDoes not apply in Game Controller mode.", _bind_show.bind("hand", "left"))
			_bind_btn(r2, "Right Controller", "Desktop Buttons", "Choose what the right controller's buttons do while pointing at the PC.\nDoes not apply in Game Controller mode.", _bind_show.bind("hand", "right"))
			# Not "Gamepad Layout" with the Control tab's value under it: the
			# two read the same there and here, and do different things (that
			# one picks a layout, this one opens the custom one's mapping).
			_bind_btn(r2, CUSTOM_GAMEPAD_LABEL, "Button Mapping",
				"Make your own gamepad layout: which gamepad button each Frame button presses.\nUsed while Control > Gamepad Layout is Custom. Saved with your profiles.", _bind_show.bind("pad"))
			_bind_btn(r2, "Game Keys", "Keyboard+Mouse", "Choose which key each control presses in Game Controller's Keyboard+Mouse mode.\nSaved with your profiles.", _bind_show.bind("game"))
			_widen_translated([r1, r2])
		"pad":
			_bind_header(Localization.t("%s (used while Control > Gamepad Layout is Custom)") % Localization.t(CUSTOM_GAMEPAD_LABEL))
			var items := []
			for id in bb.PAD_CONTROL_ORDER:
				items.append([bb.PAD_CONTROLS[id][0], bb.pad_label(id), "Pick the gamepad button this presses.", _bind_show.bind("padbtn", "", id)])
			_bind_grid(items, true)
			var row := _bind_row()
			_bind_btn(row, "Layout In Use", main.settings_controller.GAMEPAD_LAYOUT_LABELS[main.settings.gamepad_layout],
				"Switch Gamepad mode between Standard, Swapped and this Custom layout.", func():
					main.settings_controller.toggle_face_swap()
					_bind_show("pad"))
			_bind_btn(row, "Reset Layout", "", "Back to the standard layout (A=A, bumpers and grips=LB/RB, View=Back, Menu=Start...).", func():
				bb.reset_pad_map()
				_bind_show("pad"))
			_bind_btn(row, "< Back", "", "Go back one page.", _bind_show.bind("root"))
		"padbtn":
			_bind_header(_presses(bb.PAD_CONTROLS[control][0], bb.pad_label(control)))
			var items := []
			for pb in bb.PAD_BUTTONS:
				var flag: int = pb[1]
				items.append([pb[0], "", (Localization.t("Press the gamepad's %s.") % Localization.t(pb[0]) if flag else "This button does nothing."), func():
					bb.set_pad_button(control, flag)
					_bind_show("pad")])
			# Or a key on the PC's keyboard (F8 for a microphone...).
			items.append(["Keyboard Key...", "", "Press a key on the PC's keyboard instead\n(the rest of the controller stays a gamepad).", _bind_show.bind("padkey", "", control)])
			_bind_grid(items)
			_bind_back(_bind_show.bind("pad"))
		"padkey":
			_bind_header_row(_presses(bb.PAD_CONTROLS[control][0], bb.pad_label(control)),
				[["< Back", "Go back one page.", _bind_show.bind("padbtn", "", control)]])
			_bind_key_picker(control, func(code: int):
				bb.set_pad_key(control, code)
				_bind_show.call_deferred("pad"))
		"game":
			_bind_header("Game Keys (Keyboard+Mouse mode)")
			var items := []
			for id in bb.GAME_CONTROL_ORDER:
				items.append([bb.GAME_CONTROLS[id][0], bb.game_key_label(id), "Pick the key this control presses.", _bind_show.bind("gamekey", "", id)])
			_bind_grid(items, true)
			var row := _bind_row()
			_bind_btn(row, "Reset Game Keys", "", "Back to the default game keys (WASD, Space, R, E, F...).", func():
				bb.reset_game_keys()
				_bind_show("game"))
			_bind_btn(row, "< Back", "", "Go back one page.", _bind_show.bind("root"))
		"gamekey":
			_bind_header_row(_presses(bb.GAME_CONTROLS[control][0], bb.game_key_label(control)), [
				["< Back", "Go back one page.", _bind_show.bind("game")],
				["None", "This control presses nothing.", func():
					bb.set_game_key(control, 0)
					_bind_show("game")],
			])
			_bind_key_picker(control)
		"confirm_reset":
			_bind_header("Reset what?  (Save a profile first to keep what you have now.)")
			var row := _bind_row()
			_bind_btn(row, "Save Profile First", "", "Save what you have now as a profile, then come back here.", func():
				_profile_name_text = bb.next_profile_name()
				_after_profile_save = "confirm_reset"
				_bind_show("name"))
			_bind_btn(row, "Cancel", "", "Keep everything as it is.", _bind_show.bind("root"))
			var row2 := _bind_row()
			_bind_btn(row2, "Reset Custom Buttons", "", "Only the desktop buttons (Left/Right Controller pages).", func():
				bb.reset_defaults()
				_bind_show("root"))
			_bind_btn(row2, "Reset KBM Keys", "", "Only the Keyboard+Mouse game keys.", func():
				bb.reset_game_keys()
				_bind_show("root"))
			_bind_btn(row2, "Reset Gamepad Layout", "", "Only the custom gamepad layout.", func():
				bb.reset_pad_map()
				_bind_show("root"))
			_bind_btn(row2, "Reset All", "", "All three at once.", func():
				bb.reset_defaults()
				bb.reset_pad_map()
				bb.reset_game_keys()
				bb.current_profile = ""
				bb.save()
				_bind_show("root"))
			_widen_translated([row, row2])
		"profiles":
			_bind_header(Localization.t("Button Profiles") + (Localization.t("  (last used: %s)") % bb.current_profile if bb.current_profile != "" else ""))
			var items := []
			items.append(["+ Save as New", "", "Save the current buttons as a new profile and name it.", func():
				_after_profile_save = ""
				_profile_name_text = bb.next_profile_name()
				_bind_show("name")])
			items.append([bb.DEFAULT_PROFILE, "", "Nightfall's own buttons, game keys and gamepad layout.\nLoads at once; your saved profiles stay.", func():
				bb.load_default_profile()
				_bind_show("root")])
			for pname in bb.profile_names():
				items.append([String(pname), "", "Load, update or delete this profile.", _bind_show.bind("profile", "", String(pname))])
			_bind_grid(items)
			_bind_back(_bind_show.bind("root"))
		"profile":
			_bind_header(Localization.t("Profile: %s") % control)
			var row := _bind_row()
			_bind_btn(row, "Load", "", "Use this profile's buttons now.", func():
				bb.load_profile(control)
				_bind_show("root"))
			_bind_btn(row, "Update", "", "Replace this profile with the buttons you have now.", func():
				bb.save_profile(control)
				_bind_show("profiles"))
			_bind_btn(row, Localization.meaning("Delete", "profile"), "", "Delete this profile.", _bind_show.bind("confirm_delete", "", control))
			_bind_back(_bind_show.bind("profiles"))
		"confirm_delete":
			_bind_header(Localization.t("Delete profile \"%s\"?") % control)
			var row := _bind_row()
			_bind_btn(row, "Yes, Delete", "", "Delete it for good.", func():
				bb.delete_profile(control)
				_bind_show("profiles"))
			_bind_btn(row, "Cancel", "", "Keep it.", _bind_show.bind("profile", "", control))
		"name":
			_name_label = _bind_header(Localization.t("Name: %s") % (_profile_name_text + "_"))
			# Four rows of keys, with the editing keys and Save/Cancel in
			# columns beside them, so the whole page fits above the menu's
			# status line and grab bar (a fifth row ran into them).
			var split := HBoxContainer.new()
			split.add_theme_constant_override("separation", 18)
			split.alignment = BoxContainer.ALIGNMENT_CENTER
			split.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_bind_box.add_child(split)
			var keys_box := VBoxContainer.new()
			keys_box.add_theme_constant_override("separation", 6)
			keys_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			split.add_child(keys_box)
			var edit_box := VBoxContainer.new()
			edit_box.add_theme_constant_override("separation", 6)
			edit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			split.add_child(edit_box)
			_bind_name_keys(keys_box, edit_box)
			var row := VBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			split.add_child(row)
			var save_key := _name_key("Save", func():
				var pname := _profile_name_text.strip_edges()
				if pname.is_empty():
					return
				if bb.has_profile(pname):
					_bind_show("confirm_overwrite", "", pname)
					return
				bb.save_profile(pname)
				_bind_show(_take_after_save()), 170)
			save_key.custom_minimum_size.y = NAME_KEY_HEIGHT * 2 + 6
			_set_button_tooltip(save_key, "Save the current buttons under this name.")
			row.add_child(save_key)
			var cancel_key := _name_key("Cancel", func(): _bind_show(_take_after_save()), 170)
			cancel_key.custom_minimum_size.y = NAME_KEY_HEIGHT * 2 + 6
			_set_button_tooltip(cancel_key, "Don't save.")
			row.add_child(cancel_key)
		"confirm_overwrite":
			_bind_header(Localization.t("\"%s\" already exists. Replace it?") % control)
			var row := _bind_row()
			_bind_btn(row, "Replace", "", "Overwrite it with the current buttons.", func():
				bb.save_profile(control)
				_bind_show(_take_after_save()))
			_bind_btn(row, "Rename", "", "Pick a different name.", _bind_show.bind("name"))
		"hand":
			_bind_chord = false
			_bind_header(Localization.t("%s  (trigger = left click)") % hand_name)
			var items := []
			for c in ButtonBindings.CONTROL_ORDER:
				if ButtonBindings.CONTROLS[c][1] == hand:
					items.append([ButtonBindings.CONTROLS[c][0], bb.label_for(c), "Choose what this button does.", _bind_show.bind("category", hand, c)])
			# The grip is Chord or Right Click; with Chord, its page.
			var grip_mode: String = bb.grip_mode(hand)
			items.append(["Grip", ButtonBindings.GRIP_LABELS[grip_mode],
				"Chord: hold the grip and the other buttons do the jobs you set under Chord.\nRight Click: the grip right-clicks, as the bumper does.", func():
					bb.set_grip_mode(hand, ButtonBindings.GRIP_RIGHT_CLICK if grip_mode == ButtonBindings.CHORD else ButtonBindings.CHORD)
					_bind_show("hand", hand)])
			if grip_mode == ButtonBindings.CHORD:
				items.append(["Chord", "Grip + Button",
					"What each button does while the grip is held. A button you don't set does its own job.", _bind_show.bind("chord", hand), CHORD_COLOR])
			_bind_grid(items, true)
			_bind_back(_bind_show.bind("root"))
		"chord":
			_bind_chord = true
			_bind_header(Localization.t("%s: with the grip held (Chord)") % hand_name)
			var items := []
			var chorded: Array = [ButtonBindings.trigger_control(hand)]
			for c in ButtonBindings.CONTROL_ORDER:
				if ButtonBindings.CONTROLS[c][1] == hand:
					chorded.append(c)
			for c in chorded:
				items.append([ButtonBindings.control_name(c), bb.chord_label(c),
					Localization.t("Choose what this does while the grip is held.") + ("" if bb.chord_is_set(c) else "\n" + Localization.t("Now: the same as without the grip held.")),
					_bind_show.bind("category", hand, c), CHORD_COLOR])
			_bind_grid(items, true, CHORD_COLOR)
			_bind_back(_bind_show.bind("hand", hand))
		"category":
			var back_page := "chord" if _bind_chord else "hand"
			if _bind_chord:
				_bind_header(Localization.t("%s  (now: %s)") % [hand_name + ": " + _bind_control(control), Localization.t(bb.chord_label(control))])
			else:
				_bind_header(Localization.t("%s  (now: %s)") % [hand_name + ": " + _bind_control(control), Localization.t(bb.label_for(control))])
			var items := []
			items.append(["All", "", "Show every choice.", _bind_show.bind("action", hand, control, "all")])
			for cat in ButtonBindings.CATEGORIES:
				items.append([cat[1], "", Localization.t("Show the %s choices.") % Localization.t(cat[1]), _bind_show.bind("action", hand, control, cat[0])])
			items.append(["None", "", "This button does nothing while the grip is held." if _bind_chord else "This button does nothing.", func():
				if _bind_chord:
					bb.set_chord_binding(control, "none")
				else:
					bb.set_binding(control, "none")
				_bind_show(back_page, hand)])
			# Any key, from the same key picker as the gamepad layout and Game Keys.
			items.insert(1, ["Keyboard Key...", "", "Press any key on the PC's keyboard: letters, numbers,\nF1 to F12, the Windows key...", _bind_show.bind("deskkey", hand, control)])
			if _bind_chord:
				items.append(["Its Own Job", "", "With the grip held, this does what it does without it.", func():
					bb.clear_chord_binding(control)
					_bind_show("chord", hand)])
			_bind_grid(items)
			_bind_back(_bind_show.bind(back_page, hand))
		"deskkey":
			var done_page := "chord" if _bind_chord else "hand"
			var now_label: String = bb.chord_label(control) if _bind_chord else bb.label_for(control)
			_bind_header_row(Localization.t("%s presses: %s") % [hand_name + ": " + _bind_control(control), Localization.t(now_label)],
				[["< Back", "Go back one page.", _bind_show.bind("category", hand, control)]])
			_bind_key_picker(control, func(code: int):
				if _bind_chord:
					bb.set_chord_binding(control, ButtonBindings.key_action(code))
				else:
					bb.set_binding(control, ButtonBindings.key_action(code))
				_bind_show.call_deferred(done_page, hand))
		"action":
			var cat_label := "All" if category == "all" else category
			for cat in ButtonBindings.CATEGORIES:
				if cat[0] == category:
					cat_label = cat[1]
			_bind_header("%s: %s  -  %s" % [hand_name, _bind_control(control), Localization.t(cat_label)])
			# Four to a row, wider, so the longer names can be read; a
			# row per kind of action (ButtonBindings.CATEGORY_ROWS).
			if category == "macros" and CustomMacros.is_empty():
				_bind_header("None yet. Make one on the keyboard: Expand > Win > Custom.")
			for ids in ButtonBindings.category_rows(category):
				var row := _bind_row()
				for id in ids:
					var entry: Array = ButtonBindings.action_entry(id)
					var now_id: String = bb.chord_action(control) if _bind_chord else String(bb.bindings.get(control, ""))
					var mark := " *" if now_id == id else ""
					var b := _bind_btn(row, Localization.t(entry[0]) + mark, "", ButtonBindings.action_tip(id), func():
						if _bind_chord:
							bb.set_chord_binding(control, id)
							_bind_show("chord", hand)
						else:
							bb.set_binding(control, id)
							_bind_show("hand", hand))
					b.custom_minimum_size.x = ACTION_BTN_WIDTH
					# Any name someone typed; and in All, four long names side by
					# side made the whole menu wider than its picture.
					if category == "all" or id.begins_with(CustomMacros.ACTION_PREFIX):
						b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_bind_back(_bind_show.bind("category", hand, control), 4)
	refresh_ui_buttons()

func _build_tab_buttons(parent: HBoxContainer) -> void:
	for definition in MenuSchema.get_tab_buttons():
		var button := Button.new()
		button.text = definition["label"]
		_set_button_tooltip(button, definition["tooltip"])
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(160, 60)
		button.add_theme_font_size_override("font_size", 22)
		# Same margins as the tab styles switch_tab() applies, from the start.
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1, 0.12 if state != "normal" and state != "disabled" else 0.04)
			sb.set_corner_radius_all(16)
			sb.set_content_margin_all(12)
			button.add_theme_stylebox_override(state, sb)
		button.add_theme_color_override(
			"font_color",
			Color(1, 1, 1, 1.0) if definition["index"] == 0 else Color(1, 1, 1, 0.5)
		)
		button.visible = definition["visible"]
		button.disabled = definition["disabled"]
		button.modulate.a = definition["alpha"]
		set(definition["field"], button)
		parent.add_child(button)
		button.button_down.connect(switch_tab.bind(definition["index"]))
		if definition["index"] == BUTTONS_TAB:
			# Pressing the tab always lands on its front page, also from one
			# of its own sub-pages (a controller's buttons, a picker...).
			button.button_down.connect(_bind_show.bind("root"))

func _build_menu_tab(
	parent: VBoxContainer,
	schema: Dictionary,
	value_overrides: Dictionary = {}
) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = schema["node_name"]
	tab.add_theme_constant_override("separation", 0)
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.visible = schema["id"] == &"display"
	parent.add_child(tab)

	var scrollable: bool = schema.get("scrollable", false)
	var content: VBoxContainer = _build_scroll_page(tab) if scrollable else tab
	tab.set_meta("content", content)
	var rows: Array = schema["rows"]
	for row_index in rows.size():
		var row_schema: Dictionary = rows[row_index]
		# A row whose options are all hidden on this device (for example the
		# Steam Frame-only rows elsewhere, or Input on the Frame) takes its
		# title and gap with it. The buttons are still created: code holds them.
		var row_used := false
		for option in row_schema["options"]:
			if option["visible"]:
				row_used = true
		if row_index > 0:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 20)
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gap.visible = row_used
			content.add_child(gap)
		if row_schema.has("title"):
			var row_title := _make_section_title(row_schema["title"])
			row_title.visible = row_used
			content.add_child(row_title)
		var row := HBoxContainer.new()
		row.visible = row_used
		row.name = row_schema["node_name"]
		row.add_theme_constant_override("separation", 12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(row)
		for option in row_schema["options"]:
			var field: StringName = option["field"]
			var value: String = value_overrides.get(field, option["value"])
			var button := make_option_btn(option["label"], value)
			_set_button_tooltip(button, option["tooltip"])
			button.visible = option["visible"]
			button.disabled = option["disabled"]
			main.set(field, button)
			row.add_child(button)
			if option.get("slider", false):
				button.set_meta("slider_steps", int(option.get("steps", 20)))
				_make_slider(button, option)
				continue
			if scrollable:
				_make_scroll_friendly(button)
			_connect_menu_action(button, option, scrollable)
	return tab

# Settings page body: fills the menu below the top row (switch_tab() hides
# the tab bar, status line and grab bar) and scrolls content of any height.
# Scrolling works by pressing and dragging anywhere on the page (as on the
# Quest home screen) or with the scrollbar.
func _build_scroll_page(tab: VBoxContainer, top_margin: int = 12) -> VBoxContainer:
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	# The scroll bar at the menu's right edge. It lies over the page (the page
	# keeps the scroll area's full width), so with no margins either side the
	# rows are centred on the menu (a left margin pushed them right).
	margin.add_theme_constant_override("margin_left", 0)
	margin.add_theme_constant_override("margin_right", 0)
	margin.add_theme_constant_override("margin_top", top_margin)
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab.add_child(margin)

	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "SettingsScroll"
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	# Godot's automatic wheel step is derived from the page size and feels like
	# section paging in this compact menu. A small fixed step behaves like a
	# webpage/document while pointer dragging remains pixel-continuous.
	_settings_scroll.scroll_vertical_custom_step = 24.0
	# Pointer dragging is implemented below so it also works with the XR ray's
	# synthesized mouse events. Prevent ScrollContainer's own touch drag from
	# simultaneously changing the same value and rebasing the next gesture.
	_settings_scroll.scroll_deadzone = 1000000
	_settings_scroll.follow_focus = false
	# Clips, so rows slide under the page's top edge. Upstream turned this off
	# because the clip box came out flipped (cutting off the bottom of the page)
	# where the menu is drawn straight into the headset's picture with OpenGL.
	# Here the menu is drawn into a picture of its own first (layer_alpha.gd),
	# and the Frame draws with Vulkan.
	_settings_scroll.clip_contents = true
	var bar := _settings_scroll.get_v_scroll_bar()
	bar.value_changed.connect(func(_value): _cull_settings_page.call_deferred())
	bar.changed.connect(func(): _cull_settings_page.call_deferred())
	margin.add_child(_settings_scroll)
	_style_scroll_bar(_settings_scroll.get_v_scroll_bar())

	var content := VBoxContainer.new()
	content.name = "SettingsContent"
	content.add_theme_constant_override("separation", 0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Stops presses on empty space here, so this page (not the
	# ScrollContainer's own touch handling) owns drag scrolling.
	content.mouse_filter = Control.MOUSE_FILTER_STOP
	content.gui_input.connect(_on_scroll_drag_input)
	_settings_scroll.add_child(content)
	return content

## The scroll bar's width to point at; it is drawn narrower (SCROLL_BAR_DRAWN),
## at the right of that, so it is easier to take hold of than it looks.
const SCROLL_BAR_W := 28
const SCROLL_BAR_DRAWN := 14
## Advanced Settings reaches down to SETTINGS_BOTTOM_MARGIN_PX from the menu's
## edge, where the menu's rounded corner (32) already cuts in at the sides, so
## its bar is drawn this much shorter at the bottom.
const SCROLL_BAR_LIFT := 12
func _style_scroll_bar(bar: VScrollBar, lift: int = 0) -> void:
	bar.custom_minimum_size = Vector2(SCROLL_BAR_W, 0)
	var track := StyleBoxFlat.new()
	track.expand_margin_left = -float(SCROLL_BAR_W - SCROLL_BAR_DRAWN)
	track.expand_margin_bottom = -float(lift)
	track.bg_color = Color(1, 1, 1, 0.04)
	track.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for state in [["grabber", 0.22], ["grabber_highlight", 0.4], ["grabber_pressed", 0.55]]:
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color(1, 1, 1, state[1])
		grabber.set_corner_radius_all(7)
		grabber.expand_margin_left = -float(SCROLL_BAR_W - SCROLL_BAR_DRAWN)
		grabber.expand_margin_bottom = -float(lift)
		bar.add_theme_stylebox_override(state[0], grabber)

func _make_section_title(text: String) -> Label:
	var title := Label.new()
	title.text = text
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(0, 36)
	title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return title

# A button on a scrolling page acts on release rather than press, so a press
# that turns into a drag can scroll the page without changing the setting.
func _make_scroll_friendly(button: Button) -> void:
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.gui_input.connect(_on_scroll_drag_input)
	# The pointer hover pass draws hover by rectangle; this keeps buttons
	# scrolled out of view from lighting up or showing tooltips.
	button.set_meta(&"nightfall_clip", _settings_scroll)

# gui_input runs before the button's own handling, so on release the drag flag
# is still set when _on_scroll_friendly_pressed() checks it.
func _on_scroll_drag_input(event: InputEvent) -> void:
	if not _settings_scroll:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_scroll_drag_start_y = event.global_position.y
			_scroll_drag_last_y = event.global_position.y
			_scroll_drag_pending_travel = 0.0
			_scroll_dragged = false
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var step: float = event.global_position.y - _scroll_drag_last_y
		_scroll_drag_last_y = event.global_position.y
		if not _scroll_dragged:
			_scroll_drag_pending_travel = event.global_position.y - _scroll_drag_start_y
		if not _scroll_dragged and absf(_scroll_drag_pending_travel) >= SCROLL_DRAG_THRESHOLD_PX:
			_scroll_dragged = true
			clear_tooltip()
		if _scroll_dragged:
			# Apply the threshold-crossing motion once, then use relative steps.
			# Relative motion makes repeated swipes continue exactly where the
			# previous one stopped instead of jumping to an old absolute baseline.
			var movement := _scroll_drag_pending_travel if _scroll_drag_pending_travel != 0.0 else step
			_scroll_drag_pending_travel = 0.0
			var bar := _settings_scroll.get_v_scroll_bar()
			var maximum := maxi(int(ceil(bar.max_value - bar.page)), 0)
			_settings_scroll.scroll_vertical = clampi(
				_settings_scroll.scroll_vertical - int(movement), 0, maximum)
			_settings_scroll.accept_event()

const MUTED_COLOR := Color(1.0, 0.42, 0.38, 1.0)
var _mute_btn: Button

func _stream_muted() -> bool:
	return main.settings != null and main.settings.audio_boost_db <= -60

## Exit's two looks (normal, hover), kept so its lower-left corner can change.
var _exit_styles: Array = []

## The rounded lower-left corner belongs to whichever button is the left end
## of the top-right group: Muted while it is shown, otherwise Exit. With both
## rounded, a wedge of the panel showed between them.
func _shape_exit_corner() -> void:
	var exit_is_left_end: bool = _mute_btn == null or not _mute_btn.visible
	for style in _exit_styles:
		(style as StyleBoxFlat).set_corner_radius(CORNER_BOTTOM_LEFT, 32 if exit_is_left_end else 0)

## Called whenever the stream volume changes.
func refresh_mute_indicator() -> void:
	if _mute_btn:
		var show: bool = _stream_muted() and main.get("device_is_steam_frame") == true
		if _mute_btn.visible != show:
			_mute_btn.visible = show
			_shape_exit_corner()
			# The pointer's list of menu buttons is rebuilt on tab changes.
			var ui_root = main.get_node_or_null("%UIRoot")
			if ui_root and main.xr_interaction:
				var ui_buttons = []
				_collect_buttons(ui_root, ui_buttons)
				main.xr_interaction.populate_ui_buttons(ui_buttons)

## The menu pages whose option buttons a voice command may press (VoiceMenu).
## Shows or hides one row of a page with its title and the gap above it, and
## its buttons (a hidden button is out of voice commands' reach). Advanced
## Settings > Legacy Options uses it for the Legacy section.
func set_section_shown(row_name: StringName, shown: bool, page: Control = null) -> void:
	if page == null:
		page = _tab_settings
	if page == null:
		return
	var content: Node = page.get_meta("content", page)
	var row: Node = content.get_node_or_null(NodePath(String(row_name)))
	if row == null:
		return
	row.visible = shown
	for button in row.get_children():
		button.visible = shown
	var i := row.get_index()
	for k in [i - 1, i - 2]:
		if k >= 0 and not (content.get_child(k) is HBoxContainer):
			content.get_child(k).visible = shown

func voice_menu_roots() -> Array:
	var roots := []
	# Screens too (its Monitors, Virtual and Grid Mode buttons).
	for page in [_tab_display, _tab_stream, _tab_control, _tab_ai3d, _tab_picture, _tab_monitors, _tab_settings]:
		if page:
			roots.append(page)
	return roots

## Voice commands: the menu, open at a tab or page. False when this build
## has no such page.
func open_page_by_voice(page: int) -> bool:
	var control = {0: _tab_display, 1: _tab_stream, 2: _tab_control, 3: _tab_ai3d, 4: _tab_picture,
		5: _tab_monitors, SETTINGS_TAB: _tab_settings, BUTTONS_TAB: _tab_buttons}.get(page, null)
	if page == CONNECTION_PAGE:
		control = _connection
	elif page == HEADSET_PAGE:
		control = _headset if _headset != null and _headset.shown() else null
	if control == null:
		return false
	main.show_menu_in_view()
	if page in [SETTINGS_TAB, CONNECTION_PAGE, HEADSET_PAGE]:
		if _current_tab != page:
			_toggle_page(page)
	else:
		switch_tab(page)
	return true

## Voice commands: Advanced Settings with one of its lists open.
func open_settings_list_by_voice(which: String) -> void:
	open_page_by_voice(SETTINGS_TAB)
	match which:
		"voice":
			if _voice_list == null or not _voice_list.visible or _voice_list_language != Localization.current():
				on_voice_commands_pressed()
		"licenses":
			if _licences == null or not _licences.visible:
				on_licences_pressed()
		"language":
			if _language_grid and not _language_grid.get_parent().visible:
				on_language_pressed()
	# The page has only just been opened (and scrolled to the top), so its
	# layout settles over the next frames: scroll to the list after that.
	for i in 3:
		await main.get_tree().process_frame
	match which:
		"voice":
			_reveal_voice_list()
		"licenses":
			_reveal_licences()
	_cull_settings_page()

## Logs the Advanced Settings page's width against the room it has, with
## the widest row, so a row that pushes the page off center shows in the log.
func _log_settings_width() -> void:
	if not _settings_scroll or not is_instance_valid(_settings_scroll):
		return
	var content := _settings_scroll.get_child(0) as Control
	var widest := ""
	var widest_w := 0.0
	for child in content.get_children():
		if child is Control and child.visible and child.get_combined_minimum_size().x > widest_w:
			widest_w = child.get_combined_minimum_size().x
			widest = child.name
	main._log("[MENU] Advanced Settings page %d px wide in %d px of room (widest: %s, %d px)" % [content.size.x, _settings_scroll.size.x, widest, widest_w])

## Voice commands on the Screens tab: Apply, Save, and the layout cards
## ("next layout", "layout 2"). Returns the popup text.
func voice_screens_action(id: String, n: int) -> String:
	if main._ui_apply_preset_btn == null:
		return ""
	update_monitor_tab()
	match id:
		"layout_apply", "layout_save":
			var button: Button = main._ui_apply_preset_btn if id == "layout_apply" else main._ui_save_preset_btn
			if button.disabled:
				return Localization.t("The PC's streaming host doesn't offer its monitors to choose from.")
			if id == "layout_apply":
				_on_apply_preset_pressed()
				return Localization.t("Screen layout applied.")
			_on_save_preset_pressed()
			return Localization.t("Screen layout saved.")
	var cards: Array = []
	for card in _preset_row.get_children():
		if card is Button:
			cards.append(card)
	if cards.is_empty():
		return Localization.t("No layouts for this many screens.")
	var at := -1
	for i in cards.size():
		if String(cards[i].get_meta(&"preset_id", "")) == String(main._staged_preset_id):
			at = i
	var pick := (at + 1) % cards.size() if id == "layout_next" else n - 1
	if pick < 0 or pick >= cards.size():
		return Localization.t("There are %d layouts for this many screens.") % cards.size()
	if cards[pick].disabled:
		return Localization.t("The PC's streaming host doesn't offer its monitors to choose from.")
	cards[pick].button_down.emit()
	return Localization.t("Layout %d of %d.") % [pick + 1, cards.size()]

## Presses a menu option button the way a click does (voice commands). Most
## act when pressed down; the ones on scrolling pages act on release.
func press_option(button: Button) -> void:
	if button.button_down.get_connections().size() > 0:
		button.button_down.emit()
	else:
		button.pressed.emit()

## The Buttons tab's front page again (after a voice command loaded a profile
## or switched Custom Buttons).
func refresh_buttons_tab() -> void:
	if _bind_box:
		_bind_show("root")

func _on_scroll_friendly_pressed(callable: Callable) -> void:
	if _scroll_dragged:
		return
	callable.call()

func _connect_menu_action(button: Button, option: Dictionary, on_release: bool = false) -> void:
	var target := _menu_action_target(option["target"])
	var action: StringName = option["action"]
	if target == null or not target.has_method(action):
		push_error("Invalid menu action %s.%s" % [option["target"], action])
		return
	if on_release:
		button.pressed.connect(_on_scroll_friendly_pressed.bind(Callable(target, action)))
	else:
		button.button_down.connect(Callable(target, action))

func _menu_action_target(target: StringName) -> Object:
	match target:
		MenuSchema.TARGET_UI:
			return self
		MenuSchema.TARGET_SETTINGS:
			return main.settings_controller
		MenuSchema.TARGET_SCREEN:
			return main.screen_manager
		MenuSchema.TARGET_CONTROLLER:
			return main.controller_mapper
	return null

func make_option_btn(label_text: String, value_text: String) -> Button:
	var btn = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	_init_option_text(btn, label_text, value_text)
	btn.add_theme_font_size_override("font_size", 26)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	btn.add_theme_stylebox_override("normal", main._btn_style)
	btn.add_theme_stylebox_override("hover", main._btn_hover)
	var pressed_style = main._btn_hover.duplicate()
	pressed_style.bg_color = Color(1, 1, 1, 0.18)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	btn.custom_minimum_size = Vector2(250, 132)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn

# Shorter variant of make_option_btn() for the Monitors tab, which packs 3
# rows into the same vertical budget every other tab spends on 2 (132px each)
# - smaller font/margins so a "Label\nValue" pair still fits legibly at ~64px.
func make_compact_option_btn(label_text: String, value_text: String) -> Button:
	var btn = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	_init_option_text(btn, label_text, value_text)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var style = main._btn_style.duplicate()
	style.set_content_margin_all(8)
	btn.add_theme_stylebox_override("normal", style)
	var hover = main._btn_hover.duplicate()
	hover.set_content_margin_all(8)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed_style = hover.duplicate()
	pressed_style.bg_color = Color(1, 1, 1, 0.18)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	btn.custom_minimum_size = Vector2(150, 64)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn

# Single-line pure-action button (Apply/Save/Remove) - unlike make_option_btn's
# buttons, these have no persistent value to show, so "Label\nLabel" would
# just be redundant text.
func make_action_btn(text: String) -> Button:
	var btn = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = text
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var style = main._btn_style.duplicate()
	style.set_content_margin_all(8)
	btn.add_theme_stylebox_override("normal", style)
	var hover = main._btn_hover.duplicate()
	hover.set_content_margin_all(8)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed_style = hover.duplicate()
	pressed_style.bg_color = Color(1, 1, 1, 0.18)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	btn.custom_minimum_size = Vector2(110, 64)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn

func _collect_buttons(node: Control, result: Array):
	if node is Button:
		var btn: Button = node
		var norm = btn.get_meta("dual_hover_norm") if btn.has_meta("dual_hover_norm") else null
		if norm == null:
			norm = btn.get_theme_stylebox("normal")
			btn.set_meta("dual_hover_norm", norm)
		var hover = btn.get_theme_stylebox("hover")
		btn.set_meta("dual_hover_hover", hover)
		result.append({"btn": btn, "norm": norm, "hover": hover})
	for i in range(node.get_child_count()):
		var ch = node.get_child(i)
		if ch is Control:
			_collect_buttons(ch, result)

func refresh_ui_buttons():
	var root = main.get_node("%UIRoot")
	var btns = []
	_collect_buttons(root, btns)
	main.xr_interaction.populate_ui_buttons(btns)

# Option buttons show "Label\nValue". Both halves are kept in English as
# metadata and translated whenever the text is composed, so a language change
# only has to recompose (see retranslate()).
func _init_option_text(btn: Button, label_text: String, value_text: String) -> void:
	btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	btn.set_meta(OPTION_LABEL_META, label_text)
	btn.set_meta(OPTION_VALUE_META, value_text)
	_compose_option_text(btn)

# An option with no value (an action such as Save Log) shows its label alone.
func _compose_option_text(btn: Button) -> void:
	var label := Localization.t(btn.get_meta(OPTION_LABEL_META, ""))
	var value: String = btn.get_meta(OPTION_VALUE_META, "")
	btn.text = label if value.is_empty() else label + "\n" + Localization.t(value)

# --- Slider buttons (Steam Frame: Curve, Glow, Volume, Separation, Convergence) ---
# An option button you drag across (or click at a spot) to set 0-100. A blue
# bar along the bottom shows the value. While dragging the action is called
# with commit=false; on release with commit=true (which saves).
const SLIDER_MARGIN := 18.0

func _make_slider(btn: Button, option: Dictionary) -> void:
	btn.set_meta("slider", true)
	btn.set_meta("slider_value", -1)
	if int(option.get("detent", -1)) >= 0:
		btn.set_meta("slider_detent", int(option["detent"]))
	var track := ColorRect.new()
	track.name = "SliderTrack"
	track.color = SLIDER_TRACK_COLOR
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(track)
	var fill := ColorRect.new()
	fill.name = "SliderFill"
	fill.color = SLIDER_FILL_COLOR
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(fill)
	btn.resized.connect(_layout_slider.bind(btn))
	var target := _menu_action_target(option["target"])
	var action: StringName = option["action"]
	if target == null or not target.has_method(action):
		push_error("Invalid slider action %s.%s" % [option["target"], action])
		return
	btn.gui_input.connect(_on_slider_input.bind(btn, Callable(target, action)))

func _layout_slider(btn: Button) -> void:
	var track := btn.get_node_or_null("SliderTrack") as ColorRect
	var fill := btn.get_node_or_null("SliderFill") as ColorRect
	if not track or not fill:
		return
	var w := maxf(btn.size.x - SLIDER_MARGIN * 2.0, 1.0)
	var y := btn.size.y - 16.0
	track.position = Vector2(SLIDER_MARGIN, y)
	track.size = Vector2(w, 6.0)
	var v := clampi(int(btn.get_meta("slider_value", 0)), 0, 100)
	fill.position = track.position
	fill.size = Vector2(w * float(v) / 100.0, 6.0)

const SLIDER_FILL_COLOR := Color(0.35, 0.68, 1.0, 0.95)
const SLIDER_TRACK_COLOR := Color(1, 1, 1, 0.12)
const SLIDER_ALERT_COLOR := Color(1.0, 0.27, 0.27, 0.9)

## `value` is the bar's fill, 0-100. `text` replaces the default "NN%" label
## (Volume shows dB, Separation its own percentage). `alert` turns the bar
## red (Volume while muted).
func set_slider_value(btn: Button, value: int, text: String = "", alert: bool = false) -> void:
	if btn == null or not btn.has_meta("slider"):
		return
	value = clampi(value, 0, 100)
	btn.set_meta("slider_value", value)
	btn.set_meta(OPTION_VALUE_META, text if not text.is_empty() else "%d%%" % value)
	_compose_option_text(btn)
	var track := btn.get_node_or_null("SliderTrack") as ColorRect
	var fill := btn.get_node_or_null("SliderFill") as ColorRect
	if track:
		track.color = SLIDER_ALERT_COLOR if alert else SLIDER_TRACK_COLOR
	if fill:
		fill.color = SLIDER_ALERT_COLOR if alert else SLIDER_FILL_COLOR
	_layout_slider(btn)

## Colors: the bar's fill in `c` (call after set_slider_value, which
## puts the usual blue back).
func set_slider_fill(btn: Button, c: Color) -> void:
	var fill := btn.get_node_or_null("SliderFill") as ColorRect if btn else null
	if fill:
		fill.color = Color(c.r, c.g, c.b, 0.95)

## Turns a button made with make_option_btn() into a slider with `steps`
## positions above zero (the menu schema's sliders have 20: 5% apart).
## `detent` (0-100, the bar's fill) marks the default value, which is easier to land on.
func make_slider_btn(btn: Button, target: StringName, action: StringName, steps: int = 20, detent: int = -1) -> void:
	btn.set_meta("slider_steps", steps)
	_make_slider(btn, {"target": target, "action": action, "detent": detent})

# Steps are small targets for a pointer at arm's length (a third of a degree),
# and letting go of the trigger nudges the aim. So: the value you are on holds
# until the pointer clearly leaves it, a slider's default value catches the
# pointer from further away, and a change in the last moment before the
# trigger is released is taken back.
const SLIDER_STICK := 0.8          # steps the pointer must move to leave a value
const SLIDER_DETENT_REACH := 0.85  # steps either side that land on the default
const SLIDER_RELEASE_GUARD_MS := 180

func _slider_value_at(btn: Button, x: float) -> int:
	var w := maxf(btn.size.x - SLIDER_MARGIN * 2.0, 1.0)
	var steps := float(maxi(int(btn.get_meta("slider_steps", 20)), 1))
	var at := clampf((x - SLIDER_MARGIN) / w, 0.0, 1.0) * steps
	var pick := roundf(at)
	var detent := int(btn.get_meta("slider_detent", -1))
	if detent >= 0:
		var detent_step := roundf(detent * steps / 100.0)
		if absf(at - detent_step) < SLIDER_DETENT_REACH:
			pick = detent_step
	var current := int(btn.get_meta("slider_value", -1))
	if current >= 0 and btn.get_meta("slider_dragging", false):
		var current_step := roundf(current * steps / 100.0)
		if pick != current_step and absf(at - current_step) < SLIDER_STICK:
			pick = current_step
	return int(round(pick * 100.0 / steps))

func _on_slider_input(event: InputEvent, btn: Button, action: Callable) -> void:
	if btn.disabled:
		btn.set_meta("slider_dragging", false)
		return
	var now := Time.get_ticks_msec()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# A press goes straight to the spot pointed at (no stickiness yet).
			btn.set_meta("slider_dragging", false)
			var v := _slider_value_at(btn, event.position.x)
			btn.set_meta("slider_dragging", true)
			btn.set_meta("slider_before_change", -1)
			if v != int(btn.get_meta("slider_value", -1)):
				action.call(v, false)
		elif btn.get_meta("slider_dragging", false):
			btn.set_meta("slider_dragging", false)
			var final := int(btn.get_meta("slider_value", 0))
			var before := int(btn.get_meta("slider_before_change", -1))
			if before >= 0 and now - int(btn.get_meta("slider_changed_ms", 0)) < SLIDER_RELEASE_GUARD_MS:
				final = before # the release jolted it off the value you had
			action.call(final, true)
	elif event is InputEventMouseMotion and btn.get_meta("slider_dragging", false):
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var v := _slider_value_at(btn, event.position.x)
			var current := int(btn.get_meta("slider_value", -1))
			if v != current:
				btn.set_meta("slider_before_change", current)
				btn.set_meta("slider_changed_ms", now)
				action.call(v, false)

func update_option_btn(btn: Button, value: String):
	if btn == null or not btn.has_meta(OPTION_LABEL_META) or btn.has_meta("slider"):
		return
	# Steam Frame: Quality has four choices that differ too much for one
	# tooltip, so the tooltip is the one for the choice now showing. Set here,
	# before the early return below, because the menu is built before it is
	# known whether this build can make depth on the headset (which left the
	# tooltip saying "made by Nightfall Frame Meteor on your PC" for every choice).
	# (Asked for by name: the menu tests drive this with a stand-in for main
	# that has neither property.)
	if main.get("device_is_steam_frame") == true and btn == main.get("_ui_3d_btn"):
		_set_button_tooltip(btn, FRAME_DEPTH_METEOR_OFF_TIP if _meteor_without_depth() else frame_depth_quality_tip(value))
	# Head Lock's three choices likewise.
	if main.get("device_is_steam_frame") == true and btn == main.get("_ui_voice_commands_btn") and MenuSchema.VOICE_COMMANDS_TIPS.has(value):
		_set_button_tooltip(btn, MenuSchema.VOICE_COMMANDS_TIPS[value])
	if main.get("device_is_steam_frame") == true and btn == main.get("_ui_logging_btn") and MenuSchema.LOGGING_TIPS.has(value):
		_set_button_tooltip(btn, MenuSchema.LOGGING_TIPS[value])
	if main.get("device_is_steam_frame") == true and btn == main.get("_ui_head_lock_btn") and MenuSchema.HEAD_LOCK_TIPS.has(value):
		_set_button_tooltip(btn, MenuSchema.HEAD_LOCK_TIPS[value])
	# Stream Connection's three choices likewise.
	if main.get("device_is_steam_frame") == true and btn == main.get("_ui_second_link_btn"):
		var link_choice := FrameSecondLink.MODE_LABELS.find(value)
		if link_choice >= 0:
			_set_button_tooltip(btn, FrameSecondLink.tip(link_choice, main.get("is_streaming") == true, _through_meteor()))
	if btn.get_meta(OPTION_VALUE_META, null) == value: return
	btn.set_meta(OPTION_VALUE_META, value)
	_compose_option_text(btn)

func update_codec_btn():
	main.ui_controller.update_option_btn(main._ui_codec_btn, main.codec_labels[main.settings.codec_preference])

func update_ctrl_mode_btn():
	if main._ui_ctrl_mode_btn and main.controller_mapper:
		update_option_btn(main._ui_ctrl_mode_btn, main.controller_mapper.get_mode_label())
		# Amber text while a mode is on, matching the menu title.
		var on: bool = main.controller_mapper.is_active()
		var col := Color(1.0, 0.72, 0.25, 1) if on else Color(1, 1, 1, 0.85)
		main._ui_ctrl_mode_btn.add_theme_color_override("font_color", col)
		main._ui_ctrl_mode_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.8, 0.4, 1) if on else Color(1, 1, 1, 1))
	update_brand_label()

# The menu title also says when a Game Controller mode is on (the VR cursor,
# clicks and custom buttons are all handed to the game then).
static func _page_title(tab: int) -> String:
	match tab:
		SETTINGS_TAB: return "Advanced Settings"
		PCVR_PAGE: return "PCVR Settings"
		CONNECTION_PAGE: return "Connection"
		HEADSET_PAGE: return "Headset"
		COLOR_PAGE: return ColorPickerPage.TITLES[ColorPickerPage.kind]
	return ""

func update_brand_label() -> void:
	if not _brand_label:
		return
	if _page_title(_current_tab) != "":
		_brand_label.text = _page_title(_current_tab)
		_brand_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		return
	var cm = main.controller_mapper
	if cm and cm.is_active():
		_brand_label.text = Localization.t("Nightfall  -  %s Mode Active") % Localization.t("Keyboard+Mouse" if cm.ctrl_type == 2 else "Gamepad")
		_brand_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25, 1))
	else:
		_brand_label.text = "Nightfall"
		_brand_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))

func update_ctrl_type_btn():
	update_brand_label()
	if main._ui_ctrl_type_btn and main.controller_mapper:
		update_option_btn(main._ui_ctrl_type_btn, main.controller_mapper.get_type_label())
		if main._ui_btn_toggle_btn:
			# Alternate Mode only matters for the Quest layouts (and KBM uses it
			# differently); the Frame's gamepad mapping has no alt layer.
			var is_kbm = (main.controller_mapper.ctrl_type == 2) or main.device_is_steam_frame
			main._ui_btn_toggle_btn.disabled = is_kbm
			main._ui_btn_toggle_btn.modulate = Color(1, 1, 1, 0.3) if is_kbm else Color(1, 1, 1, 1)
			if main.device_is_steam_frame:
				main._ui_btn_toggle_btn.visible = false

func update_host_cursor_btn_state():
	if not main._ui_host_cursor_btn:
		return
	var supported = main._host_cursor_toggle_supported
	main._ui_host_cursor_btn.disabled = not supported
	# Steam Frame: only Nightfall's own Polaris host can report the PC cursor,
	# and that lookup is switched off - hide it rather than grey it out.
	if main.device_is_steam_frame:
		main._ui_host_cursor_btn.visible = false
	main._ui_host_cursor_btn.modulate = Color(1, 1, 1, 0.3) if not supported else Color(1, 1, 1, 1)
	update_option_btn(main._ui_host_cursor_btn, "On" if main.host_cursor_visible else "Off")

func update_btn_toggle_btn():
	if main._ui_btn_toggle_btn and main.controller_mapper:
		update_option_btn(main._ui_btn_toggle_btn, main.controller_mapper.btn_toggle_labels[main.controller_mapper.btn_toggle])

func update_primary_btn():
	if main._ui_primary_btn and main.controller_mapper:
		var mapper = main.controller_mapper
		var automatic: bool = not main._is_using_hands and mapper.hand_policy.single_hand >= 0
		update_option_btn(main._ui_primary_btn, mapper.primary_labels[mapper.effective_primary_hand()] + (" (Auto)" if automatic else ""))

func make_indicator_btn(label_text: String, value_text: String) -> Button:
	var btn = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = label_text + ": " + value_text
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.4))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0.7))
	var ind_style = StyleBoxFlat.new()
	ind_style.bg_color = Color(1, 1, 1, 0.0)
	ind_style.set_corner_radius_all(12)
	ind_style.set_content_margin_all(8)
	btn.add_theme_stylebox_override("normal", ind_style)
	var ind_hover = StyleBoxFlat.new()
	ind_hover.bg_color = Color(1, 1, 1, 0.06)
	ind_hover.set_corner_radius_all(12)
	ind_hover.set_content_margin_all(8)
	btn.add_theme_stylebox_override("hover", ind_hover)
	btn.add_theme_stylebox_override("pressed", ind_hover)
	btn.custom_minimum_size = Vector2(140, 36)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn

func update_indicator_btn(btn: Button, label: String, value: String):
	btn.text = label + ": " + value

const STATUS_TEXT_MAX_LEN = 160

func refresh_app_fps() -> void:
	refresh_pcvr_menu()
	if main._ui_status_label and not is_temporary_status_active():
		main._ui_status_label.text = PerformanceTelemetry.status_with_app_fps(
			main._ui_status_label.text, main.telemetry.app_fps)
		if main.stream_manager:
			main._ui_status_label.text += main.stream_manager._depth_status_text()

func set_status(text: String):
	if main._ui_status_label:
		if text.length() > STATUS_TEXT_MAX_LEN:
			text = text.substr(0, STATUS_TEXT_MAX_LEN - 1) + "…"
		main._ui_status_label.text = text

func show_temporary_status(text: String, duration: float = 1.0) -> void:
	if not main._ui_status_label:
		return
	var previous_text: String = str(main._ui_status_label.text)
	_temporary_status_generation += 1
	var generation := _temporary_status_generation
	_temporary_status_active = true
	set_status(text)
	var displayed_text: String = str(main._ui_status_label.text)
	await main.get_tree().create_timer(duration).timeout
	# Preserve any connection/error update that arrived during the confirmation.
	if generation == _temporary_status_generation \
			and main._ui_status_label and main._ui_status_label.text == displayed_text:
		main._ui_status_label.text = previous_text
	if generation == _temporary_status_generation:
		_temporary_status_active = false

func is_temporary_status_active() -> bool:
	return _temporary_status_active

func set_disconnect_visible(vis: bool):
	if main._ui_disconnect_btn:
		main._ui_disconnect_btn.visible = vis
