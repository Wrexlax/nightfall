class_name ScreenShortcutBar
extends RefCounted

const ACTION_SBS: StringName = &"sbs"
const ACTION_PAD: StringName = &"pad"
const ACTION_MENU: StringName = &"menu"
const ACTION_KEYBOARD: StringName = &"keyboard"
const ACTION_MIC: StringName = &"mic"
const ACTION_AI_3D: StringName = &"ai_3d"

const ACTIONS: Array[StringName] = [ACTION_SBS, ACTION_PAD, ACTION_MENU, ACTION_KEYBOARD, ACTION_MIC, ACTION_AI_3D]
# Three each side of the grab bar, left to right.
const VISIBLE_ACTIONS: Array[StringName] = [ACTION_MIC, ACTION_PAD, ACTION_KEYBOARD, ACTION_SBS, ACTION_AI_3D, ACTION_MENU]
const ICONS := {
	ACTION_SBS: preload("res://src/assets/screen_shortcuts/sbs.svg"),
	ACTION_PAD: preload("res://src/assets/screen_shortcuts/pad.svg"),
	ACTION_MENU: preload("res://src/assets/screen_shortcuts/menu.svg"),
	ACTION_KEYBOARD: preload("res://src/assets/screen_shortcuts/keyboard.svg"),
	ACTION_MIC: preload("res://src/assets/screen_shortcuts/mic.svg"),
	ACTION_AI_3D: preload("res://src/assets/screen_shortcuts/ai3d.svg"),
}
# Shown at the microphone icon's top right while audio reaches Meteor.
const LIVE_DOT := preload("res://src/assets/screen_shortcuts/live_dot.svg")
const LIVE_DOT_COLOR := Color(0.32, 0.64, 1.0, 0.95)
const LIVE_DOT_SIZE := 0.32 # of the icon size
const LIVE_DOT_OFFSET := 0.4 # of the icon size, right and up from its centre

# The icons only show while the bar is revealed, over the dark backdrop, so
# idle is a plainly visible grey rather than a faint fade. Hover is near
# white, and active stays blue on hover so toggle state cannot be mistaken
# for a pointer-position effect.
const IDLE_COLOR := Color(1.0, 1.0, 1.0, 0.45)
const HOVER_COLOR := Color(1.0, 1.0, 1.0, 0.9)
const ACTIVE_COLOR := Color(0.32, 0.64, 1.0, 0.9)
const ACTIVE_HOVER_COLOR := ACTIVE_COLOR
# Steam Frame with Icon Backdrop off: no dark panel behind the icons, and the
# fainter colours they had before upstream 0.9 brightened them to stand out on it.
const FRAME_IDLE_COLOR := Color(1.0, 1.0, 1.0, 0.05)
const FRAME_HOVER_COLOR := Color(1.0, 1.0, 1.0, 0.25)
const FRAME_ACTIVE_COLOR := Color(0.32, 0.64, 1.0, 0.40)
const PRIMARY_BAR_COLOR := Color(0.55, 0.78, 1.0)
# A dark rounded panel behind the revealed icons, so the faint white icons
# stay visible against a bright passthrough room (a white wall).
const BACKDROP_COLOR := Color(0.0, 0.0, 0.0, 0.55)
const BACKDROP_PAD_RATIO := 0.0045
const BACKDROP_CORNER := 0.4 # of the panel's height
const BACKDROP_SHADER := preload("res://src/shaders/rounded_rect.gdshader")
const LOCKED_PAD_COLOR := Color(0.55, 0.68, 0.85, 0.30)
const LOCKED_PAD_HOVER_COLOR := Color(0.55, 0.68, 0.85, 0.50)

# All dimensions scale with screen width. The composition viewport uses the
# same normalized layout, so its visuals stay aligned with these hit targets.
const STRIP_WIDTH_RATIO := 0.46
const STRIP_HEIGHT_RATIO := 0.046
const BAR_WIDTH_RATIO := 0.134
const BAR_HEIGHT_RATIO := 0.009
const ICON_SIZE_RATIO := 0.036
const ICON_GAP_RATIO := 0.014
const HIT_SIZE_RATIO := 0.044
const COMP_VIEWPORT_SIZE := Vector2i(981, 98)
const HIDE_DELAY_SECONDS := 0.5
## Steam Frame: how long the bar and icons stay up after the pointer leaves
## them (the pointer can slip off the bar's thin hit area onto nothing while
## it still looks on the bar).
const FRAME_HIDE_DELAY_SECONDS := 1.2
func hide_delay() -> float:
	return FRAME_HIDE_DELAY_SECONDS if main != null and main.get("device_is_steam_frame") == true else HIDE_DELAY_SECONDS

## Steam Frame: off. CompositionScreenControls hides the scene copies of the
## grab bar, its icons and the corner handles (render layers) while their
## sharp controls layer is actually shown; their Area3Ds stay, because they
## are what the pointer hits.
const FRAME_LAYER_CONTROLS := false
var _layer_controls_logged := false

func _hide_scene_controls(screen: VRScreen, hide: bool = true) -> void:
	var meshes: Array = []
	if screen.grab_bar: meshes.append(screen.grab_bar)
	if screen.shortcut_backdrop: meshes.append(screen.shortcut_backdrop)
	for action in screen.shortcut_buttons:
		var icon = screen.shortcut_buttons[action]
		if icon:
			meshes.append(icon)
			var dot = icon.get_node_or_null("LiveDot")
			if dot: meshes.append(dot)
	for h in screen.corner_handles:
		if h: meshes.append(h)
	var want := 1.0 if hide else 0.0
	for m in meshes:
		if m is GeometryInstance3D and m.transparency != want:
			m.transparency = want
	if hide and not _layer_controls_logged:
		_layer_controls_logged = true
		main._log("[COMP] Steam Frame: grab bar, icons and corners shown on the controls layer only (scene copies fully transparent)")

# Steam Frame Gamepad mode: only the gamepad icon shows, in the bar's place.
static var pad_centered := false
var _bar_log_state := -1

var main: Node3D
var hovered_action: StringName = &""
var revealed_screen: VRScreen = null
var _reveal_time_remaining := 0.0

func _init(owner: Node3D):
	main = owner

func setup_screen(screen: VRScreen) -> void:
	if not screen or not screen.shortcut_buttons.is_empty():
		return
	for action in VISIBLE_ACTIONS:
		var icon = MeshInstance3D.new()
		icon.name = "ScreenShortcut_%s" % String(action)
		icon.set_meta(&"nf_role", &"screen_shortcut")
		icon.set_meta(&"nf_action", action)

		var quad = QuadMesh.new()
		quad.orientation = PlaneMesh.FACE_Z
		icon.mesh = quad
		var material = StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_texture = ICONS[action]
		material.albedo_color = IDLE_COLOR
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.no_depth_test = true
		material.render_priority = 127
		icon.material_override = material

		# Keep interaction geometry separate from the rendered icon. In
		# projectionless mode the icon users see belongs to an OpenXR layer;
		# this direct screen-local Area3D is the corresponding physics target.
		var area = Area3D.new()
		area.name = "ScreenShortcutArea_%s" % String(action)
		area.set_meta(&"nf_role", &"screen_shortcut")
		area.set_meta(&"nf_action", action)
		area.collision_layer = 2
		var collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		collision.shape = BoxShape3D.new()
		area.add_child(collision)
		if action == ACTION_MIC:
			icon.add_child(_make_live_dot())
		screen.add_child(icon)
		screen.add_child(area)
		screen.shortcut_buttons[action] = icon
		screen.shortcut_areas[action] = area
	screen.shortcut_backdrop = _make_backdrop_mesh()
	screen.add_child(screen.shortcut_backdrop)
	screen.update_shortcut_positions()
	refresh_visuals(screen)

func populate_composition_viewport(screen: VRScreen, viewport: SubViewport) -> void:
	var root = Control.new()
	root.name = "ShortcutStrip"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.add_child(root)

	var world_width = STRIP_WIDTH_RATIO
	var world_height = STRIP_HEIGHT_RATIO
	var center_y = COMP_VIEWPORT_SIZE.y * 0.5
	var bar = PanelContainer.new()
	bar.name = "GrabBarPanel"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_w = BAR_WIDTH_RATIO / world_width * COMP_VIEWPORT_SIZE.x
	var bar_h = BAR_HEIGHT_RATIO / world_height * COMP_VIEWPORT_SIZE.y
	bar.position = Vector2((COMP_VIEWPORT_SIZE.x - bar_w) * 0.5, center_y - bar_h * 0.5)
	bar.size = Vector2(bar_w, bar_h)
	var bar_style = StyleBoxFlat.new()
	var bar_rgb = PRIMARY_BAR_COLOR if screen == main.primary_screen else Color.WHITE
	bar_style.bg_color = Color(bar_rgb.r, bar_rgb.g, bar_rgb.b, 0.05)
	bar_style.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("panel", bar_style)

	var backdrop = Panel.new()
	backdrop.name = "ShortcutBackdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop_px = backdrop_size_ratio() / Vector2(world_width, world_height) * Vector2(COMP_VIEWPORT_SIZE)
	backdrop.position = Vector2((COMP_VIEWPORT_SIZE.x - backdrop_px.x) * 0.5, center_y - backdrop_px.y * 0.5)
	backdrop.size = backdrop_px
	var backdrop_style = StyleBoxFlat.new()
	backdrop_style.bg_color = BACKDROP_COLOR
	backdrop_style.set_corner_radius_all(int(backdrop_px.y * BACKDROP_CORNER))
	backdrop_style.anti_aliasing = true
	backdrop.add_theme_stylebox_override("panel", backdrop_style)
	backdrop.visible = false
	root.add_child(backdrop)
	root.add_child(bar)

	for action in VISIBLE_ACTIONS:
		var rect = TextureRect.new()
		rect.name = "ShortcutIcon_%s" % String(action)
		rect.texture = ICONS[action]
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_px = ICON_SIZE_RATIO / world_height * COMP_VIEWPORT_SIZE.y
		var x_world = _action_x_ratio(action)
		var x_px = (x_world / world_width + 0.5) * COMP_VIEWPORT_SIZE.x
		rect.position = Vector2(x_px - icon_px * 0.5, center_y - icon_px * 0.5)
		rect.size = Vector2(icon_px, icon_px)
		rect.set_meta(&"icon_px", icon_px)
		rect.modulate = IDLE_COLOR
		root.add_child(rect)
		screen.comp_shortcut_icons[action] = rect
		if action == ACTION_MIC:
			var dot = TextureRect.new()
			dot.name = "LiveDot"
			dot.texture = LIVE_DOT
			dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dot_px = icon_px * LIVE_DOT_SIZE
			dot.size = Vector2(dot_px, dot_px)
			dot.position = Vector2(x_px + icon_px * LIVE_DOT_OFFSET, center_y - icon_px * LIVE_DOT_OFFSET) - dot.size * 0.5
			dot.modulate = LIVE_DOT_COLOR
			dot.visible = false
			root.add_child(dot)
	refresh_visuals(screen)

func _place_comp_icons(screen: VRScreen) -> void:
	for action in VISIBLE_ACTIONS:
		var rect = screen.comp_shortcut_icons.get(action) as TextureRect
		if rect == null:
			continue
		var icon_px: float = rect.get_meta(&"icon_px", rect.size.x)
		var x_px = (_action_x_ratio(action) / STRIP_WIDTH_RATIO + 0.5) * COMP_VIEWPORT_SIZE.x
		rect.position.x = x_px - icon_px * 0.5
	var dot = screen.comp_grab_bar_viewport.find_child("LiveDot", true, false) as TextureRect if screen.comp_grab_bar_viewport else null
	var mic = screen.comp_shortcut_icons.get(ACTION_MIC) as TextureRect
	if dot and mic:
		var ipx: float = mic.get_meta(&"icon_px", mic.size.x)
		dot.position.x = mic.position.x + ipx * 0.5 + ipx * LIVE_DOT_OFFSET - dot.size.x * 0.5

# A child of the microphone icon; VRScreen.update_shortcut_positions() sizes it.
func _make_live_dot() -> MeshInstance3D:
	var dot = MeshInstance3D.new()
	dot.name = "LiveDot"
	var quad = QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Z
	dot.mesh = quad
	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = LIVE_DOT
	material.albedo_color = LIVE_DOT_COLOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.render_priority = 127
	dot.material_override = material
	dot.visible = false
	return dot

## Steam Frame, Gamepad mode with the controls locked: the lone gamepad icon
## only appears once the pointer has rested on the bar's place for
## LOCKED_PAD_DWELL_SECONDS, so a sweep of the pointer past it doesn't make
## the icon flash on and off in the middle of a game. Once shown it stays
## for as long as the controls stay revealed, as the bar does.
const LOCKED_PAD_DWELL_SECONDS := 0.35
var _pointed_this_frame := false
var _locked_dwell := 0.0
var locked_pad_shown := false

func _count_locked_dwell(delta: float) -> void:
	if _pointed_this_frame:
		_locked_dwell += maxf(delta, 0.0)
		if _locked_dwell >= LOCKED_PAD_DWELL_SECONDS:
			locked_pad_shown = true
	else:
		_locked_dwell = 0.0
	_pointed_this_frame = false
	if revealed_screen == null:
		locked_pad_shown = false

func begin_pointer_frame(delta: float = 0.0) -> void:
	hovered_action = &""
	if revealed_screen:
		_reveal_time_remaining = maxf(_reveal_time_remaining - maxf(delta, 0.0), 0.0)
		if _reveal_time_remaining <= 0.0:
			revealed_screen = null
	if pointed_screen:
		_point_time_remaining = maxf(_point_time_remaining - maxf(delta, 0.0), 0.0)
		if _point_time_remaining <= 0.0:
			pointed_screen = null
	_count_locked_dwell(delta)

## The screen being pointed at (it or its controls). Only that screen submits its controls
## layer: the headset composites at most 16 layers a frame, and four screens each with an
## always-on controls layer went over it, so screens flashed out as they all came into view.
var pointed_screen: VRScreen = null
var _point_time_remaining := 0.0

func point_at(screen: VRScreen) -> void:
	if screen:
		pointed_screen = screen
		_point_time_remaining = hide_delay()

func reveal_controls(screen: VRScreen) -> void:
	if screen:
		revealed_screen = screen
		_reveal_time_remaining = hide_delay()
		_pointed_this_frame = true
		point_at(screen)

## Steam Frame: the band under a screen where its bar and icons sit,
## a little wider and taller than they are. Pointing anywhere in it shows
## them, not only on their own small hit areas. In the screen's own
## (flat) coordinates; a curved screen's bar is on its flat centre line.
static func reveal_band(mesh_size: Vector2, grab_y: float) -> Rect2:
	var half_w := mesh_size.x * (STRIP_WIDTH_RATIO * 0.5 + 0.03)
	var strip_h := mesh_size.x * STRIP_HEIGHT_RATIO
	var top := -mesh_size.y * 0.5
	var bottom := grab_y - strip_h * 0.5 - mesh_size.x * 0.03
	return Rect2(Vector2(-half_w, bottom), Vector2(half_w * 2.0, top - bottom))

func controls_are_revealed(screen: VRScreen) -> bool:
	return screen != null and screen == revealed_screen

func set_hover(action: StringName) -> void:
	hovered_action = action

func invoke(action: StringName) -> void:
	match action:
		ACTION_SBS:
			# The grab-bar icon is a quick on/off switch. The menu control still
			# cycles Stretch/Crop when the user wants to choose a mode.
			main.auto_detect_enabled = false
			main.settings_controller.toggle_sbs_mode()
		ACTION_PAD:
			main.controller_mapper.check_toggle_ui()
		ACTION_MENU:
			main._toggle_ui()
		ACTION_KEYBOARD:
			main.virtual_keyboard.toggle()
		ACTION_MIC:
			main.settings_controller.toggle_microphone()
		ACTION_AI_3D:
			main.settings_controller.toggle_ai_3d_enabled()
		_:
			return
	main._log("[SHORTCUT] Activated %s from primary screen" % String(action))
	refresh_visuals(main.primary_screen)

## Steam Frame, Advanced Settings > Grab Bar: Always Shown: the main screen's
## bar stays up when it isn't pointed at. Three places go by this: the bar's
## panel in the controls layer and the 3D bar (both below), and the bar's
## resting colour (XRInteraction), which is otherwise too faint to see.
## The main screen while something of its controls shows without being
## pointed at, so it keeps the sharp controls layer instead of the soft copy
## in the 3D scene (the controls layer is otherwise kept only while a screen
## is pointed at): its lone gamepad icon (Gamepad mode with the controls
## locked), or the bar, or bar and icons, with Grab Bar: Always Shown.
func layer_kept_screen() -> VRScreen:
	if not main.device_is_steam_frame:
		return null
	if main.xr_interaction != null and main.xr_interaction.screen_controls_locked():
		if locked_pad_shown or main.settings.frame_pad_icon_always:
			return main.primary_screen
		return null
	if bar_always(main.primary_screen):
		return main.primary_screen
	return null

func bar_always(screen: VRScreen) -> bool:
	return main.device_is_steam_frame and main.settings.frame_bar_show > 0 and screen == main.primary_screen

## The same for the icons under the bar (Grab Bar: Bar and Icons).
func icons_always(screen: VRScreen) -> bool:
	return bar_always(screen) and main.settings.frame_bar_show > 1

## The bar's opacity when nothing points at it.
const IDLE_BAR_ALPHA := 0.05
const ALWAYS_BAR_ALPHA := 0.2
func idle_bar_alpha(screen: VRScreen) -> float:
	return ALWAYS_BAR_ALPHA if bar_kept_shown(screen) else IDLE_BAR_ALPHA

## Steam Frame: another screen's grab bar (in the 3D scene) shows when
## pointed near, as the main screen's does.
func extra_bar_revealed(screen: VRScreen) -> bool:
	return main.device_is_steam_frame and screen != main.primary_screen and controls_are_revealed(screen)

## Grab Bar: Bar Shown (or Bar and Icons) keeps every screen's bar in
## view, not only the main screen's (their icons stay the main screen's).
func bar_kept_shown(screen: VRScreen) -> bool:
	return main.device_is_steam_frame and main.settings.frame_bar_show > 0 and screen != null

func refresh_visuals(screen: VRScreen) -> void:
	if not screen:
		return
	var changed = false
	var show = screen == main.primary_screen and (controls_are_revealed(screen) or icons_always(screen))
	var frame: bool = main.device_is_steam_frame
	if frame and FRAME_LAYER_CONTROLS:
		# Only while the controls layer is in use (a Layer screen); with
		# Flat Screen: 3D Scene the scene copies are the only ones.
		_hide_scene_controls(screen, main.comp != null and main.comp.in_use)
	var faint_icons: bool = frame and not main.settings.icon_backdrop
	var locked: bool = frame and main.xr_interaction != null and main.xr_interaction.screen_controls_locked()
	if frame and screen == main.primary_screen and locked != pad_centered:
		pad_centered = locked
		for sc in main.screens:
			sc.update_shortcut_positions()
			_place_comp_icons(sc)
		changed = true
	var bar_rgb = PRIMARY_BAR_COLOR if screen == main.primary_screen else Color.WHITE
	if screen.grab_bar and screen.grab_bar.material_override:
		var real_bar_color = screen.grab_bar.material_override.albedo_color
		var desired_real_bar = Color(bar_rgb.r, bar_rgb.g, bar_rgb.b, real_bar_color.a)
		if real_bar_color != desired_real_bar:
			screen.grab_bar.material_override.albedo_color = desired_real_bar
	if screen.comp_grab_bar_viewport:
		var bar = screen.comp_grab_bar_viewport.find_child("GrabBarPanel", true, false) as PanelContainer
		if bar:
			var style = bar.get_theme_stylebox("panel") as StyleBoxFlat
			if style:
				var desired_comp_bar = Color(bar_rgb.r, bar_rgb.g, bar_rgb.b, style.bg_color.a)
				if style.bg_color != desired_comp_bar:
					style = style.duplicate()
					style.bg_color = desired_comp_bar
					bar.add_theme_stylebox_override("panel", style)
					changed = true
			# Steam Frame: the bar only shows when you point near it, and not
			# at all while Gamepad mode has the controls locked.
			if frame:
				var bar_vis: bool = (show or extra_bar_revealed(screen) or bar_kept_shown(screen) or main.grabbed_node == screen) and not locked
				if bar.visible != bar_vis:
					bar.visible = bar_vis
					changed = true
	# The dark panel behind the icons (new in upstream 0.9). Steam Frame: an
	# Advanced Settings option (Icon Backdrop); and never while Gamepad mode
	# has the controls locked, where the lone gamepad icon stands in for the bar.
	var backdrop_show: bool = show and not locked and not faint_icons
	if screen.shortcut_backdrop:
		screen.shortcut_backdrop.visible = backdrop_show
	if screen.comp_grab_bar_viewport:
		var backdrop = screen.comp_grab_bar_viewport.find_child("ShortcutBackdrop", true, false) as Panel
		if backdrop and backdrop.visible != backdrop_show:
			backdrop.visible = backdrop_show
			changed = true
	# Steam Frame: the bar itself (the 3D one drawn in the scene) hides with
	# the icons, and stays hidden while Gamepad mode has the controls locked.
	if frame and screen.grab_bar:
		var bar_shown: bool = (show or extra_bar_revealed(screen) or bar_kept_shown(screen) or main.grabbed_node == screen) and not locked
		# Hiding the node (not just its colour) - its Area3D still catches the
		# pointer, which is what reveals the bar again.
		if screen.grab_bar.visible != bar_shown:
			screen.grab_bar.visible = bar_shown
			if _bar_log_state != int(bar_shown):
				_bar_log_state = int(bar_shown)
	for action in VISIBLE_ACTIONS:
		var active = _is_active(action)
		var color: Color
		if faint_icons:
			color = FRAME_ACTIVE_COLOR if active else (FRAME_HOVER_COLOR if action == hovered_action else FRAME_IDLE_COLOR)
		elif active:
			color = ACTIVE_HOVER_COLOR if action == hovered_action else ACTIVE_COLOR
		else:
			color = HOVER_COLOR if action == hovered_action else IDLE_COLOR
		var icon_show: bool = show and (not locked or (action == ACTION_PAD and locked_pad_shown))
		# Game Mode > Gamepad Icon: Always Shown.
		if locked and action == ACTION_PAD and main.settings.frame_pad_icon_always and screen == main.primary_screen:
			icon_show = true
		if locked and action == ACTION_PAD:
			# Standing in for the bar: the bar's dusky blue, not eye-catching.
			color = LOCKED_PAD_HOVER_COLOR if action == hovered_action else LOCKED_PAD_COLOR
		var icon = screen.shortcut_buttons.get(action) as MeshInstance3D
		if icon and icon.material_override:
			icon.visible = icon_show
			if icon.material_override.albedo_color != color:
				icon.material_override.albedo_color = color
		var comp_icon = screen.comp_shortcut_icons.get(action) as TextureRect
		if comp_icon:
			if comp_icon.visible != icon_show:
				comp_icon.visible = icon_show
				changed = true
			if comp_icon.modulate != color:
				comp_icon.modulate = color
				changed = true
	var live = show and not locked and _mic_live()
	var mic_icon = screen.shortcut_buttons.get(ACTION_MIC) as MeshInstance3D
	var dot = mic_icon.get_node_or_null("LiveDot") as MeshInstance3D if mic_icon else null
	if dot:
		dot.visible = live
	if screen.comp_grab_bar_viewport:
		var comp_dot = screen.comp_grab_bar_viewport.find_child("LiveDot", true, false) as TextureRect
		if comp_dot and comp_dot.visible != live:
			comp_dot.visible = live
			changed = true
	if changed and screen.comp_grab_bar_viewport:
		# UPDATE_ALWAYS is intentional while the layer is visible; see
		# CompositionLayerManager.setup_screen().
		screen.comp_grab_bar_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func log_hit(screen: VRScreen, action: StringName, world_hit: Vector3) -> void:
	var area = screen.shortcut_areas.get(action) as Area3D
	var shape_size = Vector3.ZERO
	if area:
		var collision = area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collision and collision.shape is BoxShape3D:
			shape_size = collision.shape.size
	main._log("[SHORTCUT] Hit %s local=%s target=%s size=%s" % [
		String(action),
		str(screen.to_local(world_hit)),
		str(area.position if area else Vector3.ZERO),
		str(shape_size),
	])

func _is_active(action: StringName) -> bool:
	match action:
		ACTION_SBS:
			return main.settings.host.sbs_mode > 0
		ACTION_PAD:
			return main.controller_mapper and main.controller_mapper.is_active()
		ACTION_MENU:
			return main.ui_visible
		ACTION_KEYBOARD:
			return main.virtual_keyboard and main.virtual_keyboard.visible
		ACTION_MIC:
			return main.settings.microphone_enabled
		ACTION_AI_3D:
			return main.settings.host.ai_3d_speed != 0
	return false

func _mic_live() -> bool:
	return main.meteor_microphone != null and main.meteor_microphone.is_live()

## The backdrop's size as fractions of the screen width: the six icons plus
## padding. It fits inside the strip, so the composition viewport holds it.
static func backdrop_size_ratio() -> Vector2:
	var half_width = _action_x_ratio(ACTION_MENU) + ICON_SIZE_RATIO * 0.5 + BACKDROP_PAD_RATIO * 2.0
	return Vector2(half_width * 2.0, ICON_SIZE_RATIO + BACKDROP_PAD_RATIO * 2.0)

func _make_backdrop_mesh() -> MeshInstance3D:
	var backdrop = MeshInstance3D.new()
	backdrop.name = "ScreenShortcutBackdrop"
	var quad = QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Z
	backdrop.mesh = quad
	var material = ShaderMaterial.new()
	material.shader = BACKDROP_SHADER
	material.set_shader_parameter("color", BACKDROP_COLOR)
	material.set_shader_parameter("corner", BACKDROP_CORNER)
	# Drawn just before the icons (render_priority 127), which also skip depth.
	material.render_priority = 126
	backdrop.material_override = material
	backdrop.visible = false
	return backdrop

static func _action_x_ratio(action: StringName) -> float:
	if pad_centered and action == ACTION_PAD:
		return 0.0
	var near = BAR_WIDTH_RATIO * 0.5 + ICON_GAP_RATIO + ICON_SIZE_RATIO * 0.5
	var step = ICON_SIZE_RATIO + ICON_GAP_RATIO
	match action:
		ACTION_MIC:
			return -near - step * 2.0
		ACTION_PAD:
			return -near - step
		ACTION_KEYBOARD:
			return -near
		ACTION_SBS:
			return near
		ACTION_AI_3D:
			return near + step
		ACTION_MENU:
			return near + step * 2.0
	return 0.0
