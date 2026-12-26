class_name BackgroundManager
extends RefCounted

var main

func _init(p_main):
	main = p_main

func create_backgrounds():
	_create_ash()
	_create_snow()
	_create_data()
	var active_bg = main.settings.background_mode - 1
	for i in range(main.bg_names.size()):
		var bg = main.get_node_or_null(main.bg_names[i])
		if bg:
			bg.visible = (i == active_bg)

## Steam Frame: Ash, Snow and Data over the room with Passthrough on
## and PT Fade above 0, as Night Sky is: each speck adds its light at the PT
## Fade strength (premultiplied, alpha 0, so the room still shows around and
## behind it, dimmed by PT Fade as with Black). `amount` 0..1; -1 puts the
## ordinary look back. The shaders are copies of the backgrounds' own, made
## here, so the ordinary ones are untouched.
static var _over_room_cache := {}
static func over_room_shader(base: Shader) -> Shader:
	if _over_room_cache.has(base.code):
		return _over_room_cache[base.code]
	var code := base.code.replace("render_mode unshaded,", "render_mode unshaded, blend_premul_alpha,")
	code = code.replace(";\n\nvoid fragment()", ";\nuniform float fade = 0.5;\n\nvoid fragment()")
	var end := code.rstrip("\n ").length() - 1 # the fragment's closing brace
	code = code.substr(0, end) + "\tALBEDO = ALBEDO * ALPHA * fade;\n\tEMISSION = vec3(0.0);\n\tALPHA = 0.0;\n}\n"
	var sh := Shader.new()
	sh.code = code
	_over_room_cache[base.code] = sh
	return sh

func set_over_room(amount: float) -> void:
	for name in main.bg_names:
		var bg = main.get_node_or_null(name)
		if bg == null or bg.draw_pass_1 == null:
			continue
		var mat = bg.draw_pass_1.material
		if not (mat is ShaderMaterial):
			continue
		if not mat.has_meta("nf_shader"):
			mat.set_meta("nf_shader", mat.shader)
		var own: Shader = mat.get_meta("nf_shader")
		var want: Shader = over_room_shader(own) if amount >= 0.0 else own
		if mat.shader != want:
			mat.shader = want
		if amount >= 0.0:
			mat.set_shader_parameter("fade", amount)

func hide_all():
	for name in main.bg_names:
		var bg = main.get_node_or_null(name)
		if bg:
			bg.visible = false
			bg.emitting = false

# Spawns a standalone duplicate of one background's particle system under an
# arbitrary parent, for the composition-space equirect capture (2026-08-24,
# see main.gd's comp_bg_equirect comment) - a separate instance, not the
# same node reparented, so the normal-projection-mode original (still used
# whenever comp.in_use is false) is untouched. capture_mode=true positions
# it at bg_offsets[bg_index] directly (the capture camera sits at the
# capture viewport's own local origin, standing in for "at the user"),
# instead of main.xr_camera.global_position + offset (meaningless in a
# separate viewport's own coordinate space).
func create_capture_instance(bg_index: int, parent: Node) -> GPUParticles3D:
	match bg_index:
		0: return _create_ash(parent, true)
		1: return _create_snow(parent, true)
		2: return _create_data(parent, true)
		_: return null

# Ash/snow/data read as much faster once captured into the equirect background
# than in normal projection mode, since the capture camera sits close to the
# particles with a wide FOV - halve their playback speed in capture_mode to
# compensate (starfield's particles barely move, so it's left untouched).
func _create_ash(parent: Node = null, capture_mode: bool = false) -> GPUParticles3D:
	var particles = GPUParticles3D.new()
	particles.name = "Ash"
	particles.emitting = true
	particles.amount = 200
	particles.lifetime = 4.0
	particles.explosiveness = 0.0
	particles.randomness = 1.0
	particles.fixed_fps = 30
	particles.local_coords = true
	particles.visible = false
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(30, 30, 30)
	mat.particle_flag_disable_z = false
	mat.gravity = Vector3.ZERO
	mat.direction = Vector3(0, 0, 1)
	mat.spread = 30.0
	mat.initial_velocity_min = 15.0
	mat.initial_velocity_max = 35.0
	particles.process_material = mat
	var dot = SphereMesh.new()
	dot.radius = 0.04
	dot.height = 0.08
	var sh = load("res://src/shaders/warp.gdshader")
	var sm = ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = -128
	dot.material = sm
	particles.draw_pass_1 = dot
	particles.sorting_offset = -100.0
	particles.speed_scale = 0.5 if capture_mode else 1.0
	particles.position = Vector3.ZERO if capture_mode else main.xr_camera.global_position
	(parent if parent else main).add_child(particles)
	return particles

func _create_snow(parent: Node = null, capture_mode: bool = false) -> GPUParticles3D:
	var particles = GPUParticles3D.new()
	particles.name = "Snow"
	particles.emitting = true
	particles.amount = 150
	particles.lifetime = 15.0
	particles.explosiveness = 0.0
	particles.randomness = 1.0
	particles.fixed_fps = 30
	particles.local_coords = true
	# The box the renderer tests against the view to decide whether to
	# draw the snow at all. Godot's default is 8 m across around the emitter,
	# which sits 10 m overhead (bg_offsets), so looking down past it hid
	# every flake at once. The flakes fall from there for 15 s (up to about
	# 130 m with gravity), so the box covers all of that, with the head
	# inside it.
	particles.visibility_aabb = AABB(Vector3(-30, -140, -30), Vector3(60, 150, 60))
	particles.visible = false
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(20, 2, 20)
	mat.particle_flag_disable_z = false
	mat.gravity = Vector3(0, -1.0, 0)
	mat.direction = Vector3(0, -1, 0)
	mat.spread = 15.0
	mat.initial_velocity_min = 0.3
	mat.initial_velocity_max = 1.0
	particles.process_material = mat
	var flake = QuadMesh.new()
	flake.size = Vector2(0.075, 0.075)
	var sh = load("res://src/shaders/snow.gdshader")
	var sm = ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = -128
	flake.material = sm
	particles.draw_pass_1 = flake
	particles.sorting_offset = -100.0
	particles.speed_scale = 0.5 if capture_mode else 1.0
	particles.position = Vector3(0, 10, 0) if capture_mode else main.xr_camera.global_position + Vector3(0, 10, 0)
	(parent if parent else main).add_child(particles)
	return particles

func _create_data(parent: Node = null, capture_mode: bool = false) -> GPUParticles3D:
	var particles = GPUParticles3D.new()
	particles.name = "Data"
	particles.emitting = true
	particles.amount = 250
	particles.lifetime = 6.0
	particles.explosiveness = 0.0
	particles.randomness = 1.0
	particles.fixed_fps = 30
	particles.local_coords = true
	particles.visible = false
	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(50, 2, 50)
	mat.particle_flag_disable_z = false
	mat.gravity = Vector3(0, 3.0, 0)
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 5.0
	mat.initial_velocity_min = 1.0
	mat.initial_velocity_max = 3.0
	particles.process_material = mat
	var quad = QuadMesh.new()
	quad.size = Vector2(0.3, 1.0)
	var sh = load("res://src/shaders/datastream.gdshader")
	var sm = ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = -128
	quad.material = sm
	particles.draw_pass_1 = quad
	particles.sorting_offset = -100.0
	particles.speed_scale = 0.5 if capture_mode else 1.0
	particles.position = Vector3(0, -3, 0) if capture_mode else main.xr_camera.global_position + Vector3(0, -3, 0)
	(parent if parent else main).add_child(particles)
	return particles
