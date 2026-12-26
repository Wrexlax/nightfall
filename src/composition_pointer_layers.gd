class_name CompositionPointerLayers
extends RefCounted

var cursor_layer: Node3D = null
var cursor_viewport: SubViewport = null
var secondary_cursor_layer: Node3D = null
var secondary_cursor_viewport: SubViewport = null
var _pointer_rect: TextureRect = null
var _circle_rect: ColorRect = null
var _secondary_circle: ColorRect = null
## The PC's cursor's shape (PcCursorShapes), drawn in place of the
## arrow on a stream screen. main sets it each frame from PcCursorWatch.
var screen_shape := PcCursorShapes.ARROW
## The shape off the screen, over Nightfall's corners and grab bar
## (PcCursorShapes.for_handles); main sets it each frame.
var handle_shape := PcCursorShapes.ARROW
## Over (or dragging) a screen's corner, the corner's basis: the resize arrow
## then lies flat on the screen, as the PC's arrows do on the stream, instead
## of facing the eyes, where a curved screen's slanted corner would make its
## diagonal look off. Main sets it each frame; a zero basis: face the eyes.
var handle_flat_basis := Basis()
var handle_flat := false
var _shape_rect: TextureRect = null
var _shape_shown := PcCursorShapes.ARROW
## The arrow's picture is square on the Frame (64 x 64, the arrow in its left
## 44 x 64), so other shapes fit without resizing the layer.
var _square := false
const SQUARE_PX := 64
const SQUARE_M := 0.064

func setup(scene_root: Node, xr_origin: Node3D) -> void:
	if cursor_layer:
		return
	cursor_layer = _make_layer("CompCursorLayer", Vector2(0.04, 0.04))
	xr_origin.add_child(cursor_layer)
	cursor_viewport = _make_viewport("CompCursorViewport", Vector2i(44, 64))
	scene_root.add_child(cursor_viewport)

	_pointer_rect = TextureRect.new()
	_pointer_rect.name = "PointerTexture"
	_pointer_rect.anchors_preset = Control.PRESET_FULL_RECT
	_pointer_rect.anchor_right = 1.0
	_pointer_rect.anchor_bottom = 1.0
	_pointer_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pointer_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pointer_rect.texture = PcCursorShapes.texture(PcCursorShapes.ARROW)
	cursor_viewport.add_child(_pointer_rect)
	_square = MenuSchema._IS_FRAME and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	if _square:
		_pointer_rect.anchor_right = PcCursorShapes.ARROW_WIDTH
		_shape_rect = TextureRect.new()
		_shape_rect.name = "ShapeTexture"
		_shape_rect.anchor_right = 1.0
		_shape_rect.anchor_bottom = 1.0
		_shape_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_shape_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_shape_rect.visible = false
		cursor_viewport.add_child(_shape_rect)
	_circle_rect = _make_circle("CircleTexture", false)
	cursor_viewport.add_child(_circle_rect)
	cursor_layer.set_layer_viewport(cursor_viewport)

	secondary_cursor_layer = _make_layer("LeftCompCursorLayer", Vector2(0.035, 0.035))
	xr_origin.add_child(secondary_cursor_layer)
	secondary_cursor_viewport = _make_viewport("LeftCompCursorViewport", Vector2i(256, 256))
	scene_root.add_child(secondary_cursor_viewport)
	_secondary_circle = _make_circle("CircleTexture", true)
	secondary_cursor_viewport.add_child(_secondary_circle)
	_apply_tint()
	secondary_cursor_layer.set_layer_viewport(secondary_cursor_viewport)

func hide_primary() -> void:
	_set_hidden(cursor_layer)

## Touch VR Cursor: Dim: the cursor drawn faint while its
## controller is asleep.
const DIMMED := Color(0.75, 0.75, 0.75, 0.3)
var _dimmed := false
func set_dimmed(on: bool) -> void:
	if on == _dimmed:
		return
	_dimmed = on
	_apply_tint()
	# The circle's shader writes its own colour; its opacity is a uniform.
	if _circle_rect and _circle_rect.material is ShaderMaterial:
		(_circle_rect.material as ShaderMaterial).set_shader_parameter("alpha_mult", 0.45 if on else 1.0)

## Cursor Color: sets PcCursorShapes.tint and puts it on the cursor pictures
## and circles here (the screens' own cursors take it as they are drawn).
func set_tint(color: Color) -> void:
	PcCursorShapes.set_tint(color)
	_apply_tint()

func _apply_tint() -> void:
	for picture in [_pointer_rect, _shape_rect]:
		if picture:
			PcCursorShapes.paint(picture, DIMMED if _dimmed else Color.WHITE)
	for circle in [_circle_rect, _secondary_circle]:
		if circle:
			PcCursorShapes.tint_circle(circle.material)

func hide_secondary() -> void:
	_set_hidden(secondary_cursor_layer)

func has_primary() -> bool:
	return cursor_layer != null

func has_secondary() -> bool:
	return secondary_cursor_layer != null

func sync_viewports(primary_active: bool, secondary_active: bool) -> void:
	_set_viewport_active(cursor_viewport, primary_active)
	_set_viewport_active(secondary_cursor_viewport, secondary_active)

func deactivate() -> void:
	# Renderer switching is a rare transition, unlike per-frame pointer hiding,
	# so fully remove both layers from composition at this boundary.
	if cursor_layer:
		cursor_layer.visible = false
	if secondary_cursor_layer:
		secondary_cursor_layer.visible = false

## Steam Frame: the cursor layer is a fixed size in metres, so on a screen
## pushed far away it would shrink to a speck. Past the default distance
## (6 m) it grows with the distance, so it never looks smaller than it does
## there.
const CURSOR_FULL_SIZE_DISTANCE := 6.0
## Advanced > Cursor Size, as a factor (SettingsController sets it).
var size_scale := 1.0
const CURSOR_MAX_GROWTH := 5.0

## Off the screen: the size it has on the default screen at 6 m, as an
## angle, at any distance; but not below 40% of the size in metres, so on a
## menu at arm's length it stays easy to see.
static func off_screen_cursor_scale(camera_to_hit: float) -> float:
	return clampf(camera_to_hit / CURSOR_FULL_SIZE_DISTANCE, 0.4, CURSOR_MAX_GROWTH)

static func far_cursor_scale(camera_to_hit: float) -> float:
	return clampf(camera_to_hit / CURSOR_FULL_SIZE_DISTANCE, 1.0, CURSOR_MAX_GROWTH)

func hide_all_embedded(screens: Array) -> void:
	for screen in screens:
		_hide_embedded_pair(screen.comp_stream_cursor, screen.comp_stream_cursor_circle)
		_hide_embedded_pair(screen.comp_stream_cursor_left, screen.comp_stream_cursor_circle_left)
		_hide_embedded_pair(screen.comp_stream_cursor_right, screen.comp_stream_cursor_circle_right)

func show_embedded(screen: VRScreen, screens: Array, hit_point: Vector3,
		bezel_enabled: bool, cursor_mode: int, stereo_mode: int,
		ai_cursor_position: int, depth_parallax: float,
		primary_screen: VRScreen) -> void:
	for other in screens:
		if other != screen:
			_hide_embedded_pair(other.comp_stream_cursor, other.comp_stream_cursor_circle)
			_hide_embedded_pair(other.comp_stream_cursor_left, other.comp_stream_cursor_circle_left)
			_hide_embedded_pair(other.comp_stream_cursor_right, other.comp_stream_cursor_circle_right)
	var uv := screen.hit_point_to_uv(hit_point)
	var bezel_px := 8 if bezel_enabled else 0
	var render_size := screen.comp_render_size()
	var base_width := render_size.x
	var base_height := render_size.y
	var cursor_px := maxi(1, int(48.0 * base_height / 1080.0))
	var cx := bezel_px + uv.x * base_width
	var cy := bezel_px + uv.y * base_height
	if stereo_mode >= 3:
		cx += (ai_cursor_position + 1) * 12.0 * base_height / 1080.0
	_show_embedded_pair(screen.comp_stream_cursor, screen.comp_stream_cursor_circle,
		cx, cy, cursor_px, cursor_mode, screen_shape)
	if stereo_mode > 0 and screen == primary_screen:
		var left_cx := cx
		if stereo_mode in [5, 6, 10, 11]:
			left_cx += (0.015 / 0.042) * depth_parallax * base_width
		elif stereo_mode >= 3:
			left_cx += 0.015 * base_width
		_show_embedded_pair(screen.comp_stream_cursor_left,
			screen.comp_stream_cursor_circle_left, left_cx, cy, cursor_px, cursor_mode, screen_shape)
		_show_embedded_pair(screen.comp_stream_cursor_right,
			screen.comp_stream_cursor_circle_right, cx, cy, cursor_px, cursor_mode, screen_shape)
	else:
		_hide_embedded_pair(screen.comp_stream_cursor_left, screen.comp_stream_cursor_circle_left)
		_hide_embedded_pair(screen.comp_stream_cursor_right, screen.comp_stream_cursor_circle_right)

func show_primary(hit_point: Vector3, surface_normal: Vector3,
		camera_position: Vector3, screen_position: Vector3, on_screen: bool,
		cursor_mode: int, world_offset: Vector3 = Vector3.ZERO,
		size_screen_distance: float = -1.0) -> void:
	if not cursor_layer:
		return
	var to_camera := (camera_position - hit_point).normalized()
	var facing := surface_normal.normalized() if on_screen else to_camera
	var flat_corner := not on_screen and handle_flat and handle_shape.begins_with("resize-")
	var face_up := Vector3.UP
	if flat_corner:
		facing = handle_flat_basis.z.normalized()
		if facing.dot(to_camera) < 0.0:
			facing = -facing
		face_up = handle_flat_basis.y.normalized()
	# Cylinder normals describe the tangent plane but their sign depends on the
	# screen/cylinder transform. OpenXR quads are one-sided, and offsetting along
	# the away-facing normal also puts the cursor behind the video layer. Keep
	# the tangent orientation while always choosing the hemisphere facing HMD.
	if on_screen and facing.dot(to_camera) < 0.0:
		facing = -facing
	var distance_scale := 1.0
	if on_screen:
		var screen_distance := camera_position.distance_to(screen_position)
		if screen_distance > 0.0001:
			distance_scale = camera_position.distance_to(hit_point) / screen_distance
		if MenuSchema._IS_FRAME:
			distance_scale *= far_cursor_scale(screen_distance) * size_scale
	elif MenuSchema._IS_FRAME and size_screen_distance > 0.0:
		# Beside a screen (its grab bar, icons, corners): the size it is
		# on that screen, so it doesn't jump in size going onto the bar.
		distance_scale = far_cursor_scale(size_screen_distance) * size_scale
	elif MenuSchema._IS_FRAME:
		# Off the screen (the menu, the keyboard): Cursor Size for every
		# Cursor Type, and a size that looks the same at any distance (the
		# same size in metres would look huge up close on the menu).
		distance_scale = off_screen_cursor_scale(camera_position.distance_to(hit_point)) * size_scale
	# Off the screen the cursor faces you, and a panel at a tilt (the menu,
	# the keyboard) would cut off the part of it that fell behind the panel.
	# It is drawn a little nearer, along the line of sight, so it shows whole.
	var lift := 0.002
	if MenuSchema._IS_FRAME and not on_screen:
		lift += 0.06 * distance_scale
	# Steam Frame: Cursor Type Pointer is the arrow everywhere, the menu and
	# the space around the screen included.
	var arrow := cursor_mode == 1 and (on_screen or MenuSchema._IS_FRAME)
	if cursor_mode == 0 or (not arrow and MenuSchema._IS_FRAME):
		_set_cursor_art(false)
		_set_cursor_viewport_size(Vector2i(256, 256))
		cursor_layer.set_quad_size(Vector2(0.035 * distance_scale, 0.035 * distance_scale))
		_place_primary(hit_point + world_offset + facing * lift, facing)
	elif arrow and _square:
		# The PC's cursor's shape on a stream screen; Nightfall's own resize and move shapes over its handles; the arrow elsewhere.
		var shape := PcCursorShapes.drawn(screen_shape) if on_screen else handle_shape
		_set_cursor_art(true, shape)
		_set_cursor_viewport_size(Vector2i(SQUARE_PX, SQUARE_PX))
		cursor_layer.set_quad_size(Vector2(SQUARE_M, SQUARE_M) * distance_scale)
		_place_primary(hit_point + world_offset + facing * lift, facing, face_up)
		PcCursorShapes.set_soften(_pointer_rect if shape == PcCursorShapes.ARROW else _shape_rect,
			PcCursorShapes.soften_for(rad_to_deg(SQUARE_M * distance_scale / maxf(camera_position.distance_to(hit_point), 0.01))))
		var hot := PcCursorShapes.hot_spot_in_square(shape)
		cursor_layer.global_position += (cursor_layer.global_transform.basis.x * (0.5 - hot.x)
			- cursor_layer.global_transform.basis.y * (0.5 - hot.y)) * SQUARE_M * distance_scale
	elif arrow:
		_set_cursor_art(true)
		_set_cursor_viewport_size(Vector2i(44, 64))
		cursor_layer.set_quad_size(Vector2(PcCursorShapes.ARROW_WIDTH, 1.0) * SQUARE_M * distance_scale)
		_place_primary(hit_point + world_offset + facing * lift, facing)
		var right := cursor_layer.global_transform.basis.x
		var up := cursor_layer.global_transform.basis.y
		# The arrow's tip on the point: half the quad, at its size (Frame).
		var tip := distance_scale if MenuSchema._IS_FRAME else 1.0
		var point := PcCursorShapes.hot_spot(PcCursorShapes.ARROW)
		cursor_layer.global_position += (right * SQUARE_M * PcCursorShapes.ARROW_WIDTH * (0.5 - point.x) - up * SQUARE_M * (0.5 - point.y)) * tip
	else:
		_set_cursor_art(false)
		_set_cursor_viewport_size(Vector2i(256, 256))
		cursor_layer.set_quad_size(Vector2(0.035, 0.035))
		_place_primary(hit_point + surface_normal * 0.002, to_camera)
	cursor_layer.visible = true

func show_secondary(hit_point: Vector3, camera_position: Vector3) -> void:
	if not secondary_cursor_layer:
		return
	var to_camera := (camera_position - hit_point).normalized()
	secondary_cursor_layer.global_position = hit_point + to_camera * 0.002
	secondary_cursor_layer.look_at(
		secondary_cursor_layer.global_position + to_camera, Vector3.UP)
	secondary_cursor_layer.rotate_object_local(Vector3.UP, PI)
	var scale := far_cursor_scale(camera_position.distance_to(hit_point)) * size_scale if MenuSchema._IS_FRAME else 1.0
	secondary_cursor_layer.set_quad_size(Vector2(0.035, 0.035) * scale)
	secondary_cursor_layer.visible = true

func _set_cursor_art(show_pointer: bool, shape: String = PcCursorShapes.ARROW) -> void:
	var other_shape := show_pointer and _shape_rect != null and shape != PcCursorShapes.ARROW
	if _pointer_rect:
		_pointer_rect.visible = show_pointer and not other_shape
	if _circle_rect:
		_circle_rect.visible = not show_pointer
	if _shape_rect:
		_shape_rect.visible = other_shape
		if other_shape and shape != _shape_shown:
			_shape_rect.texture = PcCursorShapes.texture(shape)
			PcCursorShapes.paint(_shape_rect, DIMMED if _dimmed else Color.WHITE, shape)
	if show_pointer:
		_shape_shown = shape

func _set_cursor_viewport_size(wanted: Vector2i) -> void:
	# GLES keeps the original 44x64 target resident; resizing it while active
	# can rebuild the OpenXR layer's backing swapchain.
	if cursor_viewport and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		cursor_viewport.size = wanted

func _place_primary(position: Vector3, facing: Vector3, up: Vector3 = Vector3.UP) -> void:
	cursor_layer.global_position = position
	cursor_layer.look_at(cursor_layer.global_position + facing, up)
	cursor_layer.rotate_object_local(Vector3.UP, PI)

func _show_embedded_pair(cursor: TextureRect, circle: ColorRect, cx: float,
		cy: float, cursor_px: int, cursor_mode: int, shape: String = PcCursorShapes.ARROW) -> void:
	shape = PcCursorShapes.drawn(shape)
	if cursor_mode == 0:
		if cursor:
			cursor.visible = false
		if circle:
			circle.visible = true
			PcCursorShapes.tint_circle(circle.material)
			circle.position = Vector2(cx - cursor_px * 0.5, cy - cursor_px * 0.5)
			circle.size = Vector2(cursor_px, cursor_px)
	else:
		if circle:
			circle.visible = false
		if cursor:
			cursor.visible = true
			PcCursorShapes.paint(cursor, Color.WHITE, shape)
			var hot := PcCursorShapes.hot_spot(shape)
			cursor.texture = PcCursorShapes.texture(shape)
			if shape == PcCursorShapes.ARROW:
				cursor.size = Vector2(PcCursorShapes.ARROW_WIDTH, 1.0) * cursor_px * 1.6
				cursor.position = Vector2(cx, cy) - hot * cursor.size
			else:
				# The PC's cursor's shape, square, its point on (cx, cy).
				var side := cursor_px * 1.6
				cursor.position = Vector2(cx - hot.x * side, cy - hot.y * side)
				cursor.size = Vector2(side, side)

func _hide_embedded_pair(cursor: TextureRect, circle: ColorRect) -> void:
	if cursor:
		cursor.visible = false
	if circle:
		circle.visible = false

func _set_hidden(layer: Node3D) -> void:
	if layer:
		# Do not toggle visibility during normal pointer movement: that destroys
		# and recreates the OpenXR swapchain repeatedly under GLES.
		layer.set_quad_size(Vector2(0.0001, 0.0001))

func _set_viewport_active(viewport: SubViewport, active: bool) -> void:
	if not viewport:
		return
	var wanted := SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if viewport.render_target_update_mode != wanted:
		viewport.render_target_update_mode = wanted

func _make_layer(layer_name: String, quad_size: Vector2) -> Node3D:
	var layer = OpenXRCompositionLayerQuad.new()
	layer.name = layer_name
	# With Godot projection disabled in PCVR, no mesh cursor can mask a bad
	# layer order: the independent pointer must be above both 2D panels.
	layer.set_sort_order(maxi(CompositionPanelLayers.UI_SORT_ORDER, CompositionPanelLayers.KEYBOARD_SORT_ORDER) + 1)
	layer.set_enable_hole_punch(false)
	layer.set_alpha_blend(true)
	layer.set_quad_size(quad_size)
	layer.visible = false
	return layer

func _make_viewport(viewport_name: String, viewport_size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = viewport_name
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.size = viewport_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return viewport

func _make_circle(control_name: String, visible: bool) -> ColorRect:
	var circle := ColorRect.new()
	circle.name = control_name
	circle.anchors_preset = Control.PRESET_FULL_RECT
	circle.anchor_right = 1.0
	circle.anchor_bottom = 1.0
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/shaders/circle_cursor.gdshader")
	circle.material = material
	circle.visible = visible
	return circle
