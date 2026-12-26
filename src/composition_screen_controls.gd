class_name CompositionScreenControls
extends RefCounted

const CORNER_IDS := ["top-left", "top-right", "bottom-left", "bottom-right"]
const CORNER_VIEWPORT_SIZE := Vector2i(128, 128)
const CORNER_LINE_WIDTH := 20
const CORNER_SIZE_RATIO := 0.027
const CORNER_ATLAS_WIDTH := 1536
var _scene_root: Node
## What was last logged for each screen's controls layer.
var _logged := {}
var _log_lines := 0

func setup(scene_root: Node, xr_origin: Node3D, shortcuts: ScreenShortcutBar,
		screen: VRScreen) -> void:
	if screen.comp_corner_layer:
		return

	screen.comp_corner_layer = OpenXRCompositionLayerCylinder.new()
	screen.comp_corner_layer.name = "CompScreenControlsLayer_%s" % screen.monitor_id
	screen.comp_corner_layer.set_sort_order(998)
	screen.comp_corner_layer.set_enable_hole_punch(false)
	screen.comp_corner_layer.set_alpha_blend(true)
	screen.comp_corner_layer.visible = false
	xr_origin.add_child(screen.comp_corner_layer)
	screen.comp_corner_viewport = _make_viewport(
		"CompCornersViewport_%s" % screen.monitor_id, Vector2i(CORNER_ATLAS_WIDTH, 900))
	scene_root.add_child(screen.comp_corner_viewport)
	screen.comp_corner_layer.set_layer_viewport(screen.comp_corner_viewport)
	# SteamVR draws a cylinder layer as large and barely curved as a flat
	# screen's (radius 100 times the distance) with very little detail, so the
	# grab bar and icons would come out soft. A flat screen's controls go on a
	# flat layer instead, drawing from the same picture.
	var quad := OpenXRCompositionLayerQuad.new()
	quad.name = "CompScreenControlsQuad_%s" % screen.monitor_id
	quad.set_sort_order(998)
	quad.set_enable_hole_punch(false)
	quad.set_alpha_blend(true)
	quad.visible = false
	xr_origin.add_child(quad)
	# No picture yet. Godot lets one picture (viewport) feed only one layer
	# ("Cannot use the same SubViewport with multiple OpenXR composition
	# layers"). _update_corners() hands the
	# picture to whichever of the two is in use.
	screen.comp_controls_quad = quad
	# Compatibility references intentionally point at the SAME node/viewport.
	# All 2D screen chrome occupies this one cylinder atlas, not a second quad.
	screen.comp_grab_bar = screen.comp_corner_layer
	screen.comp_grab_bar_viewport = screen.comp_corner_viewport
	shortcuts.populate_composition_viewport(screen, screen.comp_corner_viewport)
	var strip := screen.comp_corner_viewport.get_node("ShortcutStrip") as Control
	strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	strip.size = ScreenShortcutBar.COMP_VIEWPORT_SIZE
	screen.comp_corner_rects.resize(4)
	for i in range(4):
		var rect := _make_corner_rect(CORNER_IDS[i])
		screen.comp_corner_viewport.add_child(rect)
		screen.comp_corner_rects[i] = rect
	_scene_root = scene_root
	var menu = _tab_strip(screen)
	if menu:
		menu.attach(screen, screen.comp_corner_viewport)

## A screen's controls layer is submitted only while it is pointed at (pointed_screen) or its
## controls are revealed: the headset composites at most 16 layers a frame.
func update(screens: Array, active: bool, grab_bars_enabled: bool,
		corners_enabled: bool, revealed_screen: VRScreen, pointed_screen: VRScreen = null,
		always_screen: VRScreen = null) -> void:
	for screen in screens:
		var provider = _scene_root.screen_sources.browser_for_screen(screen) if _scene_root else null
		# stop() owns the three-frame retirement window. Never submit its
		# hidden controls again while waiting for remove_browser_screen().
		if provider != null and provider.closing:
			_update_corners(screen, false, false)
			continue
		if _scene_root and _scene_root.comp:
			_scene_root.comp.refresh_browser_screen(screen)
		# always_screen: Steam Frame, Grab Bar: Always Shown (the main screen's bar).
		var pointed: bool = screen == revealed_screen or screen == pointed_screen or screen == always_screen
		_update_corners(
			screen,
			active and pointed and (corners_enabled or grab_bars_enabled),
			screen == revealed_screen and corners_enabled,
			grab_bars_enabled)

func set_grab_bar_color(screen: VRScreen, color: Color) -> void:
	if not screen or not screen.comp_grab_bar_viewport:
		return
	var panel := screen.comp_grab_bar_viewport.find_child(
		"GrabBarPanel", true, false) as PanelContainer
	if not panel:
		return
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if not style or style.bg_color == color:
		return
	style = style.duplicate()
	style.bg_color = color
	panel.add_theme_stylebox_override("panel", style)
	screen.comp_grab_bar_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func set_corner_alpha(screen: VRScreen, corner_index: int, alpha: float) -> void:
	if not screen or corner_index < 0 or corner_index >= screen.comp_corner_rects.size():
		return
	var rect = screen.comp_corner_rects[corner_index]
	if rect:
		rect.modulate.a = alpha

static func grab_strip_rect(mesh_size: Vector2, grab_y: float, surface_size: Vector2, margin: float) -> Rect2:
	var scale_px := CORNER_ATLAS_WIDTH / surface_size.x
	var strip_size := mesh_size.x * Vector2(ScreenShortcutBar.STRIP_WIDTH_RATIO, ScreenShortcutBar.STRIP_HEIGHT_RATIO)
	return Rect2(Vector2((surface_size.x - strip_size.x) * 0.5,
		margin + mesh_size.y * 0.5 - grab_y - strip_size.y * 0.5) * scale_px,
		strip_size * scale_px)

## A screen this flat gets the flat controls layer (see setup()).
const QUAD_CONTROLS_RADIUS := 50.0

func _update_corners(screen: VRScreen, active: bool, artwork_visible: bool, grab_visible := false) -> void:
	var cylinder := screen.comp_corner_layer
	if not cylinder or not screen.comp_corner_viewport:
		return
	var quad: Node3D = screen.comp_controls_quad
	# Steam Frame: where SteamVR has no curved (cylinder) layers, Godot puts a
	# stand-in for one in the 3D scene, which shows nothing. So the flat layer serves curved screens too. The
	# bar and icons sit on the screen's flat centre line, where a flat layer
	# matches where they are pointed at. The corners follow the curve, so on
	# a curved screen they stay the 3D copies.
	var frame: bool = _scene_root != null and bool(_scene_root.get("device_is_steam_frame"))
	var curved: bool = screen._comp_cyl_radius < QUAD_CONTROLS_RADIUS
	# Where SteamVR offers curved layers (2.19.1 on), a curved screen is one,
	# and its controls are on the curved layer.
	var cyl_ok: bool = not frame or CompositionLayerManager.curved_layer
	var flat: bool = quad != null and (not curved or not cyl_ok)
	var corners_3d: bool = frame and curved and not cyl_ok
	var layer: Node3D = quad if flat else cylinder
	var other: Node3D = cylinder if flat else quad
	# Only one of the two is ever shown, and only it holds the picture.
	if other:
		if other.visible:
			other.visible = false
		if other.get_layer_viewport() == screen.comp_corner_viewport:
			other.set_layer_viewport(null)
	if layer.get_layer_viewport() != screen.comp_corner_viewport:
		layer.set_layer_viewport(screen.comp_corner_viewport)
		# A layer given back a picture it had before shows nothing (the curved
		# one after the flat one has used it); most likely its image buffer
		# isn't made again when the picture's size is unchanged. One
		# pixel more for this frame (the size below puts it back) makes it.
		screen.comp_corner_viewport.size += Vector2i(0, 1)
	if not active:
		_set_layer_active(layer, false)
		_hide_scene_copies(screen, false)
		_log_state(screen, "hidden")
		return
	# Steam Frame: SteamVR allows Nightfall 13 layer pictures, and
	# screens, cursors, the menu, the keyboard and the sky come first. Only the
	# main screen's grab bar and icons are a layer (the other screens' bars are
	# a plain bar, and their copies in the 3D scene do), and the main screen's
	# too go to the 3D scene when no picture is to spare. The copies in the 3D
	# scene stay what the pointer touches either way.
	if frame and not (screen_has_controls_layer(_scene_root, screen) and _layer_room(layer)):
		_set_layer_active(layer, false)
		_hide_scene_copies(screen, false)
		_log_state(screen, "drawn in the 3D scene (%s)" % (
			"no layer picture to spare" if screen_has_controls_layer(_scene_root, screen) else "not the main screen"))
		return
	var corner_size := screen.mesh_size.x * CORNER_SIZE_RATIO
	var menu = _tab_strip(screen)
	var grab_margin := -screen.grab_bar.position.y - screen.mesh_size.y * 0.5 \
		+ screen.mesh_size.x * ScreenShortcutBar.STRIP_HEIGHT_RATIO * 0.5
	var margin := maxf(corner_size, grab_margin)
	if menu: margin = maxf(margin, screen.mesh_size.x * ScreenTabStrip.TOP_MARGIN_RATIO)
	var surface_size := screen.mesh_size + Vector2(corner_size * 2.0, margin * 2.0)
	var toward_viewer: Vector3 = screen.global_transform.basis.z.normalized()
	if flat:
		layer.set_quad_size(surface_size)
		layer.global_position = screen.global_position + toward_viewer * 0.003
		layer.global_rotation = screen.global_rotation
	var radius := maxf(screen._comp_cyl_radius, 0.001) + 0.003
	if not flat:
		layer.set_radius(radius)
		layer.set_central_angle(surface_size.x / radius)
		layer.set_aspect_ratio(surface_size.x / surface_size.y)
	# The cylinder's centre is always on the viewer's side of the screen, one
	# radius away. _comp_cyl_center is that for a curved screen, but for a
	# flat (quad) screen it is the screen's own position, which would put this
	# layer hundreds of metres behind the screen, shrunk to a sliver.
	if not flat:
		layer.global_position = screen.global_position + toward_viewer * screen._comp_cyl_radius
		layer.global_rotation = screen.global_rotation
	var viewport := screen.comp_corner_viewport
	var viewport_height := maxi(1, roundi(CORNER_ATLAS_WIDTH * surface_size.y / surface_size.x))
	var wanted_size := Vector2i(CORNER_ATLAS_WIDTH, viewport_height)
	if viewport.size != wanted_size:
		viewport.size = wanted_size
	var strip := viewport.get_node_or_null("ShortcutStrip") as Control
	if strip:
		var rect := grab_strip_rect(screen.mesh_size, screen.grab_bar.position.y, surface_size, margin)
		strip.position = rect.position
		strip.scale = rect.size / Vector2(ScreenShortcutBar.COMP_VIEWPORT_SIZE)
		strip.visible = grab_visible
	var pixel_size := maxi(1, roundi(CORNER_ATLAS_WIDTH * corner_size / surface_size.x))
	var vertical_inset := roundi((margin - corner_size) * CORNER_ATLAS_WIDTH / surface_size.x)
	for i in range(screen.comp_corner_rects.size()):
		var rect := screen.comp_corner_rects[i] as TextureRect
		if not rect:
			continue
		rect.size = Vector2(pixel_size, pixel_size)
		rect.position = Vector2(
			0 if i % 2 == 0 else CORNER_ATLAS_WIDTH - pixel_size,
			vertical_inset if i < 2 else viewport_height - pixel_size - vertical_inset)
		rect.visible = artwork_visible and not corners_3d
	if menu:
		menu.update(screen, surface_size, margin, artwork_visible)
	_set_layer_active(layer, true)
	_hide_scene_copies(screen, true, corners_3d)
	_log_state(screen, "shown on a %s layer%s, %.1f x %.1f m, picture %dx%d (%.0f px per m), radius %.0f m" % [
		"flat" if flat else "curved", " (corners in the 3D scene)" if corners_3d else "", surface_size.x, surface_size.y, viewport.size.x, viewport.size.y,
		viewport.size.x / maxf(surface_size.x, 0.01), screen._comp_cyl_radius])

## Steam Frame: only the main screen's controls are ever a layer.
static func screen_has_controls_layer(scene_root: Node, screen: VRScreen) -> bool:
	return scene_root == null or scene_root.get("primary_screen") == screen

## Whether this controls layer may hold a layer picture (LayerCensus).
func _layer_room(layer: Node3D) -> bool:
	var census = _scene_root.get("layer_census") if _scene_root else null
	if census == null or not (layer is OpenXRCompositionLayer):
		return true
	return census.has_room_for(layer)

## The screen's tab strip (the original's browser tabs): not on the Steam
## Frame, which has no browser.
func _tab_strip(screen: VRScreen):
	if _scene_root == null or _scene_root.get("device_is_steam_frame"):
		return null
	return _scene_root.screen_sources.menu_for_screen(screen)

## Steam Frame: while this sharp layer is shown, the soft copies of the grab
## bar, icons and corners in the 3D scene are taken out of the picture
## (render layers 0; full transparency doesn't hide them).
## Their hit areas stay: they are what the pointer touches. When the layer
## goes, they come back, so the controls never vanish altogether.
func _hide_scene_copies(screen: VRScreen, hide: bool, keep_corners := false) -> void:
	if _scene_root == null or not _scene_root.get("device_is_steam_frame"):
		return
	set_scene_copies_hidden(screen, hide, keep_corners)

## The grab bar, icons and corners drawn in the 3D scene (the soft copies of
## what the controls layer shows), hidden, or back as they were. Also
## used by main.gd while the layers don't exist yet at start-up.
static func set_scene_copies_hidden(screen: VRScreen, hide: bool, keep_corners := false) -> void:
	var meshes: Array = []
	if screen.grab_bar: meshes.append(screen.grab_bar)
	if screen.shortcut_backdrop: meshes.append(screen.shortcut_backdrop)
	for action in screen.shortcut_buttons:
		var icon = screen.shortcut_buttons[action]
		if icon:
			meshes.append(icon)
			var dot = icon.get_node_or_null("LiveDot")
			if dot: meshes.append(dot)
	var corners: Array = []
	for h in screen.corner_handles:
		if h:
			meshes.append(h)
			corners.append(h)
	for m in meshes:
		if not (m is VisualInstance3D):
			continue
		if not m.has_meta("nf_layers"):
			m.set_meta("nf_layers", m.layers if m.layers != 0 else 1)
		var want: int = 0 if (hide and not (keep_corners and m in corners)) else int(m.get_meta("nf_layers"))
		if m.layers != want:
			m.layers = want

## One log line whenever a screen's controls layer changes how it is
## shown (rounded, so moving the screen doesn't fill the log), with whether
## the soft copies in the 3D scene are hidden.
func _log_state(screen: VRScreen, text: String) -> void:
	if _scene_root == null or not _scene_root.has_method("_log"):
		return
	var copy_hidden := "?"
	if screen.grab_bar and screen.grab_bar is VisualInstance3D:
		copy_hidden = "hidden" if (screen.grab_bar as VisualInstance3D).layers == 0 else "shown"
	# The key leaves out sizes and the radius, which follow every move.
	var key := "%s | scene copy %s" % [text.split(",")[0], copy_hidden]
	# At most 60 lines.
	if _logged.get(screen.monitor_id, "") == key or _log_lines >= 60:
		return
	_logged[screen.monitor_id] = key
	_log_lines += 1
	_scene_root._log("[CONTROLS] %s: %s; the grab bar's copy in the 3D scene: %s" % [screen.monitor_id, text, copy_hidden])

func _make_viewport(viewport_name: String, viewport_size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = viewport_name
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.size = viewport_size
	# Keep the render target resident while active. UPDATE_ONCE churns the
	# backing GLES texture as hover state changes on Quest.
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return viewport

func _make_corner_rect(corner_id: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = "CornerBracket"
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	# Dynamic hover/grab alpha is applied through modulate, so the generated
	# texture itself must retain full opacity.
	rect.texture = VRScreen._make_corner_texture(
		corner_id, CORNER_VIEWPORT_SIZE.x, CORNER_LINE_WIDTH, 1.0)
	return rect

func _set_layer_active(layer: Node3D, active: bool) -> void:
	if not layer:
		return
	if layer.visible != active:
		layer.visible = active
	var viewport = layer.get_layer_viewport()
	if viewport:
		# Not drawn while hidden: a grab bar that comes up late is Capacitive
		# Touch putting the controller to sleep (its pointer off), not the
		# drawing.
		var wanted := SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		if viewport.render_target_update_mode != wanted:
			viewport.render_target_update_mode = wanted
