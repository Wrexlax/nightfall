class_name NightSky
extends Node3D

## Steam Frame: Background "Night Sky". Distant mountain ridges with a
## dusky glow behind them, and stars above, with a faint band across the sky.
##
## Cheap to show: the sky is worked out once, into a 4096x2048 picture of the
## whole sphere (a canvas shader in a SubViewport that renders once), and from
## then on it is one textured sphere around the head, behind everything.
## Hidden, everything is freed again (the picture is 32 MB).

const RADIUS := 300.0
const BAKE_SIZE := Vector2i(4096, 2048)

## 0: Night Sky (sparse pinpoint stars, northern lights, a nebula, a far
##    galaxy, now and then a shooting star, and three mountain ranges with
##    depth and relief);
## 1: (unused);
## 2: Clear Night (Night Sky without the northern lights and the nebula: the
##    same sparse stars, the galaxy, the shooting stars);
## 3, 4, 5: (unused);
## 6: Nightfall: Night Sky's picture with a meteor shower: several
##    shooting stars at once, mostly long ones and fireballs, all streaming
##    away from one point in the sky (the radiant);
## 13: Artemis, a ready-made picture (READY_FILES): read and unpacked on a
##    worker thread, nothing drawn on the headset. The stretch around the
##    horizon comes as a second, sharper picture (READY_BANDS).
var variant := 0
## With "Artemis (layers)" the headset's compositor
## draws the sky up to 55 degrees from one layer (SkyLayers), and this sphere
## only the patch straight overhead
## (from overhead_from_deg, faded in over 5 degrees; -1: the whole sky). Set
## before show_sky().
var overhead_from_deg := -1.0
const NIGHTFALL := 6
## 7 to 12 and 14 to 18 are not used.
## 13: standing in Schlüter, a real crater near the Moon's
## western edge as seen from Earth (5.9 S, 83.3 W, 89 km wide), its land
## from NASA's LOLA and JAXA's Kaguya height map (SLDEM2015; see
## steam-frame/package/NOTICE-moon-terrain.txt), 15 km from its central peak.
## The Earth at its true size there (1.9 degrees) over the rim; the sky as
## an eye sees it (catalogue stars to magnitude 6.5 over
## the photograph's glow).
const READY_ARTEMIS_SCHLUTER := 13
## The ready-made skies: 4096x2048, lossless WebP. Drawn
## at twice the size with 16-bit floats, then made smaller.
## The ".bin" keeps the engine from importing them as textures: an imported
## one would need its import settings kept in step (smaller copies on, no
## lossy compression), and those files are not kept in the repository.
const READY_FILES := {
	READY_ARTEMIS_SCHLUTER: "res://src/assets/sky/artemis_schluter.webp.bin",
}
## The horizon at twice the sharpness, for skies with land: 8192
## wide, from BAND_TOP to BAND_BOTTOM down the sky picture (14.8 degrees
## above the horizon to 2.1 below). Mountains at the whole picture's 11
## texels a degree are a blur beside the headset's own sharpness; the whole
## sky at this sharpness would be four times the memory. Stars in the band
## are as soft as everywhere else (narrower ones twinkle).
const READY_BANDS := {
	READY_ARTEMIS_SCHLUTER: "res://src/assets/sky/artemis_schluter_band.webp.bin",
}
const BAND_TOP := 0.5 - 336.0 / 4096.0
const BAND_BOTTOM := 0.5 + 48.0 / 4096.0
## The sky overhead as its own picture, for the ready-made skies. The
## sky picture is a map of the whole sphere, and like a map of the earth it
## is stretched out sideways toward its top edge: the point overhead is its
## whole top row. Shown small, such a picture is read from smoothed copies,
## smoothed equally across and down; near the top that is far too much down
## the picture, and it draws each star out into a streak pointing overhead.
## The cap is the sky within CAP_ANGLE of overhead, seen flat from below
## (every direction the same scale), 2048 square; the display shader fades
## it in between 52 and 58 degrees up.
const READY_CAPS := {
	READY_ARTEMIS_SCHLUTER: "res://src/assets/sky/artemis_schluter_cap.webp.bin",
}
const CAP_ANGLE := deg_to_rad(40.0)
## Artemis read one picture per pixel
## (see _lean_code()).
const READY_LEAN := {
	READY_ARTEMIS_SCHLUTER: true,
}
## Where the app's log lines go (main sets it); none in tests.
var log_to := Callable()
var _load_started_ms := 0
var _load_worker_ms := 0
## The sky over the room in passthrough (PT Fade: Fade With Background).
## -1: shown normally; 0..1: added over the room at that strength, with the
## room showing through the rest (see _see_through_shader()).
var _see_through := -1.0
var _mip_task := -1
var _mip_image: Image
var _band_image: Image
var _cap_image: Image
var _mip_variant := -1
var _meteor_wait := 8.0
var _viewport: SubViewport
var _sphere: MeshInstance3D
var _frames_since_bake := -1
var _show_mat: ShaderMaterial
## Finished skies, kept for this run so picking one again is instant.
static var _baked := {}
## Their sharper horizon bands, where they have one (READY_BANDS).
static var _bands := {}
## And their pictures of the sky overhead (READY_CAPS).
static var _caps := {}

## Which sky picture this background draws: Nightfall shares Night Sky's,
## drawn once and kept, so it costs no more memory.
func picture() -> int:
	return 0 if variant == NIGHTFALL else variant

func show_sky(which: int = 0) -> void:
	if _sphere != null and which != variant:
		hide_sky()
	variant = which
	if _sphere == null:
		_build()
	visible = true

func set_see_through(amount: float) -> void:
	_see_through = amount
	_meteors_over_room()
	if _show_mat == null:
		return
	var tex = _show_mat.get_shader_parameter("sky")
	var band = _show_mat.get_shader_parameter("band")
	var cap = _show_mat.get_shader_parameter("cap")
	var banded: bool = READY_BANDS.has(picture())
	var capped: bool = READY_CAPS.has(picture())
	var lean: bool = READY_LEAN.has(picture())
	var want: Shader = _see_through_shader(banded, capped, lean, overhead_from_deg) if amount >= 0.0 else _show_shader(banded, capped, lean, overhead_from_deg)
	if _show_mat.shader.code != want.code:
		_show_mat.shader = want
		_show_mat.set_shader_parameter("sky", tex)
		if banded:
			_show_mat.set_shader_parameter("band", band)
		if capped:
			_show_mat.set_shader_parameter("cap", cap)
	if amount >= 0.0:
		_show_mat.set_shader_parameter("fade", amount)

func hide_sky() -> void:
	visible = false
	for f in _meteors:
		f.free_nodes()
	_meteors.clear()
	if _sphere:
		_sphere.queue_free()
		_sphere = null
	if _viewport:
		_viewport.queue_free()
		_viewport = null
	_frames_since_bake = -1

func is_shown() -> bool:
	return visible and _sphere != null

func _build() -> void:
	_show_mat = ShaderMaterial.new()
	var banded: bool = READY_BANDS.has(picture())
	var capped: bool = READY_CAPS.has(picture())
	var lean: bool = READY_LEAN.has(picture())
	_show_mat.shader = _see_through_shader(banded, capped, lean, overhead_from_deg) if _see_through >= 0.0 else _show_shader(banded, capped, lean, overhead_from_deg)
	if _see_through >= 0.0:
		_show_mat.set_shader_parameter("fade", _see_through)
	_show_mat.render_priority = -100
	if _baked.has(picture()):
		_show_mat.set_shader_parameter("sky", _baked[picture()])
		if banded:
			_show_mat.set_shader_parameter("band", _bands[picture()])
		if capped:
			_show_mat.set_shader_parameter("cap", _caps[picture()])
	elif READY_FILES.has(picture()):
		_start_load()
	else:
		_start_bake()
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	mesh.radial_segments = 96
	mesh.rings = 48
	_sphere = MeshInstance3D.new()
	_sphere.name = "NightSkySphere"
	_sphere.mesh = mesh
	_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere.material_override = _show_mat
	# Until the ready-made picture is in, nothing: an empty sphere is white.
	_sphere.visible = _baked.has(picture()) or not READY_FILES.has(picture())
	add_child(_sphere)
	if variant in [0, 2, 3, NIGHTFALL]:
		_build_meteors()

func _start_bake() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "NightSkyBake"
	_viewport.size = BAKE_SIZE
	_viewport.disable_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.size = Vector2(BAKE_SIZE)
	var bake := ShaderMaterial.new()
	bake.shader = _bake_shader()
	bake.set_shader_parameter("subtle", 0.0 if picture() == 1 else 1.0)
	bake.set_shader_parameter("sparse", 0.0 if picture() == 1 else 1.0)
	bake.set_shader_parameter("extras", 1.0 if picture() in [0, 3] else 0.0)
	bake.set_shader_parameter("soft", 1.0) # soft stars on every sky
	bake.set_shader_parameter("relief", 1.0 if picture() == 0 else 0.0) # Night Sky's mountains
	bake.set_shader_parameter("galaxy", 0.0 if picture() == 1 else 1.0)
	rect.material = bake
	_viewport.add_child(rect)
	add_child(_viewport)
	_show_mat.set_shader_parameter("sky", _viewport.get_texture())
	_frames_since_bake = 0

## The ready-made sky. Read, unpacked and given its smaller copies
## on a worker thread; _finish_mipmaps() then shows it, as a drawn one.
func _start_load() -> void:
	if _mip_task >= 0:
		_finish_mipmaps()
	_mip_image = null
	_band_image = null
	_cap_image = null
	_mip_variant = picture()
	_load_started_ms = Time.get_ticks_msec()
	_mip_task = WorkerThreadPool.add_task(_read_picture.bind(_mip_variant), false, "Night sky picture")

func _read_picture(which: int) -> void:
	var t0 := Time.get_ticks_msec()
	var img := read_gpu_ready(READY_FILES[which])
	var band: Image = read_gpu_ready(READY_BANDS[which]) if READY_BANDS.has(which) else null
	var cap: Image = read_gpu_ready(READY_CAPS[which]) if READY_CAPS.has(which) else null
	if img != null and (band != null or not READY_BANDS.has(which)) and (cap != null or not READY_CAPS.has(which)):
		if not img.has_mipmaps():
			img.generate_mipmaps()
		if band != null and not band.has_mipmaps():
			band.generate_mipmaps()
		if cap != null and not cap.has_mipmaps():
			cap.generate_mipmaps()
		_band_image = band
		_cap_image = cap
		_mip_image = img
	_load_worker_ms = Time.get_ticks_msec() - t0

## A picture the graphics chip reads compressed (ASTC 4x4, mipmaps made
## ahead), beside its WebP as NAME.astc.bin: a quarter of the memory traffic,
## which is what an uncompressed sky costs in power. Made by
## tools/sky_trial/gpu_pictures.gd. Falls back to the WebP when there is none.
const GPU_MAGIC := "NFA1"

static func gpu_file(file: String) -> String:
	return file.trim_suffix(".webp.bin") + ".astc.bin"

static func read_gpu_ready(file: String) -> Image:
	var raw := FileAccess.get_file_as_bytes(gpu_file(file)) if FileAccess.file_exists(gpu_file(file)) else PackedByteArray()
	if raw.size() > 16 and raw.slice(0, 4).get_string_from_ascii() == GPU_MAGIC:
		var w := raw.decode_u32(4)
		var h := raw.decode_u32(8)
		var fmt := raw.decode_u32(12)
		var img := Image.create_from_data(w, h, true, fmt, raw.slice(16))
		if img != null and not img.is_empty():
			return img
	return read_ready_made(file)

## A shipped picture; null when it is missing or does not read.
static func read_ready_made(file: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(file)
	var img := Image.new()
	if bytes.is_empty() or img.load_webp_from_buffer(bytes) != OK or img.is_empty():
		return null
	return img

## Once drawn, the picture is copied out and kept for this run, so picking
## the same sky again shows it at once instead of drawing it again (drawing
## it is what made the frame rate dip for a moment right after picking).
##
## Smaller, smoothed copies (mipmaps) are made too, on a worker thread:
## where the sky's fine detail is smaller than
## a pixel the headset reads a smoothed copy, so bright stars shimmer less.
func _copy_out_bake() -> void:
	if _mip_task >= 0:
		_finish_mipmaps()
	_mip_image = _viewport.get_texture().get_image()
	_mip_variant = picture()
	_mip_task = WorkerThreadPool.add_task(_make_mipmaps, false, "Night sky mipmaps")

func _make_mipmaps() -> void:
	if _mip_image != null and not _mip_image.is_empty():
		_mip_image.generate_mipmaps()

func _finish_mipmaps() -> void:
	WorkerThreadPool.wait_for_task_completion(_mip_task)
	_mip_task = -1
	if _mip_image == null or _mip_image.is_empty():
		if READY_FILES.has(_mip_variant) and log_to.is_valid():
			log_to.call("[SKY] the ready-made sky picture is missing or did not read: %s" % READY_FILES[_mip_variant])
		return
	var t0 := Time.get_ticks_msec()
	var tex := ImageTexture.create_from_image(_mip_image)
	_mip_image = null
	if _band_image != null:
		_bands[_mip_variant] = ImageTexture.create_from_image(_band_image)
		_band_image = null
	if _cap_image != null:
		_caps[_mip_variant] = ImageTexture.create_from_image(_cap_image)
		_cap_image = null
	_baked[_mip_variant] = tex
	if READY_FILES.has(_mip_variant) and log_to.is_valid():
		# For the log: how long until the sky showed, and how long the drawing
		# thread itself was held (handing the picture over).
		log_to.call("[SKY] ready-made picture shown %d ms after it was picked (%d ms reading and unpacking on a worker thread; the drawing thread held %d ms)"
			% [Time.get_ticks_msec() - _load_started_ms, _load_worker_ms, Time.get_ticks_msec() - t0])
	if picture() == _mip_variant and _show_mat and _sphere:
		_show_mat.set_shader_parameter("sky", tex)
		if _bands.has(_mip_variant):
			_show_mat.set_shader_parameter("band", _bands[_mip_variant])
		if _caps.has(_mip_variant):
			_show_mat.set_shader_parameter("cap", _caps[_mip_variant])
		_sphere.visible = true
		if _viewport:
			_viewport.queue_free()
			_viewport = null

# --- shooting stars -----------------------------------------------------------
# Now and then (every 20 to 70 s) a streak crosses part of the sky: one small
# quad, drawn only then. Each one is different, the way real ones are.
# They all burn up at about the same height (80 to 120 km), so one low over
# the mountains is several times farther away than one overhead: smaller,
# fainter and slower across the sky. How long a streak looks depends on its
# angle: most are short and quick, some skim across in a long line, and now
# and then a bright one (a fireball) lasts a second or two, flickers, takes
# on a green or orange tint, flares near its end and leaves a faint glowing
# train for a moment.
const METEOR_DIST := 250.0
const METEOR_LOWEST := 14.0 # degrees: stays clear of the highest ridges
const KIND_ORDINARY := 0
const KIND_LONG := 1
const KIND_FIREBALL := 2
## Rare: 4 to 8 seconds across a large part of the sky, skimming in
## at a shallow angle, a blue-green head and a yellow-orange tail, pulsing as
## it breaks up, and a long train that glows green, then dull orange-red.
const KIND_GREAT := 3
## How far a train bends as it drifts (across its quad); real trains bend
## only a little.
const TRAIN_WIGGLE_GREAT := 0.075
const TRAIN_WIGGLE_FIREBALL := 0.045

## One shooting star and the train it may leave: two small quads, reused.
class Flight:
	var mesh: MeshInstance3D
	var mat: ShaderMaterial
	var train: MeshInstance3D
	var train_mat: ShaderMaterial
	var t := -1.0
	var train_t := -1.0
	var train_seconds := 2.0
	var m := {}
	var from := Vector3.ZERO
	var dir := Vector3.ZERO
	var train_base := Transform3D()
	var train_drift := Vector3.ZERO

	func flying() -> bool:
		return t >= 0.0

	func free_nodes() -> void:
		if is_instance_valid(mesh):
			mesh.queue_free()
		if is_instance_valid(train):
			train.queue_free()

var _meteors: Array = []
## Nightfall's shower: the point its meteors stream away from.
var _radiant := Vector3.UP

func _build_meteors() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var count := 7 if variant == NIGHTFALL else 1
	for i in count:
		var f := Flight.new()
		f.mat = ShaderMaterial.new()
		f.mat.shader = _meteor_shader()
		f.mat.render_priority = -99
		f.mesh = _quad_node("ShootingStar", quad, f.mat)
		f.train_mat = ShaderMaterial.new()
		f.train_mat.shader = _train_shader()
		f.train_mat.render_priority = -99
		f.train = _quad_node("ShootingStarTrain", quad, f.train_mat)
		_meteors.append(f)
	_meteors_over_room()
	if variant == NIGHTFALL:
		var lon := randf() * TAU
		var lat := deg_to_rad(randf_range(35.0, 60.0))
		_radiant = Vector3(cos(lat) * sin(lon), sin(lat), -cos(lat) * cos(lon))
		_meteor_wait = randf_range(0.5, 2.0)
	else:
		_meteor_wait = randf_range(6.0, 25.0)

## The shooting stars over the room at PT Fade's strength, as the sky.
func _meteors_over_room() -> void:
	var k: float = _see_through if _see_through >= 0.0 else 1.0
	for f in _meteors:
		f.mat.set_shader_parameter("over_room", k)
		f.train_mat.set_shader_parameter("over_room", k)

func _quad_node(node_name: String, quad: QuadMesh, mat: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = quad
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node

## What this shooting star is like: picked at random, or `kind` for a preview.
static func meteor_look(kind: int, elevation_deg: float) -> Dictionary:
	# 1 overhead (nearest), 0 low over the mountains (several times farther).
	var near := smoothstep(METEOR_LOWEST, 60.0, elevation_deg)
	# A fireball stays striking even low down.
	var far_size := lerpf(0.8 if kind >= KIND_FIREBALL else 0.6, 1.0, near)
	var m := {"kind": kind, "near": near}
	match kind:
		KIND_GREAT:
			m["seconds"] = randf_range(4.0, 8.0)
			m["arc"] = randf_range(0.6, 1.0)
			m["length"] = randf_range(60.0, 85.0)
			m["width"] = randf_range(2.0, 2.8)
			m["bright"] = randf_range(2.6, 3.4)
			m["head"] = Color(0.55, 1.0, 0.85) if randf() < 0.7 else Color(0.8, 0.95, 1.0)
			m["tail"] = Color(1.0, 0.8, 0.5)
			m["train"] = true
		KIND_FIREBALL:
			m["seconds"] = randf_range(1.3, 2.4)
			m["arc"] = randf_range(0.22, 0.38)
			m["length"] = randf_range(34.0, 52.0)
			m["width"] = randf_range(1.3, 1.9)
			m["bright"] = randf_range(1.8, 2.6)
			m["head"] = Color(0.62, 1.0, 0.72) if randf() < 0.6 else Color(1.0, 0.74, 0.46)
			m["train"] = true
		KIND_LONG:
			m["seconds"] = randf_range(0.9, 1.7)
			m["arc"] = randf_range(0.24, 0.46)
			m["length"] = randf_range(30.0, 46.0)
			m["width"] = randf_range(0.6, 0.9)
			m["bright"] = randf_range(0.7, 1.1)
			m["head"] = Color(0.92, 0.96, 1.0)
			m["train"] = randf() < 0.25
		_:
			m["seconds"] = randf_range(0.25, 0.7)
			m["arc"] = randf_range(0.05, 0.17)
			m["length"] = randf_range(10.0, 28.0)
			m["width"] = randf_range(0.45, 0.8)
			m["bright"] = randf_range(0.45, 1.0)
			m["head"] = Color(0.85, 0.92, 1.0) if randf() < 0.75 else Color(1.0, 0.95, 0.85)
			m["train"] = false
	if not m.has("tail"):
		m["tail"] = Color(0.88, 0.93, 1.0)
	# Where along its flight it burns hardest (a fireball's flare). Its
	# train is brightest there; after it the meteor goes on fainter and
	# smaller, leaving little train.
	m["flare"] = randf_range(0.55, 0.8) if kind == KIND_GREAT else (randf_range(0.6, 0.82) if kind == KIND_FIREBALL else 0.92)
	# Farther ones: smaller, fainter, and they cross less of the sky in the
	# same time.
	m["arc"] *= lerpf(0.55, 1.0, near)
	m["length"] *= far_size
	m["width"] *= far_size
	m["bright"] *= lerpf(0.6, 1.0, near)
	m["flicker"] = randf() * 100.0
	return m

## The kind of the next one: in Nightfall's shower mostly long ones and
## fireballs; otherwise as in a normal night sky.
func _pick_kind() -> int:
	var r := randf()
	if variant == NIGHTFALL:
		if r < 0.08:
			return KIND_GREAT
		return KIND_FIREBALL if r < 0.43 else (KIND_LONG if r < 0.75 else KIND_ORDINARY)
	if r < 0.01:
		return KIND_GREAT
	return KIND_ORDINARY if r < 0.74 else (KIND_LONG if r < 0.95 else KIND_FIREBALL)

func _start_meteor(kind: int = -1) -> void:
	# A free one, preferably one whose train has faded too.
	var f: Flight = null
	for c in _meteors:
		if not c.flying() and (f == null or (f.train_t >= 0.0 and c.train_t < 0.0)):
			f = c
	if f == null:
		return
	if kind < 0:
		kind = _pick_kind()
	if variant == NIGHTFALL:
		# The shower fills the part of the sky around its radiant (12 to 75
		# degrees from it), so facing that way shows most of it.
		f.from = _near_radiant()
	else:
		# Low ones are as common as high ones across the sky's area.
		var e := asin(lerpf(sin(deg_to_rad(METEOR_LOWEST)), sin(deg_to_rad(72.0)), randf()))
		var lo := randf() * TAU
		f.from = Vector3(cos(e) * sin(lo), sin(e), -cos(e) * cos(lo))
	var elevation := rad_to_deg(asin(clampf(f.from.y, -1.0, 1.0)))
	f.m = meteor_look(kind, elevation)
	var east := Vector3.UP.cross(f.from).normalized()
	var down := f.from.cross(east).normalized()
	var a := randf() * TAU
	if variant == NIGHTFALL:
		# Away from the radiant. Seen near it, a meteor comes almost straight
		# at you and draws a short streak; far from it, a long one.
		var away: Vector3 = -_radiant + f.from * f.from.dot(_radiant)
		if away.length() < 0.05:
			away = down
		f.dir = away.normalized()
		var apart := acos(clampf(f.from.dot(_radiant), -1.0, 1.0))
		var foreshorten := lerpf(0.4, 1.0, smoothstep(0.0, deg_to_rad(55.0), apart))
		f.m["arc"] *= foreshorten
		f.m["length"] *= foreshorten
	else:
		# Across the sky and downward; a skimming one runs flatter.
		var drop := 0.08 if kind == KIND_GREAT else (0.2 if kind == KIND_LONG else 0.35)
		f.dir = (east * cos(a) + down * (drop + (1.0 - drop) * absf(sin(a)))).normalized()
	# Never down into the mountains: a path that would end too low is
	# shortened, and if that isn't enough it runs level.
	for i in 6:
		var end: Vector3 = f.from * cos(f.m["arc"]) + f.dir * sin(f.m["arc"])
		if rad_to_deg(asin(clampf(end.normalized().y, -1.0, 1.0))) >= METEOR_LOWEST - 2.0:
			break
		if i < 5:
			f.m["arc"] *= 0.8
		else:
			f.dir = (east * signf(f.dir.dot(east) + 0.0001)).normalized()
	f.mat.set_shader_parameter("head_tint", f.m["head"])
	f.mat.set_shader_parameter("tail_tint", f.m["tail"])
	f.t = 0.0
	f.mesh.visible = true

func _near_radiant() -> Vector3:
	var side := _radiant.cross(Vector3.UP).normalized()
	var up := side.cross(_radiant).normalized()
	for i in 12:
		var d := deg_to_rad(randf_range(12.0, 75.0))
		var a := randf() * TAU
		var p := (_radiant * cos(d) + (side * cos(a) + up * sin(a)) * sin(d)).normalized()
		if rad_to_deg(asin(clampf(p.y, -1.0, 1.0))) >= METEOR_LOWEST:
			return p
	return _radiant

## How bright the streak is along its flight, 0..1 of the way: it brightens
## quickly and goes out quickly; a fireball flickers and flares near its end.
static func meteor_brightness(m: Dictionary, t: float) -> float:
	var b := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.72, 1.0, t))
	var flare := float(m.get("flare", 0.8))
	if m.get("kind", 0) == KIND_FIREBALL:
		b = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.9, 1.0, t))
		b *= 0.82 + 0.18 * sin(t * 47.0 + float(m.get("flicker", 0.0))) * sin(t * 23.0)
		# Brightening to its flare, then going on fainter.
		b *= lerpf(0.75, 1.0, smoothstep(0.0, flare, t)) * lerpf(1.0, AFTER_FLARE, smoothstep(flare, flare + 0.04, t))
		b += 0.7 * exp(-pow((t - flare) / 0.045, 2.0))
	elif m.get("kind", 0) == KIND_GREAT:
		# Brightens more slowly, flickers, and flares as pieces break off:
		# a smaller flare before the great one, then fainter to the end.
		b = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.9, 1.0, t))
		b *= 0.85 + 0.15 * sin(t * 61.0 + float(m.get("flicker", 0.0))) * sin(t * 29.0)
		b *= lerpf(1.0, AFTER_FLARE, smoothstep(flare, flare + 0.04, t))
		b += 0.4 * exp(-pow((t - (flare - 0.22)) / 0.03, 2.0))
		b += 0.75 * exp(-pow((t - flare) / 0.035, 2.0))
	return b * float(m.get("bright", 1.0))

## A fireball after its flare: this bright (of before), and this big.
const AFTER_FLARE := 0.45
const AFTER_FLARE_SIZE := 0.7
static func meteor_size(m: Dictionary, t: float) -> float:
	if int(m.get("kind", 0)) < KIND_FIREBALL:
		return 1.0
	var flare := float(m.get("flare", 0.8))
	return lerpf(1.0, AFTER_FLARE_SIZE, smoothstep(flare, flare + 0.04, t))

static func _place_on_path(f: Flight, node: MeshInstance3D, ang: float, length: float, width: float) -> void:
	var p := (f.from * cos(ang) + f.dir * sin(ang)).normalized()
	var tangent := (f.dir * cos(ang) - f.from * sin(ang)).normalized()
	var z := -p
	var y := z.cross(tangent).normalized()
	node.transform = Transform3D(Basis(tangent * length, y * width, z), p * METEOR_DIST)

func meteor_step(delta: float) -> void:
	if _meteors.is_empty():
		return
	for f in _meteors:
		_step_flight(f, delta)
	_meteor_wait -= delta
	if _meteor_wait <= 0.0:
		_start_meteor()
		if variant == NIGHTFALL:
			# Now and then two or three together.
			if randf() < 0.3:
				_start_meteor()
				if randf() < 0.35:
					_start_meteor()
			_meteor_wait = randf_range(0.6, 3.0)
		else:
			# The single one: the wait starts when it has gone.
			_meteor_wait = INF

## A train forms behind the head while the meteor flies, growing along the
## path it has covered and brightening with it, then lingers and fades after
## the meteor has gone.
const TRAIN_FROM := 0.15 # of the path: where the train begins
const TRAIN_GLOW := 0.9

## The train's quad is several times wider than the glow itself, so the
## glow has room to bend into a wave as it ages.
const TRAIN_QUAD_WIDTH := 8.0

func _place_train(f: Flight, upto: float) -> void:
	var arc: float = f.m["arc"]
	var a0 := arc * TRAIN_FROM
	var a1 := maxf(arc * upto, a0 + 0.001)
	_place_on_path(f, f.train, (a0 + a1) * 0.5, METEOR_DIST * (a1 - a0), float(f.m["width"]) * TRAIN_QUAD_WIDTH)

func _step_flight(f: Flight, delta: float) -> void:
	if f.train_t >= 0.0:
		f.train_t += delta / f.train_seconds
		if f.train_t >= 1.0:
			f.train.visible = false
			f.train_t = -1.0
		else:
			# Lingers, drifting in the high winds and twisting into a wave,
			# shifting from its first glow to a dull orange-red, then fades.
			f.train_mat.set_shader_parameter("fade", (1.0 - smoothstep(0.3, 1.0, f.train_t)) * TRAIN_GLOW)
			f.train_mat.set_shader_parameter("age", f.train_t)
			var tr := f.train_base
			tr.origin += f.train_drift * f.train_t
			f.train.transform = tr
	if not f.flying():
		return
	f.t += delta / float(f.m["seconds"])
	var has_train: bool = f.m.get("train", false)
	if f.t >= 1.0:
		f.mesh.visible = false
		f.t = -1.0
		if variant != NIGHTFALL:
			_meteor_wait = randf_range(20.0, 70.0)
		if has_train:
			# The train stays where it is, at full glow, and fades from here.
			_place_train(f, 1.0)
			f.train_mat.set_shader_parameter("to_t", 1.0)
			f.train_base = f.train.transform
			match int(f.m["kind"]):
				KIND_GREAT: f.train_seconds = randf_range(8.0, 14.0)
				KIND_FIREBALL: f.train_seconds = randf_range(3.0, 6.0)
				_: f.train_seconds = 1.0
			# Sideways across its own line, a few widths over its life.
			var side: Vector3 = f.train.transform.basis.y.normalized()
			f.train_drift = side * float(f.m["width"]) * randf_range(-4.0, 4.0)
			f.train_t = 0.0
		return
	var size := meteor_size(f.m, f.t)
	_place_on_path(f, f.mesh, float(f.m["arc"]) * f.t, float(f.m["length"]) * size, float(f.m["width"]) * size)
	f.mat.set_shader_parameter("fade", meteor_brightness(f.m, f.t))
	if has_train and f.t > TRAIN_FROM:
		if f.t - delta / float(f.m["seconds"]) <= TRAIN_FROM:
			f.train_mat.set_shader_parameter("tint", f.m["head"])
			f.train_mat.set_shader_parameter("age", 0.0)
			f.train_mat.set_shader_parameter("wiggle", TRAIN_WIGGLE_GREAT if f.m["kind"] == KIND_GREAT else (TRAIN_WIGGLE_FIREBALL if f.m["kind"] == KIND_FIREBALL else 0.0))
			f.train_mat.set_shader_parameter("seed", randf() * 50.0)
			f.train_mat.set_shader_parameter("from_t", TRAIN_FROM)
			f.train_mat.set_shader_parameter("flare_t", float(f.m["flare"]))
			f.train_mat.set_shader_parameter("strength", 0.34 if f.m["kind"] == KIND_GREAT else (0.22 if f.m["kind"] == KIND_FIREBALL else 0.16))
			f.train_t = -1.0
			f.train.visible = true
		_place_train(f, f.t)
		f.train_mat.set_shader_parameter("to_t", f.t)
		f.train_mat.set_shader_parameter("fade", smoothstep(TRAIN_FROM, 0.6, f.t) * TRAIN_GLOW)

static func _meteor_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float fade = 0.0;
uniform float over_room = 1.0; // PT Fade's strength with Passthrough on
uniform vec3 head_tint = vec3(0.85, 0.92, 1.0);
uniform vec3 tail_tint = vec3(0.88, 0.93, 1.0);
void fragment() {
	float along = UV.x;               // tail 0 .. head 1
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float head = smoothstep(0.82, 0.98, along) * (1.0 - smoothstep(0.98, 1.0, along));
	float tail = pow(along, 1.4);
	float a = (tail * 0.9 + head) * pow(across, 1.2) * fade;
	// The head carries the colour; the tail its own (whiter for most).
	vec3 col = mix(tail_tint, head_tint, smoothstep(0.55, 0.95, along));
	// Light added and nothing marked solid (premultiplied, alpha 0), so over
	// Passthrough the room shows around the streak, as with the sky (additive
	// blending would mark the whole quad solid and box the room out).
	ALBEDO = col * a * over_room;
	ALPHA = 0.0;
}
"""
	return s

## The faint glowing train a bright one leaves behind for a moment.
static func _train_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float fade = 0.0;
uniform float over_room = 1.0;
uniform vec3 tint = vec3(0.62, 1.0, 0.72);
uniform float age = 0.0;    // 0 just left .. 1 gone
uniform float wiggle = 0.0; // how far it bends, across the quad
uniform float seed = 0.0;
uniform float strength = 0.18;
// In fractions of the meteor's path: where the train begins, how far
// the meteor has got (1 once it has gone), and where it flared.
uniform float from_t = 0.15;
uniform float to_t = 1.0;
uniform float flare_t = 0.75;
void fragment() {
	// Faint where it first lit up and patchy along the way; a different
	// shape each time. A long fade in up to where the meteor flared,
	// most intense just before that, then a short fade: past the flare the
	// meteor burns less and leaves only a faint train, which can look apart
	// from the meteor going on beyond it.
	float p = mix(from_t, to_t, UV.x); // where along the meteor's path
	float ends = smoothstep(from_t, flare_t, p);
	ends *= 1.0 + 0.7 * smoothstep(flare_t - 0.12, flare_t - 0.01, p);
	ends *= mix(1.0, 0.08, smoothstep(flare_t, flare_t + 0.025, p));
	ends *= smoothstep(to_t, to_t - 0.02, p); // the newest part still forming
	ends *= 0.7 + 0.3 * sin(p * 27.0 + seed) * sin(p * 8.0 + seed * 2.3);
	// It bends into a slow, gentle wave as it ages, and spreads a little.
	float wave = wiggle * age * (0.6 * sin(UV.x * 9.0 + seed + TIME * 0.5) + 0.4 * sin(UV.x * 17.0 + seed * 1.7 - TIME * 0.35));
	float thick = 0.044 * (1.0 + 1.5 * age);
	float across = exp(-pow((UV.y - 0.5 - wave) / thick, 2.0)) / (1.0 + 1.5 * age);
	vec3 first = mix(vec3(0.7, 0.85, 1.0), tint, 0.6);
	vec3 late = vec3(1.0, 0.45, 0.3);
	ALBEDO = mix(first, late, smoothstep(0.15, 0.85, age)) * ends * across * fade * strength * over_room;
	ALPHA = 0.0;
}
"""
	return s

func _process(delta: float) -> void:
	if visible:
		meteor_step(delta)
	if _mip_task >= 0 and WorkerThreadPool.is_task_completed(_mip_task):
		_finish_mipmaps()
	# One render is all the picture needs; then the viewport stays still.
	if _frames_since_bake >= 0 and _viewport:
		_frames_since_bake += 1
		if _frames_since_bake == 4:
			_copy_out_bake()
			_frames_since_bake = -1

## Passthrough: the sky's colour is added (premultiplied blend, alpha 0), so
## the pixel stays "background" in the 3D buffer; the engine patch then gives
## the background PT Fade's opacity when the picture is written out. The
## compositor shows sky * fade + room * (1 - fade): the sky over your room.
static func _see_through_shader(banded: bool = false, capped: bool = false, lean: bool = false, from_deg: float = -1.0) -> Shader:
	var s := Shader.new()
	var over := from_deg >= 0.0 and capped
	s.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float fade = 0.5;
%s
void fragment() {
	ALBEDO = %s * fade;
	ALPHA = 0.0;
}
""" % _layers(banded, capped, lean) if not over else """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float fade = 0.5;
%s
%s
void fragment() {
	%s
	ALBEDO = %s * fade * w;
	ALPHA = 0.0;
}
""" % _with_overhead(_layers(banded, capped, lean), _overhead_code(from_deg))
	return _cached(s)

static func _show_shader(banded: bool = false, capped: bool = false, lean: bool = false, from_deg: float = -1.0) -> Shader:
	var s := Shader.new()
	var over := from_deg >= 0.0 and capped
	s.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
%s
void fragment() {
	ALBEDO = %s;
}
""" % _layers(banded, capped, lean) if not over else """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
%s
%s
void fragment() {
	%s
	ALBEDO = %s * w;
}
""" % _with_overhead(_layers(banded, capped, lean), _overhead_code(from_deg))
	return _cached(s)

## Each sky program made once and kept, by its text. Passthrough switches the
## sky between its shown and see-through programs; a new one each time would
## be prepared again by the engine (a long frame at every switch, showing the
## darkened sky for a moment before the room came in). Kept, the second switch
## onward reuses what is prepared.
static var _shader_cache := {}

static func _cached(s: Shader) -> Shader:
	if _shader_cache.has(s.code):
		return _shader_cache[s.code]
	_shader_cache[s.code] = s
	return s

## [declarations, overhead declarations, fragment start, colour] for the
## shader texts above.
static func _with_overhead(layers: Array, overhead: Array) -> Array:
	return [layers[0], overhead[0], overhead[1], layers[1]]

## [declarations, fragment start] that draw only the
## sky from `from_deg` up (faded in over 5 degrees), dropping the rest; the
## whole sky when `from_deg` is below 0. Needs the cap's `dir` varying.
static func _overhead_code(from_deg: float) -> Array:
	return ["""
float overhead_weight(vec3 d) {
	return smoothstep(%.8f, %.8f, degrees(asin(clamp(normalize(d).y, -1.0, 1.0))));
}
""" % [from_deg, from_deg + 5.0], "float w = overhead_weight(dir);\n\tif (w <= 0.0) {\n\t\tdiscard;\n\t}"]

## The shader text for the pictures laid over the sky picture, and the
## expression that reads them all: [declarations, colour].
static func _layers(banded: bool, capped: bool, lean: bool = false) -> Array:
	var declare := ""
	var colour := "texture(sky, UV).rgb"
	if lean and banded and capped:
		return [_lean_code(), "lean_sky(UV, dir)"]
	if banded:
		declare += _band_code()
		colour = "with_band(UV)"
	if capped:
		declare += _cap_code()
		colour = "with_cap(%s, dir)" % colour
	return [declare, colour]

## The picture of the sky overhead laid over the sky picture (see
## READY_CAPS). It is found by the direction looked in, not by the sphere's
## own layout, which is as stretched overhead as the sky picture is. Read
## for every pixel, with no branch, like the band.
static func _cap_code() -> String:
	return """
uniform sampler2D cap : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 dir;
void vertex() {
	dir = VERTEX;
}
vec3 with_cap(vec3 below, vec3 d) {
	d = normalize(d);
	float from_overhead = acos(clamp(d.y, -1.0, 1.0)) / %.8f;
	vec2 uv = vec2(0.5) + 0.5 * from_overhead * d.xz / max(length(d.xz), 0.00001);
	vec3 overhead = texture(cap, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	return mix(below, overhead, smoothstep(%.8f, %.8f, d.y));
}
""" % [CAP_ANGLE, sin(deg_to_rad(52.0)), sin(deg_to_rad(58.0))]

## READY_LEAN: the same pictures, each read only where it shows, one read for
## nearly every pixel: the sky picture is skipped
## where the horizon band or the overhead picture covers it fully (the band's
## middle, above 58 degrees), the band is read only in its rows and the cap only
## above 52 degrees; two reads only in the thin fades at their edges. The
## smoothed copy to use is worked out from the change across the pixel before
## the test (inside a branch the graphics chip can't work it out), so the edges
## and the far detail stay the same as the three-read version.
static func _lean_code() -> String:
	return """
uniform sampler2D band : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cap : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 dir;
void vertex() {
	dir = VERTEX;
}
vec3 lean_sky(vec2 uv, vec3 d) {
	vec2 sx = dFdx(uv), sy = dFdy(uv);
	float t = (uv.y - %.8f) / %.8f;
	vec2 b = vec2(uv.x, clamp(t, 0.0, 1.0));
	vec2 bx = dFdx(b), by = dFdy(b);
	float kb = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.92, 1.0, t));
	d = normalize(d);
	float from_overhead = acos(clamp(d.y, -1.0, 1.0)) / %.8f;
	vec2 c = clamp(vec2(0.5) + 0.5 * from_overhead * d.xz / max(length(d.xz), 0.00001), vec2(0.0), vec2(1.0));
	vec2 cx = dFdx(c), cy = dFdy(c);
	float kc = smoothstep(%.8f, %.8f, d.y);
	vec3 col = vec3(0.0);
	if (kb < 1.0 && kc < 1.0) {
		col = textureGrad(sky, uv, sx, sy).rgb;
	}
	if (kb > 0.0) {
		col = mix(col, textureGrad(band, b, bx, by).rgb, kb);
	}
	if (kc > 0.0) {
		col = mix(col, textureGrad(cap, c, cx, cy).rgb, kc);
	}
	return col;
}
""" % [BAND_TOP, BAND_BOTTOM - BAND_TOP, CAP_ANGLE, sin(deg_to_rad(52.0)), sin(deg_to_rad(58.0))]

## The sharper picture of the horizon laid over the sky picture, its
## upper and lower edges faded in. Both are read for every pixel, with no branch:
## the reads then need no care at the band's edges.
static func _band_code() -> String:
	return """
uniform sampler2D band : source_color, filter_linear_mipmap, repeat_enable;
vec3 with_band(vec2 uv) {
	float t = (uv.y - %.8f) / %.8f;
	vec3 sharp = texture(band, vec2(uv.x, clamp(t, 0.0, 1.0))).rgb;
	return mix(texture(sky, uv).rgb, sharp, smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.92, 1.0, t)));
}
""" % [BAND_TOP, BAND_BOTTOM - BAND_TOP]

## The whole sky, laid out as longitude across and elevation down (the layout
## of a SphereMesh's UVs). Periodic in longitude, so there is no seam.
static func _bake_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type canvas_item;

// 1: the calm skies (Night Sky, Clear Night), 0: Starbright.
uniform float subtle = 1.0;
// 1: Night Sky's sparser, smaller stars.
uniform float sparse = 0.0;
// 1: northern lights and a nebula (Night Sky).
uniform float extras = 0.0;
// 1: a far galaxy (Night Sky, Clear Night).
uniform float galaxy = 0.0;
// 1: each star's light spread over about two texels.
uniform float soft = 0.0;
// 1: mountains with depth and relief (Night Sky's): three ranges, more haze
// the farther each sits, a lit and a shaded side worked out from each
// ridge's slope, lower spurs inside each range, and fine colour variation.
uniform float relief = 0.0;


float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}
vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i), n100 = hash13(i + vec3(1,0,0));
	float n010 = hash13(i + vec3(0,1,0)), n110 = hash13(i + vec3(1,1,0));
	float n001 = hash13(i + vec3(0,0,1)), n101 = hash13(i + vec3(1,0,1));
	float n011 = hash13(i + vec3(0,1,1)), n111 = hash13(i + vec3(1,1,1));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}
float fbm(vec3 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise3(p); p *= 2.03; a *= 0.5; }
	return v;
}

// A ridge line around the horizon: a sum of sines with whole-number
// frequencies (so it closes on itself), sharpened into peaks.
float ridge(float lon, float seed, float base, float height) {
	float h = 0.0;
	float total = 0.0;
	for (int k = 1; k <= 48; k++) {
		float fk = float(k);
		float amp = pow(fk, -1.05);
		float phase = hash13(vec3(fk, seed, 7.0)) * 6.2831;
		h += amp * sin(fk * lon + phase);
		total += amp;
	}
	h = h / total;                 // about -1..1
	// Peaks, rounded at the very top (a plain abs() leaves some as perfect
	// points that look drawn), then roughened with fine detail.
	float v = h * 1.6 - 0.25;
	h = 1.0 - sqrt(v * v + 0.006);
	float rough = 0.0;
	for (int k = 50; k <= 140; k += 7) {
		float fk = float(k);
		rough += sin(fk * lon + hash13(vec3(fk, seed, 3.0)) * 6.2831) / fk;
	}
	h += rough * 0.9;
	h = clamp(h, 0.0, 1.2);
	return base + height * h * h;
}

// One range with relief: its silhouette, a lit and a shaded side from the
// ridge's slope (light from the afterglow's side), a brighter rim near the
// top, lower spurs as slightly lighter bands, and a little colour noise.
vec3 range_col(vec3 base_col, float lon, float e, float top, float seed, float dl, float side_light) {
	float below = max(top - e, 0.0);
	// A lit and a shaded side near the crest only, from the ridge's slope,
	// kept gentle (strong slope shading makes wavy stripes).
	float d = 0.02;
	float slope = (ridge(lon + d, seed, 0.0, 1.0) - ridge(lon - d, seed, 0.0, 1.0)) / (2.0 * d);
	// A crest rising toward the light faces away from it: a slope's lit side
	// is the one falling toward the light.
	float lit = 0.5 + 0.5 * tanh(-0.6 * slope * side_light);
	lit = mix(0.5, lit, exp(-below / 0.03));
	// Rock: gullies and buttresses from a warped, ridged noise in both
	// directions, so the detail runs every which way instead of in bands.
	vec2 q = vec2(lon * 38.0, e * 70.0);
	vec2 w = vec2(noise3(vec3(q * 0.5, seed)), noise3(vec3(q * 0.5 + 7.3, seed))) * 2.0 - 1.0;
	float r1 = 1.0 - abs(noise3(vec3(q + w * 1.4, seed + 1.0)) * 2.0 - 1.0);
	float r2 = 1.0 - abs(noise3(vec3(q * 2.3 + w, seed + 2.0)) * 2.0 - 1.0);
	float rock = r1 * 0.65 + r2 * 0.35;
	float rim = exp(-below / 0.008);
	float fade_down = exp(-below / 0.09);
	vec3 c = base_col * (0.82 + 0.36 * lit) * (1.0 + 0.2 * rim) * (0.86 + 0.32 * rock * fade_down + 0.14 * (1.0 - fade_down));
	return c;
}

// Rough stretches along a crest: a jagged, ridged detail added to the
// silhouette, strong in some stretches and absent in others.
float jag(float lon, float seed) {
	vec2 lc = vec2(cos(lon), sin(lon));
	float where = smoothstep(0.45, 0.75, noise3(vec3(lc * 4.0, seed + 30.0)));
	float j1 = 1.0 - abs(noise3(vec3(lc * 140.0, seed + 31.0)) * 2.0 - 1.0);
	float j2 = 1.0 - abs(noise3(vec3(lc * 330.0, seed + 32.0)) * 2.0 - 1.0);
	return where * (j1 * j1 * 0.0045 + j2 * j2 * 0.0018);
}

// A faint cool light catching the crest, mostly very subtle, now and then a
// little brighter; returns how much, given the depth below the crest. Only
// on the flanks that face the light (one direction for the whole
// sky), stronger the more squarely they face it, and fainter overall.
float crest_light(float lon, float below, float seed, float rlon, float side_light) {
	vec2 lc = vec2(cos(lon), sin(lon));
	float n = noise3(vec3(lc * 7.0, seed + 40.0));
	float strength = 0.08 + 0.25 * smoothstep(0.55, 0.8, n) + 0.55 * pow(smoothstep(0.78, 0.95, n), 2.0);
	float d = 0.01;
	float slope = (ridge(rlon + d, seed, 0.0, 1.0) - ridge(rlon - d, seed, 0.0, 1.0)) / (2.0 * d);
	float facing = smoothstep(0.05, 0.9, -slope * side_light);
	return strength * facing * exp(-below / 0.0035);
}

// Rough, light-catching patches near the tops of the higher peaks (snow or
// bare rock), few and soft: mostly a short piece of one
// crest here and there that catches the light, now and then a gentler patch
// down a slope; a ragged lower edge, a fine texture of low contrast, bright
// on the side facing the light and dim on the other. Returns 0 to about 1.
float caps(float lon, float e, float below, float height01, float seed, float rlon, float side_light) {
	vec2 lc = vec2(cos(lon), sin(lon));
	float tall = smoothstep(0.3, 0.55, height01);
	vec2 q = vec2(lon * 260.0, e * 420.0);
	float edge = noise3(vec3(q * 0.18, seed + 52.0)) * 2.0 - 1.0;
	// Short pieces of a crest: narrow along the horizon, shallow.
	float piece = smoothstep(0.63, 0.78, noise3(vec3(lc * 16.0, seed + 55.0)));
	float piece_reach = mix(0.004, 0.010, noise3(vec3(lc * 23.0, seed + 56.0)));
	float in_piece = smoothstep(piece_reach * (1.0 + 0.6 * edge), piece_reach * (0.35 + 0.3 * edge), below);
	// Now and then a wider, gentler patch down a slope.
	float patch = smoothstep(0.6, 0.75, noise3(vec3(lc * 4.0, seed + 50.0)));
	float patch_reach = mix(0.010, 0.024, noise3(vec3(lc * 11.0, seed + 51.0)));
	float in_patch = smoothstep(patch_reach * (1.0 + 0.6 * edge), patch_reach * (0.35 + 0.3 * edge), below);
	float where = max(piece * in_piece, 0.4 * patch * in_patch);
	// Texture: ridged noise at two scales, kept soft.
	float t1 = 1.0 - abs(noise3(vec3(q, seed + 53.0)) * 2.0 - 1.0);
	float t2 = 1.0 - abs(noise3(vec3(q * 2.4, seed + 54.0)) * 2.0 - 1.0);
	float tex = mix(0.5, 1.0, smoothstep(0.3, 0.9, t1 * 0.6 + t2 * 0.4));
	float d = 0.01;
	float slope = (ridge(rlon + d, seed, 0.0, 1.0) - ridge(rlon - d, seed, 0.0, 1.0)) / (2.0 * d);
	float facing = smoothstep(-0.3, 0.9, -slope * side_light);
	return tall * where * tex * mix(0.25, 1.0, facing);
}

vec3 relief_mountains(vec3 col, float lon, float e, float dl, float px, vec3 horizon, float glow) {
	// One light for the whole sky, low and off to one side of the northern
	// lights; side_light says, smoothly, which way the light lies along the
	// horizon from here (so there is no seam where it changes side).
	float side_light = sin(dl * -1.0 + 0.9);
	float farthest = ridge(lon + 2.6, 19.0, 0.014, 0.13) + jag(lon, 19.0) * 0.6;
	float far = ridge(lon, 3.0, 0.008, 0.16) + jag(lon, 3.0);
	float near = ridge(lon + 1.3, 11.0, -0.006, 0.095) + jag(lon, 11.0) * 0.8;
	vec3 farthest_col = vec3(0.045, 0.062, 0.115) + glow * vec3(0.006, 0.014, 0.016);
	vec3 far_col = vec3(0.040, 0.060, 0.115) + glow * vec3(0.004, 0.010, 0.012);
	vec3 near_col = vec3(0.012, 0.017, 0.032);
	vec3 crest_tint = vec3(0.075, 0.095, 0.135);
	vec3 cap_tint = vec3(0.072, 0.086, 0.111);
	// More haze the farther a range sits, and toward its own foot.
	farthest_col = mix(range_col(farthest_col, lon + 2.6, e, farthest, 19.0, dl, side_light), horizon, 0.55 + 0.25 * smoothstep(farthest, farthest - 0.08, e));
	farthest_col += crest_tint * 0.5 * crest_light(lon, max(farthest - e, 0.0), 19.0, lon + 2.6, side_light);
	farthest_col += cap_tint * 0.45 * caps(lon, e, max(farthest - e, 0.0), (farthest - 0.014) / 0.13, 19.0, lon + 2.6, side_light);
	far_col = mix(range_col(far_col, lon, e, far, 3.0, dl, side_light), horizon, 0.18 + 0.20 * smoothstep(far, far - 0.07, e));
	far_col += crest_tint * crest_light(lon, max(far - e, 0.0), 3.0, lon, side_light);
	far_col += cap_tint * caps(lon, e, max(far - e, 0.0), (far - 0.008) / 0.16, 3.0, lon, side_light);
	near_col = range_col(near_col, lon + 1.3, e, near, 11.0, dl, side_light);
	near_col += crest_tint * 0.45 * crest_light(lon, max(near - e, 0.0), 11.0, lon + 1.3, side_light);
	col = mix(col, farthest_col, 1.0 - smoothstep(farthest - px, farthest + px, e));
	col = mix(col, far_col, 1.0 - smoothstep(far - px, far + px, e));
	col = mix(col, near_col, 1.0 - smoothstep(near - px, near + px, e));
	return col;
}


// Northern lights, built the way they are in nature: thin glowing curtains
// hanging in a layer high above the ground, seen from below. Their footprint
// on the ground is where a swirled noise pattern crosses one value, so the
// curtains meander and fold on their own; each one hangs straight up through
// the layer, so rays and perspective come out of the 3D layout rather than
// being drawn. Light is green low in a curtain and purple, then a little red,
// higher up; each curtain's bottom sits at its own height.
float aurora_shape(vec2 q, float seed) {
	vec2 w = vec2(noise3(vec3(q * 0.30, seed)), noise3(vec3(q * 0.30 + 5.2, seed)));
	return noise3(vec3(q * 0.20 + w * 1.8, seed + 3.0)) * 0.7 + noise3(vec3(q * 0.55 + w, seed + 7.0)) * 0.3;
}

vec3 aurora(vec3 d, vec3 h, float jitter) {
	if (d.y < 0.015) return vec3(0.0);
	vec2 hd = normalize(h.xz);
	vec3 acc = vec3(0.0);
	const int LAYERS = 80;
	for (int i = 0; i < LAYERS; i++) {
		float t = (float(i) + jitter) / float(LAYERS);
		float alt = 1.0 + 1.6 * t;
		vec2 q = d.xz * (alt / d.y);
		float dist = length(q);
		if (dist > 26.0) continue;
		// Mostly off in one direction, some reaching overhead.
		float toward = dot(q / max(dist, 0.001), hd);
		float region = smoothstep(0.45, 0.85, toward) * smoothstep(26.0, 16.0, dist) * smoothstep(3.0, 7.0, dist);
		if (region < 0.01) continue;
		vec2 qs = q * 2.2;
		float f = aurora_shape(qs, 0.0);
		float sheet = exp(-pow((f - 0.5) / 0.03, 2.0)) + 0.25 * exp(-pow((f - 0.5) / 0.09, 2.0));
		if (sheet < 0.01) continue;
		// Where the curtain starts and how tall it is, per spot along it.
		float bottom = 0.25 * noise3(vec3(qs * 0.4, 21.0));
		float tall = 0.35 + 0.6 * noise3(vec3(qs * 0.25, 23.0));
		float above = t - bottom;
		if (above < 0.0) continue;
		float lit = smoothstep(0.0, 0.04, above) * exp(-above / tall * 2.2);
		float rn = noise3(vec3(qs * 2.6, 25.0));
		float rays = 0.25 + 1.5 * rn * rn;
		float bright = 0.55 + 0.45 * noise3(vec3(qs * 0.15, 27.0));
		vec3 c = mix(vec3(0.18, 0.72, 0.24), vec3(0.46, 0.12, 0.50), smoothstep(0.10, 0.50, above));
		c = mix(c, vec3(0.45, 0.10, 0.06), smoothstep(0.65, 0.95, above) * 0.6);
		acc += c * sheet * lit * rays * bright * region;
	}
	return acc * (3.4 / float(LAYERS));
}

void fragment() {
	float lon = UV.x * 2.0 * PI;
	float lat = (0.5 - UV.y) * PI;
	vec3 d = vec3(cos(lat) * sin(lon), sin(lat), -cos(lat) * cos(lon));
	float e = lat;
	float px = PI / 2048.0; // one texel of elevation, for soft edges

	// Sky: a deep blue that brightens toward the horizon, with a last
	// afterglow of dusk low in one direction.
	vec3 zenith = vec3(0.004, 0.006, 0.016);
	vec3 horizon = mix(vec3(0.055, 0.075, 0.150), vec3(0.035, 0.085, 0.110), subtle);
	vec3 col = mix(horizon, zenith, smoothstep(0.0, mix(0.75, 0.55, subtle), e));
	float dusk_dir = 1.9; // longitude of the afterglow
	float dl = atan(sin(lon - dusk_dir), cos(lon - dusk_dir));
	float glow = exp(-dl * dl / mix(0.35, 0.6, subtle)) * exp(-max(e, 0.0) / mix(0.09, 0.16, subtle));
	// Starbright keeps a rose dusk glow; the calm skies only a faint one.
	col += glow * mix(vec3(0.090, 0.040, 0.060), vec3(0.012, 0.030, 0.034), subtle);
	// Night Sky: northern lights (see aurora()), with a faint green glow
	// low in the sky below them.
	if (extras > 0.5) {
		vec3 h1 = vec3(sin(dusk_dir), 0.0, -cos(dusk_dir));
		vec2 pix = UV * vec2(4096.0, 2048.0);
		col += aurora(d, h1, fract(52.9829189 * fract(dot(pix, vec2(0.06711056, 0.00583715)))));
		col += exp(-max(e, 0.0) / 0.10) * pow(max(dot(d, h1), 0.0), 4.0) * vec3(0.004, 0.016, 0.008);
	}
	col += exp(-max(e, 0.0) / 0.035) * mix(vec3(0.010, 0.016, 0.030), vec3(0.012, 0.030, 0.040), subtle);

	// The band of stars: a faint, mottled glow along a tilted great circle.
	vec3 band_n = normalize(vec3(0.35, 0.82, 0.45));
	float across = dot(d, band_n);
	float band = exp(-across * across / 0.022);
	float mottle = fbm(d * 5.0) * 0.8 + fbm(d * 13.0) * 0.4;
	float dust = smoothstep(0.55, 0.85, fbm(d * 9.0 + 3.0)) * exp(-across * across / 0.004);
	col += band * clamp(mottle - 0.35, 0.0, 1.0) * vec3(0.050, 0.055, 0.075) * (1.0 - 0.7 * dust);

	// Stars: one candidate per cell of a 3D grid, checked in the cell and
	// its neighbours so none is cut off; more of them inside the band.
	float stars = 0.0;
	vec3 tint = vec3(1.0);
	float K = 210.0;
	vec3 g = d * K;
	vec3 gi = floor(g);
	for (int x = -1; x <= 1; x++)
	for (int y = -1; y <= 1; y++)
	for (int z = -1; z <= 1; z++) {
		vec3 cell = gi + vec3(float(x), float(y), float(z));
		vec3 r = hash33(cell);
		float chance = mix(mix(0.022 + 0.07 * band, 0.05 + 0.10 * band, subtle), 0.009 + 0.018 * band, sparse);
		if (hash13(cell + 17.0) > chance) continue;
		vec3 sp = normalize(cell + r);
		float ang = acos(clamp(dot(sp, d), -1.0, 1.0));
		float b = pow(hash13(cell + 5.0), mix(mix(7.0, 10.0, subtle), 16.0, sparse));
		// Night Sky: pinpoints, most of them faint, a rare one bright.
		float radius = px * mix(mix(0.55 + 1.3 * b, 0.42 + 0.5 * b, subtle), 0.32 + 0.14 * b, sparse);
		float peak = mix(mix(0.12 + 1.6 * b, 0.07 + 1.1 * b, subtle), 0.10 + 0.8 * b, sparse);
		// Soft: at least about two texels across, a little dimmer at the peak.
		float wide = max(radius, px * 0.95 * soft);
		peak *= radius / wide;
		float s = exp(-ang * ang / (wide * wide)) * peak;
		if (s > stars) {
			stars = s;
			float t = hash13(cell + 9.0);
			tint = t < 0.15 ? vec3(1.0, 0.82, 0.65) : (t > 0.85 ? vec3(0.75, 0.85, 1.0) : vec3(1.0));
		}
	}
	// A nebula: a faint, ragged cloud of rose and teal with dark lanes,
	// and a far galaxy: a small tilted spiral smudge with a bright core.
	if (extras > 0.5) {
		vec3 neb_c = normalize(vec3(-0.62, 0.48, 0.62));
		float na = acos(clamp(dot(d, neb_c), -1.0, 1.0));
		float shape = exp(-na * na / 0.045) * smoothstep(0.25, 0.70, fbm(d * 6.0 + 11.0));
		float hue = fbm(d * 3.0 + 5.0);
		vec3 neb = mix(vec3(0.290, 0.075, 0.210), vec3(0.050, 0.200, 0.220), smoothstep(0.35, 0.65, hue));
		float lanes = 1.0 - 0.65 * smoothstep(0.52, 0.72, fbm(d * 15.0 + 2.0));
		col += neb * shape * lanes;
	}
	if (galaxy > 0.5) {
		vec3 gal_c = normalize(vec3(0.55, 0.70, -0.45));
		vec3 gu = normalize(cross(gal_c, vec3(0.0, 1.0, 0.0)));
		vec3 gv = cross(gu, gal_c);
		vec2 gp = vec2(dot(d, gu), dot(d, gv));
		float ga = 0.6;
		gp = vec2(gp.x * cos(ga) - gp.y * sin(ga), gp.x * sin(ga) + gp.y * cos(ga));
		gp.y *= 2.6; // seen at a slant
		float gr = length(gp);
		if (dot(d, gal_c) > 0.7) {
			float arms = 0.55 + 0.45 * sin(2.0 * atan(gp.y, gp.x) - log(gr + 0.0005) * 5.0);
			float disk = exp(-gr / 0.03) * arms;
			float core = exp(-gr * gr / (0.006 * 0.006));
			col += vec3(0.75, 0.80, 1.0) * disk * 0.20 + vec3(1.0, 0.92, 0.80) * core * 0.40;
		}
	}

	// Thinner air overhead: stars fade toward the horizon.
	stars *= smoothstep(0.0, 0.22, e);
	col += stars * tint;

	if (relief > 0.5) {
		if (e < 0.34) col = relief_mountains(col, lon, e, dl, px, horizon, glow);
	} else {
	// Mountains: a hazy far range, then a darker near one, then the ground.
	float far = ridge(lon, 3.0, 0.008, 0.16);
	float near = ridge(lon + 1.3, 11.0, -0.006, 0.095);
	float far_mask = 1.0 - smoothstep(far - px, far + px, e);
	float near_mask = 1.0 - smoothstep(near - px, near + px, e);
	vec3 far_col = mix(vec3(0.030, 0.040, 0.075), vec3(0.040, 0.065, 0.130), subtle) + glow * mix(vec3(0.020, 0.010, 0.016), vec3(0.004, 0.010, 0.012), subtle);
	float haze = smoothstep(far - 0.06, far, e) * 0.5;
	far_col = mix(far_col, horizon, haze);
	vec3 near_col = mix(vec3(0.008, 0.010, 0.020), vec3(0.010, 0.015, 0.030), subtle);
	col = mix(col, far_col, far_mask);
	col = mix(col, near_col, near_mask);
	}
	col = mix(col, vec3(0.004, 0.005, 0.009), smoothstep(-0.02, -0.12, e));

	COLOR = vec4(col, 1.0);
}
"""
	return s
