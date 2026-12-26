class_name FrameSharpCurve
extends RefCounted

## Steam Frame, not offered in the menu (Advanced Settings > Curved Screen: Layer): the
## curved main screen drawn sharp.
##
## SteamVR on the Frame has no curved (cylinder) layers, so a curved screen is
## drawn in the 3D scene, at the scene's resolution, and looks softer than the
## flat screen, which is a layer SteamVR draws at the display's own sharpness.
## Here, each frame, only the curved screen is drawn, for each eye from that
## eye's own position, into a picture of its own; each picture is shown on a
## flat layer for that eye, lying in the plane the curve touches at its
## centre. Drawn from the eye, the curve looks right on the flat layer (each
## eye sees its own view, so its depth is right too). Only while the head
## moves between drawing and display does SteamVR correct the pictures as if
## they were flat.
##
## The screen and a copy of it for the right eye are given render layers of
## their own: the headset's own view leaves them out, and each eye's camera
## draws only its own. The screen's material picks the eye from the
## instance uniform view_override (stereo_screen_core.gdshaderinc), because
## VIEW_INDEX is 0 outside the headset's own view.

## Not offered in the menu, and off whatever was saved: very sharp, but it
## leaves frames late with AI 3D at 90 Hz.
const OFFERED := false

const LAYER_LEFT := 1 << 18  # render layer 19
const LAYER_RIGHT := 1 << 19 # render layer 20
## Room around the curve's outline on the layer.
const MARGIN := 0.03
const NEAR := 0.05

var main: Node3D
var active := false
var _screen: VRScreen = null
var _screen_layers := 1
var _right_copy: MeshInstance3D = null
var _vp: Array = [null, null]
var _cam: Array = [null, null]
var _layer: Array = [null, null]
var _env: Environment = null
var _size_key := ""
var _logged := false
## The headset camera's transform last frame, for the eyes (see _eyes()).
var _last_head := Transform3D()
var _have_last_head := false
## The pictures' width against the flat screen's: fixed, so they are never
## resized as you move (each resize shows the background for a moment). 1.0
## keeps the pixel count down for AI 3D, and the video is shrunk a little into
## the pictures, which smooths thin lines that would crawl as the head moves.
const PICTURE_SCALE := 1.0

func _init(owner: Node3D) -> void:
	main = owner

## Every frame. `want`: the setting is on and the main screen is curved and
## drawn in the 3D scene.
func update(want: bool) -> void:
	var screen: VRScreen = main.primary_screen
	if want and (screen == null or not screen.visible or screen.mesh == null or screen._mesh_radius <= 0.01):
		want = false
	if not want:
		if active:
			_stop()
		return
	if active and screen != _screen:
		_stop()
	if not active:
		_start(screen)
	_follow()

func _start(screen: VRScreen) -> void:
	_screen = screen
	_screen_layers = screen.layers if screen.layers != LAYER_LEFT else 1
	if _env == null:
		_env = Environment.new()
		_env.background_mode = Environment.BG_CLEAR_COLOR
		var world_env = main.get("world_env")
		if world_env and world_env.environment:
			_env.tonemap_mode = world_env.environment.tonemap_mode
			_env.tonemap_exposure = world_env.environment.tonemap_exposure
			_env.tonemap_white = world_env.environment.tonemap_white
	for i in 2:
		if _vp[i] == null:
			var vp := SubViewport.new()
			vp.name = "SharpCurveEye%d" % i
			vp.transparent_bg = true
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.use_xr = false
			main.add_child(vp)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_FRUSTUM
			cam.keep_aspect = Camera3D.KEEP_HEIGHT
			cam.cull_mask = LAYER_LEFT if i == 0 else LAYER_RIGHT
			cam.environment = _env
			cam.near = NEAR
			vp.add_child(cam)
			cam.current = true
			_vp[i] = vp
			_cam[i] = cam
			var layer := OpenXRCompositionLayerQuad.new()
			layer.name = "SharpCurveLayer%d" % i
			layer.set_eye_visibility(OpenXRCompositionLayer.EYE_VISIBILITY_LEFT if i == 0 else OpenXRCompositionLayer.EYE_VISIBILITY_RIGHT)
			layer.set_alpha_blend(true)
			layer.set_sort_order(1)
			main.xr_origin.add_child(layer)
			layer.set_layer_viewport(vp)
			_layer[i] = layer
		_vp[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_layer[i].visible = true
	if _right_copy == null:
		_right_copy = MeshInstance3D.new()
		_right_copy.name = "SharpCurveRight"
		_right_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _right_copy.get_parent() != screen:
		if _right_copy.get_parent():
			_right_copy.get_parent().remove_child(_right_copy)
		screen.add_child(_right_copy)
	_right_copy.layers = LAYER_RIGHT
	_right_copy.set_instance_shader_parameter("view_override", 1)
	_right_copy.visible = true
	screen.set_instance_shader_parameter("view_override", 0)
	screen.layers = LAYER_LEFT
	main.xr_camera.cull_mask &= ~(LAYER_LEFT | LAYER_RIGHT)
	_size_key = ""
	_have_last_head = false
	active = true
	main._log("[CURVE] curved screen drawn sharp on two layers (trial)")

func _stop() -> void:
	active = false
	if is_instance_valid(_screen):
		_screen.layers = _screen_layers
		_screen.set_instance_shader_parameter("view_override", -1)
	if _right_copy and is_instance_valid(_right_copy):
		_right_copy.visible = false
	for i in 2:
		if _layer[i]:
			_layer[i].visible = false
		if _vp[i]:
			_vp[i].render_target_update_mode = SubViewport.UPDATE_DISABLED
	main.xr_camera.cull_mask |= (LAYER_LEFT | LAYER_RIGHT)
	_screen = null
	main._log("[CURVE] curved screen back in the 3D scene")

## The curve's outline points, in the screen's own coordinates (corners and
## the middles of the top and bottom edges).
static func outline_points(mesh_size: Vector2, radius: float) -> Array:
	var half := mesh_size.x / radius * 0.5
	var pts := []
	for a in [-half, -half * 0.5, 0.0, half * 0.5, half]:
		for y in [-0.5, 0.5]:
			pts.append(Vector3(sin(a) * radius, y * mesh_size.y, radius * (1.0 - cos(a))))
	return pts

## Where `q` lands on the plane (point `p`, normal `n`) seen from `eye`.
static func onto_plane(eye: Vector3, q: Vector3, p: Vector3, n: Vector3) -> Vector3:
	var denom := (q - eye).dot(n)
	if absf(denom) < 0.00001:
		return q
	return eye + (q - eye) * ((p - eye).dot(n) / denom)

## Off-axis frustum for a camera at `eye_local` (relative to the layer's
## centre, in the layer's axes; z toward the viewer) looking at a layer
## `height` tall: [size, offset] at the near plane.
static func frustum_for(eye_local: Vector3, height: float, near: float) -> Array:
	var k := near / maxf(eye_local.z, 0.001)
	return [height * k, Vector2(-eye_local.x, -eye_local.y) * k]

## Where the eyes are this frame. The headset's eye positions are worked out
## just before drawing, after this runs, so during _process they are last
## frame's (drawing for those would stutter as the head moves). The headset camera is already this frame's; last frame's
## eyes, taken relative to last frame's camera, are carried over to it.
func _eyes() -> Array:
	var xr := XRServer.primary_interface
	if xr == null:
		return []
	var origin_t: Transform3D = main.xr_origin.global_transform
	var head: Transform3D = main.xr_camera.global_transform
	var eyes := []
	for i in 2:
		var stale: Vector3 = xr.get_transform_for_view(i, origin_t).origin
		if _have_last_head:
			eyes.append(head * (_last_head.affine_inverse() * stale))
		else:
			eyes.append(stale)
	_last_head = head
	_have_last_head = true
	return eyes

func _follow() -> void:
	var screen := _screen
	# The copy always shows what the screen shows.
	if _right_copy.mesh != screen.mesh:
		_right_copy.mesh = screen.mesh
	if _right_copy.material_override != screen.material_override:
		_right_copy.material_override = screen.material_override
	if screen.layers != LAYER_LEFT:
		screen.layers = LAYER_LEFT
	var eyes := _eyes()
	if eyes.is_empty():
		return
	var basis := screen.global_transform.basis.orthonormalized()
	var p := screen.global_position
	var n := basis.z
	# The outline as each eye sees it on the plane; the layer covers both.
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q_local in outline_points(screen.mesh_size, screen._mesh_radius):
		var q: Vector3 = screen.global_transform * q_local
		for e in eyes:
			if (e - p).dot(n) <= 0.1:
				return # behind the screen or right at it: leave it as it is
			var on := onto_plane(e, q, p, n) - p
			var v := Vector2(on.dot(basis.x), on.dot(basis.y))
			lo = lo.min(v)
			hi = hi.max(v)
	var span := (hi - lo) * (1.0 + MARGIN * 2.0)
	var centre2 := (lo + hi) * 0.5
	var base: Vector2i = screen.comp_viewport_left.size if screen.comp_viewport_left else Vector2i(1936, 1096)
	var aspect := float(base.x) / float(base.y)
	if span.x / span.y < aspect:
		span.x = span.y * aspect
	else:
		span.y = span.x / aspect
	# The pictures: about as many pixels across the screen as the flat screen
	# has, at a fixed size: following the outline as seen (which grows as you
	# come nearer) would resize them, and every resize shows the background.
	var px_w := clampi(int(round(base.x * PICTURE_SCALE / 32.0)) * 32, 256, 4096)
	var key := "%d" % px_w
	if key != _size_key:
		_size_key = key
		for vp in _vp:
			vp.size = Vector2i(px_w, int(round(px_w / aspect)))
		if not _logged:
			_logged = true
			main._log("[CURVE] sharp layers: pictures %dx%d for %.1f x %.1f m" % [px_w, int(round(px_w / aspect)), span.x, span.y])
	var centre := p + basis.x * centre2.x + basis.y * centre2.y
	for i in 2:
		var layer: Node3D = _layer[i]
		layer.global_transform = Transform3D(basis, centre)
		layer.set_quad_size(span)
		var cam: Camera3D = _cam[i]
		var e: Vector3 = eyes[i]
		var d := e - centre
		var local := Vector3(d.dot(basis.x), d.dot(basis.y), d.dot(n))
		var f := frustum_for(local, span.y, NEAR)
		cam.global_transform = Transform3D(basis, e)
		cam.size = f[0]
		cam.frustum_offset = f[1]
		cam.far = local.z + screen._mesh_radius + 10.0
