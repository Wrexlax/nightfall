class_name ControllerLayers
extends Node
## Steam Frame: the controllers drawn as layers, so they show in front
## of the screens, the menu and the keyboard. SteamVR draws every layer over
## Nightfall's own picture, so the controller models in that picture would be
## hidden behind them.
##
## Both controllers are drawn from each eye into one picture, laid on a square
## facing that eye and seen by that eye only, so the pair reads as solid 3D
## controllers: two layer pictures in all. The square sits at the
## controllers' middle distance; each eye's picture is taken from that eye, so
## what it shows lines up whatever the square's distance. The models are
## SteamVR's own (OpenXRRenderModelManager, XR_EXT_render_model).
##
## Lowest priority among the layers: the two pictures are taken only while
## KEEP_FREE more stay free (SteamVR allows Nightfall 13, LayerCensus), and
## given up first when something else needs one. Controllers without them are
## drawn in the 3D scene, as before. A second controller held too far from the
## first for one picture (beyond MAX_HALF_DEG round their middle) is drawn in
## the 3D scene.
##
## The eyes' positions can't be asked for on the main thread, where the engine
## (drawing on its own thread) refuses. They are read on the drawing thread, as the distance
## and direction from one eye to the other in the head's own space, and placed
## from the headset's pose each frame.

## Render layer 18: only the small cameras see it.
const VIS_LAYER := 1 << 17
## Each eye's picture, in pixels: both controllers held apart cover up to
## 2 x MAX_HALF_DEG. A second pair (SECOND_SIZE, one controller) for
## the controller held too far from the other, when there is room for it.
const SIZE := 1024
const SECOND_SIZE := 640
const MAX_HALF_DEG := 50.0
## Distance from a controller's middle that the picture must cover, metres.
const REACH := 0.13
## In front of the menu (1000), the keyboard (999) and notices (1100).
const SORT_ORDER := 1200
## Layer pictures left free while the controllers hold theirs: none; a refusal (LayerCensus) makes them give theirs up at once instead, and the
## refused layer gets one on its next try.
const KEEP_FREE := 0
## After a refusal, seconds before the controllers take pictures again.
const AFTER_REFUSAL_S := 2.0
## A pair not wanted for now (the hands brought together, a controller put
## down) is hidden but keeps its pictures this long before giving them up, so
## moving the hands apart and together again doesn't make new pictures each
## time.
const LINGER_S := 5.0
## The other controller goes back into the first pair only well inside it.
const BACK_TOGETHER_DEG := 40.0
const SIDES := ["right", "left"]

var main: Node
var log_to := Callable()
## Two sets of two pictures (one per eye): [0] for the controller in use (and
## the other when near enough), [1] for the other when held apart.
var _sets: Array = []
var _layered := {}
var _cooldown := 0.0
var _seen_refusals := 0
var _took_frame := -100
var _held_before_take := 0
var _light_done := false
## Half the step from the left eye to the right one, in the head's space.
var _half_eye := Vector3(0.032, 0.0, 0.0)
var _eyes_read := false
var _eyes_wait := 0.0
var _matte_done := {}
## Controller Color: [mesh, surface, matte material, own material] for each
## model surface, the colour on them (alpha 0 = Default, SteamVR's own look)
## and Controller Finish (0 Matte, 1 Glossy, 2 Soft).
var _surfaces: Array = []
var model_color := Color(0, 0, 0, 0)
var model_finish := 0
## The lamp's strength, and with it Soft's even glow: SteamVR's own controllers
## look the same beside these at this level (compared by eye in a headset).
const LAMP_LIGHT := 0.75
var _logged_batteries := false

## Whether a controller may take its two pictures with `free` layer pictures
## free now, or must give them up.
static func may_take(free: int) -> bool:
	return free >= KEEP_FREE + 2

static func must_give_up(free: int) -> bool:
	return free < KEEP_FREE

func _ready() -> void:
	for side in SIDES:
		_layered[side] = false
	_sets = [_make_set(0, SIZE), _make_set(1, SECOND_SIZE)]

## Read by the other hand's pointer, which gives way to the
## controllers while that hand isn't in use (XRInteraction).
var wanted_now := false
func holding_first_pair() -> bool:
	return not _sets.is_empty() and bool(_sets[0]["holding"])

func _make_set(index: int, size: int) -> Dictionary:
	var vps: Array = []
	var cams: Array = []
	var quads: Array = []
	for eye in 2:
		var vp := SubViewport.new()
		vp.name = "ControllerPicture_%d_%d" % [index, eye]
		vp.size = Vector2i(size, size)
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var cam := Camera3D.new()
		cam.cull_mask = VIS_LAYER
		cam.environment = _layer_env()
		cam.near = 0.01
		cam.far = 2.0
		vp.add_child(cam)
		cam.current = true
		add_child(vp)
		var q := OpenXRCompositionLayerQuad.new()
		q.name = "ControllerLayer_%d_%d" % [index, eye]
		q.eye_visibility = OpenXRCompositionLayer.EYE_VISIBILITY_LEFT if eye == 0 else OpenXRCompositionLayer.EYE_VISIBILITY_RIGHT
		q.set_sort_order(SORT_ORDER)
		q.set_enable_hole_punch(false)
		q.set_alpha_blend(true)
		q.visible = false
		main.xr_origin.add_child(q)
		vps.append(vp)
		cams.append(cam)
		quads.append(q)
	return {"index": index, "vps": vps, "cams": cams, "quads": quads, "holding": false, "unwanted_for": 0.0, "shown": false}

func _log(text: String) -> void:
	if log_to.is_valid():
		log_to.call(text)

## The model's meshes under a hand's render model manager.
static func meshes_under(root: Node, out: Array) -> void:
	for c in root.get_children():
		if c is MeshInstance3D:
			out.append(c)
		meshes_under(c, out)

func _process(delta: float) -> void:
	if main == null or main.xr_origin == null:
		return
	_main_camera_skips_layer()
	_light_reaches_layer()
	_eyes_wait -= delta
	if _eyes_wait <= 0.0:
		_eyes_wait = 5.0
		RenderingServer.call_on_render_thread(_read_eyes)
	if not _logged_batteries:
		_logged_batteries = true
		_log_controller_batteries()
	var census = main.get("layer_census")
	var wanted: bool = _eyes_read and main.is_xr_active and main.comp != null and main.comp.in_use and main.settings.controllers_in_front \
		and main.frame_controller_models != null and main.frame_controller_models.is_visible_in_tree()
	wanted_now = wanted
	# The hand in use first: it is the one kept if the two are too far apart.
	var order: Array = SIDES.duplicate()
	var active = main.xr_interaction.get("_active_hand") if main.get("xr_interaction") else null
	if active == "left":
		order.reverse()
	var meshes := {}
	var centres := {}
	for side in order:
		var root: Node3D = main._frame_model_managers.get(side)
		var list: Array = []
		if root != null:
			meshes_under(root, list)
		_make_matte(list)
		meshes[side] = list
		var box := AABB()
		var any := false
		for m: MeshInstance3D in list:
			if not m.is_visible_in_tree() or m.mesh == null:
				continue
			var bb: AABB = m.global_transform * m.get_aabb()
			box = bb.merge(box) if any else bb
			any = true
		if any and root.is_visible_in_tree():
			centres[side] = box.get_center()
	_cooldown -= delta
	var limit: int = census.effective_limit if census else LayerCensus.LIMIT
	var free: int = limit - (census.held_count() if census else 0)
	# A refusal since the last frame: the controllers give way at once. The
	# census works out the limit from the refused pictures themselves.
	var refused: int = census.refusals if census else 0
	if refused != _seen_refusals:
		_seen_refusals = refused
		for st in [_sets[1], _sets[0]]:
			if st.holding:
				_give_up(st, "SteamVR refused a layer picture")
				free += 2
		_cooldown = AFTER_REFUSAL_S
	# Which controller goes where: the one in use in the first pair, the other
	# with it when near enough, else in the second pair.
	var first: Array = []
	var second: Array = []
	var head: Transform3D = main.xr_camera.global_transform
	for side in order:
		if not centres.has(side):
			continue
		if first.is_empty():
			first.append(side)
			continue
		var pair := [centres[first[0]], centres[side]]
		var was_apart: bool = _sets[1].holding and _sets[1].shown and _layered.get(side, false)
		var together: bool = half_angle(head.origin, pair) <= deg_to_rad(BACK_TOGETHER_DEG if was_apart else MAX_HALF_DEG)
		if together:
			first.append(side)
		else:
			second.append(side)
	var want := [wanted and not first.is_empty(), wanted and not second.is_empty()]
	for i in [1, 0]:
		var st: Dictionary = _sets[i]
		if not st.holding:
			continue
		# A put-down controller stays drawn here: hiding the pictures
		# dropped SteamVR's model back into the 3D scene, at full strength
		# and lower resolution (the hand fade never reaches those models).
		if want[i]:
			st.unwanted_for = 0.0
			_set_shown(st, true)
		else:
			# Lingers hidden with its pictures.
			st.unwanted_for += delta
			_set_shown(st, false)
			if st.unwanted_for >= LINGER_S or not wanted:
				_give_up(st, "")
				free += 2
	for i in [1, 0]:
		if _sets[i].holding and must_give_up(free):
			_give_up(_sets[i], "a layer picture was needed")
			free += 2
	if _cooldown <= 0.0:
		for i in 2:
			if want[i] and not _sets[i].holding and not may_take(free) and (i == 0 or _sets[0].holding) and census:
				# Hidden layers (a closed menu or keyboard among them) give
				# their pictures up for the controllers; taken next frame.
				census.free_hidden_for_room(2 - free)
				break
			if want[i] and not _sets[i].holding and may_take(free) and (i == 0 or _sets[0].holding):
				_took_frame = Engine.get_process_frames()
				_held_before_take = limit - free
				_take(_sets[i])
				free -= 2
	for side in order:
		_layered[side] = (_sets[0].holding and _sets[0].shown and side in first) or (_sets[1].holding and _sets[1].shown and side in second)
	if _sets[0].holding and _sets[0].shown:
		_place(_sets[0], head, first.map(func(sd): return centres[sd]))
	if _sets[1].holding and _sets[1].shown:
		_place(_sets[1], head, second.map(func(sd): return centres[sd]))
	for side in order:
		_set_model_layers(meshes[side], _layered[side])

## Whether every point in `centres` (with REACH round each) fits one picture
## of at most MAX_HALF_DEG round their middle, seen from `eye`.
static func fits(eye: Vector3, centres: Array) -> bool:
	return half_angle(eye, centres) <= deg_to_rad(MAX_HALF_DEG)

## The angle from the line to the centres' middle out to the farthest edge.
static func half_angle(eye: Vector3, centres: Array) -> float:
	var mid := Vector3.ZERO
	for c: Vector3 in centres:
		mid += c
	mid /= float(centres.size())
	var axis := (mid - eye).normalized()
	var half := 0.0
	for c: Vector3 in centres:
		var to := c - eye
		var d := maxf(to.length(), 0.05)
		half = maxf(half, axis.angle_to(to) + asin(minf(REACH / d, 0.97)))
	return half

## The controllers in their layers get their own lamp, fixed to the head and
## shining where you look, so the side you see is always lit (the room's
## fixed lamp left whatever faced away from it nearly black). A light, like a
## mesh, is drawn only by cameras that see its render layer, so this lamp
## lights only the small pictures and the room's lamp stays out of them.
const HEADLAMP_TILT_DEG := -20.0   # from a little above the eyes
func _light_reaches_layer() -> void:
	if _light_done:
		return
	var cam: Node3D = main.get("xr_camera")
	if cam == null:
		return
	_light_done = true
	var lamp := DirectionalLight3D.new()
	lamp.name = "ControllerHeadlamp"
	lamp.layers = VIS_LAYER
	lamp.light_cull_mask = VIS_LAYER
	lamp.rotation_degrees = Vector3(HEADLAMP_TILT_DEG, 0.0, 0.0)
	lamp.light_energy = LAMP_LIGHT
	cam.add_child(lamp)
	_log("[CTRL-LAYER] headlamp on")

## The headset's own picture leaves out render layer 18.
func _main_camera_skips_layer() -> void:
	var cam: Camera3D = main.get("xr_camera")
	if cam and cam.cull_mask & VIS_LAYER:
		cam.cull_mask &= ~VIS_LAYER

## On the drawing thread: the step between the eyes, in the head's space.
func _read_eyes() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr == null or not xr.is_initialized() or xr.get_view_count() < 2:
		return
	var a: Transform3D = xr.get_transform_for_view(0, Transform3D())
	var b: Transform3D = xr.get_transform_for_view(1, Transform3D())
	var step := b.origin - a.origin
	if step.length() < 0.04 or step.length() > 0.09:
		return
	_half_eye = a.basis.inverse() * step * 0.5
	_eyes_read = true

func _take(st: Dictionary) -> void:
	for eye in 2:
		var q: OpenXRCompositionLayerQuad = st.quads[eye]
		var vp: SubViewport = st.vps[eye]
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		q.layer_viewport = vp
		q.visible = true
	st.holding = true
	st.shown = true
	st.unwanted_for = 0.0
	_log("[CONTROLLERS] %s drawn as layers (in front of the screens)" % ("controllers" if st.index == 0 else "the other controller, held apart,"))

## Hidden or shown again without giving the pictures up (Patch 0005 keeps a
## hidden layer's picture; LayerCensus still counts it as held).
func _set_shown(st: Dictionary, on: bool) -> void:
	if st.shown == on:
		return
	st.shown = on
	for eye in 2:
		(st.quads[eye] as OpenXRCompositionLayerQuad).visible = on
		(st.vps[eye] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func _give_up(st: Dictionary, why: String) -> void:
	for eye in 2:
		var q: OpenXRCompositionLayerQuad = st.quads[eye]
		q.visible = false
		# As LayerCensus does: no viewport, then shown and hidden again, so the
		# engine frees the picture (Patch 0005 keeps it for a hidden layer).
		q.layer_viewport = null
		q.visible = true
		q.visible = false
		(st.vps[eye] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	st.holding = false
	st.shown = false
	_log("[CONTROLLERS] %s back in the 3D scene%s" % ["controllers" if st.index == 0 else "the other controller", " (%s)" % why if why != "" else ""])

## Drawn only by the small cameras while layered, by the headset's picture
## otherwise.
func _set_model_layers(meshes: Array, layered: bool) -> void:
	for m: MeshInstance3D in meshes:
		if not m.has_meta("nf_ctl_layers"):
			m.set_meta("nf_ctl_layers", m.layers if m.layers != VIS_LAYER else 1)
		var want: int = VIS_LAYER if layered else int(m.get_meta("nf_ctl_layers"))
		if m.layers != want:
			m.layers = want

## Each eye's camera aimed at the shown controllers' middle, just wide enough
## for REACH round each; the square at that middle's distance, facing the eye,
## the size that picture covers there.
func _place(st: Dictionary, head: Transform3D, centres: Array) -> void:
	for eye in 2:
		var q: OpenXRCompositionLayerQuad = st.quads[eye]
		var eye_pos: Vector3 = head * (-_half_eye if eye == 0 else _half_eye)
		var mid := Vector3.ZERO
		for c: Vector3 in centres:
			mid += c
		if centres.is_empty():
			q.quad_size = Vector2(0.0001, 0.0001)
			continue
		mid /= float(centres.size())
		var to := mid - eye_pos
		var d := to.length()
		if d < 0.05:
			q.quad_size = Vector2(0.0001, 0.0001)
			continue
		var half := clampf(half_angle(eye_pos, centres), deg_to_rad(4.0), deg_to_rad(MAX_HALF_DEG + 5.0))
		var near := INF
		var far := 0.0
		for c: Vector3 in centres:
			var dc := (c - eye_pos).length()
			near = minf(near, dc)
			far = maxf(far, dc)
		var up: Vector3 = head.basis.y
		if absf(to.normalized().dot(up)) > 0.99:
			up = -head.basis.z
		var basis := Basis.looking_at(to, up)
		var cam: Camera3D = st.cams[eye]
		cam.global_transform = Transform3D(basis, eye_pos)
		cam.fov = rad_to_deg(2.0 * half)
		cam.near = maxf(0.01, near - REACH * 1.5)
		cam.far = far + REACH * 2.0
		var size := 2.0 * d * tan(half)
		q.quad_size = Vector2(size, size)
		q.global_transform = Transform3D(basis, eye_pos + to)

## Advanced > Controllers & Cursor > Controller Color: alpha 0 = Default.
func set_model_color(c: Color) -> void:
	model_color = c
	_refresh_surfaces()

## Advanced > Controllers & Cursor > Controller Finish.
func set_model_finish(f: int) -> void:
	if f == model_finish:
		return
	model_finish = f
	_refresh_surfaces()

## Soft's even glow: white light from all sides at this strength.
const SOFT_GLOW := 0.6
var _env: Environment
func _layer_env() -> Environment:
	if _env == null:
		var we = main.get("world_env")
		_env = (we.environment.duplicate() as Environment) if we and we.environment else Environment.new()
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.ambient_light_color = Color.WHITE
		_env.ambient_light_sky_contribution = 0.0
	_env.ambient_light_energy = SOFT_GLOW * LAMP_LIGHT if model_finish == 2 else 0.0
	return _env

func _refresh_surfaces() -> void:
	_layer_env()
	for s in _surfaces:
		if is_instance_valid(s[0]):
			(s[0] as MeshInstance3D).set_surface_override_material(s[1], _colored(s[2], s[3]))

const _RECOLOR_CODE := """shader_type spatial;
render_mode %s;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_tex = false;
uniform vec4 base : source_color = vec4(1.0);
uniform vec3 tint = vec3(1.0);   // linear (see _colored)
uniform float rough = 1.0;
uniform float spec = 0.2;
uniform float spec_own = 0.2;   // the parts that keep their own colour
void fragment() {
	vec4 c = base;
	if (has_tex) {
		c *= texture(tex, UV);
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float k = 1.0 - smoothstep(0.2, 0.4, l);
	ALBEDO = mix(c.rgb, tint * clamp(0.85 + 3.0 * l, 0.0, 1.0), k);
%s}
"""
static var _recolor_shaders := {}

## How much of the lamp's shine a surface painted in this colour gives back.
## The shine is white whatever the colour, so on a dark one it would be far
## brighter than the shell: it goes down with the colour's strongest part. It
## stops at a tenth of the lamp at full strength, so black still has a shape.
## (Reflection goes with SPECULAR squared: _colored() takes the root.)
static func shine_share(c: Color) -> float:
	var lin := c.srgb_to_linear()
	return maxf(maxf(lin.r, maxf(lin.g, lin.b)), 0.1 / LAMP_LIGHT)

## The surface's material for the picked finish and colour: Default keeps
## the model's own colours (Matte: our matte copy, Glossy: SteamVR's own
## material, Soft: the matte copy plus the even glow of _layer_env()); a
## colour uses the recolouring shader.
func _colored(matte: BaseMaterial3D, own: BaseMaterial3D) -> Material:
	if model_color.a <= 0.0:
		return own if model_finish == 1 else matte
	var both: bool = matte.cull_mode == BaseMaterial3D.CULL_DISABLED
	if not _recolor_shaders.has(both):
		var sh := Shader.new()
		sh.code = _RECOLOR_CODE % ["cull_disabled" if both else "cull_back",
			"\tROUGHNESS = rough;\n\tMETALLIC = 0.0;\n\tSPECULAR = mix(spec_own, spec, k);\n"]
		_recolor_shaders[both] = sh
	var m := ShaderMaterial.new()
	m.shader = _recolor_shaders[both]
	m.set_shader_parameter("rough", 0.35 if model_finish == 1 else 1.0)
	var shine := 0.5 if model_finish == 1 else 0.2
	m.set_shader_parameter("spec_own", shine)
	m.set_shader_parameter("spec", shine * sqrt(shine_share(model_color)))
	m.set_shader_parameter("has_tex", matte.albedo_texture != null)
	if matte.albedo_texture:
		m.set_shader_parameter("tex", matte.albedo_texture)
	m.set_shader_parameter("base", matte.albedo_color)
	# A Vector3 isn't converted from sRGB the way a Color is (the 3D drawing
	# works in linear light), so convert it here: same colour as the beam.
	var lin := model_color.srgb_to_linear()
	m.set_shader_parameter("tint", Vector3(lin.r, lin.g, lin.b))
	return m

## SteamVR's models, lit without shine: rough, not metallic (closer to how
## SteamVR shows them itself).
func _make_matte(meshes: Array) -> void:
	for m: MeshInstance3D in meshes:
		if m.mesh == null or _matte_done.has(m.get_instance_id()):
			continue
		_matte_done[m.get_instance_id()] = true
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat == null:
				continue
			var matte := mat.duplicate() as BaseMaterial3D
			matte.roughness = 1.0
			matte.metallic = 0.0
			matte.metallic_specular = 0.2
			_surfaces.append([m, i, matte, mat])
			m.set_surface_override_material(i, _colored(matte, mat))

## Once a run: the controllers' batteries as Linux lists them (scope Device in
## /sys/class/power_supply), level and state only, with the model name's
## digits masked (a name can carry a serial number), to see whether left and
## right can be told apart for showing the level on each controller.
func _log_controller_batteries() -> void:
	var dir := DirAccess.open(FramePowerWatch.ROOT)
	if dir == null:
		return
	var found: Array = []
	for name in dir.get_directories():
		var base := FramePowerWatch.ROOT.path_join(name)
		if FileAccess.get_file_as_string(base.path_join("scope")).strip_edges() != "Device":
			continue
		var model := FileAccess.get_file_as_string(base.path_join("model_name")).strip_edges()
		var masked := ""
		for ch in model:
			masked += "#" if ch >= "0" and ch <= "9" else ch
		found.append("%s %s%% %s" % [masked if masked != "" else "(no model name)",
			FileAccess.get_file_as_string(base.path_join("capacity")).strip_edges(),
			FileAccess.get_file_as_string(base.path_join("status")).strip_edges().to_lower()])
	_log("[CONTROLLERS] batteries the system lists: %s" % (", ".join(found) if not found.is_empty() else "none"))
