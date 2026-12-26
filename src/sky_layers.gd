class_name SkyLayers
extends Node
## Artemis handed to SteamVR as layers, so Nightfall doesn't draw the
## background into its eye pictures every frame: SteamVR puts the layers on
## the display, as it does for the flat screen. Nothing of the sky is left in
## Nightfall's 3D scene, so the eye pictures can drop to their idle size
## (SettingsController.scene_idle).
##
## SteamVR on the Frame offers no cube or all-round (equirect) layer, so the
## sky takes a cylinder and a flat square, which overlap and cross-fade (no
## edge):
## - a cylinder all the way round, from BOTTOM_DEG below the horizon (where
##   Artemis's ground has faded to black) to TOP_DEG above;
## - a flat square overhead, facing down, taking over from the cylinder
##   between CAP_FADE_FROM_DEG and CAP_FADE_TO_DEG up.
## Both pictures are worked out once from Artemis's own three pictures (sky,
## horizon band, overhead cap), by direction, the same way the sky sphere
## reads them, then left alone (a layer keeps its last picture).
##
## SteamVR draws these layers over Nightfall's own picture whatever order they
## are sent in, blends premultiplied colour, and skips texels whose opacity is
## 0. So each texel carries its premultiplied colour as stored, with opacity
## equal to its brightest channel: where the sky is black (most of it) the
## texel is skipped and Nightfall's own picture, the controllers included,
## shows as it is; over the ground the controllers show through by one minus
## the ground's brightness. Below BOTTOM_DEG there is no sky layer at all.
## Over the room (Passthrough), colour and opacity are scaled by PT Fade, and
## Nightfall's background stays fully see-through there.
##
## SteamVR limits how many layer pictures (swapchains) an app may have (13 or
## 14 on the Frame). The sky uses two and keeps them a short while after it is
## hidden, then frees them; when pictures run short, the controllers' layers
## give way first.

const RADIUS := 40.0
## A hair short of a full circle: OpenXR allows a cylinder's central angle
## only in [0, 2 pi), and SteamVR refuses a frame that asks for exactly 2 pi.
## This is the largest angle below 2 pi that a 32-bit float holds: a gap of
## 0.00002 degrees behind you (TAU - 0.0002 would leave a 0.01-degree gap). 2 pi itself comes out a hair
## over 2 pi in a 32-bit float, which is why a full circle is refused.
const CYL_ANGLE := 6.283185005187988
static func cyl_angle() -> float:
	return CYL_ANGLE
## The cylinder reaches this far above the horizon...
const TOP_DEG := 55.0
## ...and this far below it. Artemis's ground fades to black by about 15
## degrees down; at 14 the cylinder cut it off while still faintly lit, a
## hard edge round the dark under your feet. The picture is also
## faded to black over the cylinder's last BOTTOM_FADE_DEG, so a picture
## whose fade runs lower can't leave an edge either.
const BOTTOM_DEG := 17.0
const BOTTOM_FADE_DEG := 2.0
## The ground's own fade to the dark under your feet, as the picture has it:
## close to smoothstep from PICTURE_FADE_FROM_DEG (black) up to
## PICTURE_FADE_TO_DEG (full), measured on the picture's row averages
## (within 0.04 of full brightness at every height). Seven degrees from full
## ground to black still read as a rim in the headset, so the layer
## re-fades it: the picture's fade is divided back out and a longer,
## eased one put in its place (SMOOTH_FADE_FROM_DEG to SMOOTH_FADE_TO_DEG,
## a smootherstep: no corner at either end), never brightening a texel. The
## last few levels above black are dithered, so they don't step in bands.
## "long-fade" / "original-fade": fallbacks, not in the menu.
const PICTURE_FADE_FROM_DEG := -15.0
const PICTURE_FADE_TO_DEG := -8.1
const SMOOTH_FADE_FROM_DEG := -15.2
const SMOOTH_FADE_TO_DEG := -4.0
const LONG_FADE := "long-fade"
const ORIGINAL_FADE := "original-fade"
## The even fade, the same at every direction round you, read as a
## ring (the eye picks out where an even ramp bends: Mach bands). So the
## fade's start and end now wander by direction (slow waves of a few
## degrees), and brighter ground holds on a little longer than its shadows,
## so the edge follows the ground. "long-fade" is an even long fade,
## "original-fade" the picture's own.
## About 22.8 texels a degree round the horizon, the band picture's own
## detail: 8192 across, and the same density up the cylinder's height.
const CYL_SIZE := Vector2i(8192, 2192)
## Where the sky sphere's overhead patch takes over from the cylinder
## (degrees up).
const CAP_FADE_FROM_DEG := 50.0
const CAP_FADE_TO_DEG := 55.0
const CYL_SORT := -5
## The overhead square: its picture's size (about 22.5 texels a degree
## straight up, the cylinder's own), and how far from straight up it reaches
## (down to 40 degrees above the horizon, past the hand-over).
const CAP_PX := 3072
const CAP_REACH_DEG := 50.0
const CAP_SORT := -4
## Frames drawn into the layers (while Nightfall is shown) before they are
## left alone.
const BAKE_FRAMES := 4
## Hidden this long, the layers and their pictures are freed.
const FREE_AFTER_S := 15.0

var log_to := Callable()
## True while SteamVR is showing Nightfall (main sets it). The layers'
## pictures are only drawn then (FrameSessionWatch holds them otherwise).
var shown_check := Callable()
var _origin: Node3D
var _cyl: OpenXRCompositionLayerCylinder
var _cyl_vp: SubViewport
var _cyl_mat: ShaderMaterial
var _cap: OpenXRCompositionLayerQuad
var _cap_vp: SubViewport
var _cap_mat: ShaderMaterial
var _task := -1
var _images: Array = []
var _frames := -1
var _t0 := 0
var _wanted := false
var _hidden_since := -1.0
## The sky's strength: 1 normally, PT Fade's over the room.
var _fade := 1.0
## Over the room (Passthrough): opacity is PT Fade's rather than the sky's
## brightness, chosen by a switch of its own so that full PT Fade stays full.
var _over_room := false

func show_layers(origin: Node3D) -> void:
	_wanted = true
	_origin = origin
	_hidden_since = -1.0
	if _cyl != null:
		_cyl.visible = true
		if _cap != null:
			_cap.visible = true
		return
	_t0 = Time.get_ticks_msec()
	if _task < 0:
		_start_reading()

var _reading_version := ""
func _start_reading() -> void:
	_reading_version = version
	_task = WorkerThreadPool.add_task(_read_pictures.bind(full_file()), false, "Sky layer pictures")

## Hidden at once; freed after FREE_AFTER_S unless shown again (picking
## another background and back, or a Passthrough change, is then instant).
func hide_layers() -> void:
	_wanted = false
	if _cyl != null:
		_cyl.visible = false
		if _cap != null:
			_cap.visible = false
		if _hidden_since < 0.0:
			_hidden_since = Time.get_ticks_msec() / 1000.0

func free_layers() -> void:
	_wanted = false
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	for n in [_cyl, _cyl_vp, _cap, _cap_vp]:
		if n != null:
			n.queue_free()
	_cyl = null
	_cyl_vp = null
	_cyl_mat = null
	_cap = null
	_cap_vp = null
	_cap_mat = null
	_images = []
	_frames = -1
	_hidden_since = -1.0

## Another picture picked (`version`). While the layers show, the old picture
## stays up until the new one is read, and then changes in the same layers:
## no black in between, and no more layers held than before. Otherwise made
## again from scratch: shown again if it was wanted.
func rebuild() -> void:
	if _wanted and _cyl != null:
		_t0 = Time.get_ticks_msec()
		if _task < 0:
			_start_reading()
		return
	var was := _wanted
	var origin := _origin
	free_layers()
	if was and origin != null:
		show_layers(origin)

func is_shown() -> bool:
	return _cyl != null and _cyl.visible

## Keeps the layers centred on the viewer (they only move with the head,
## never turn with it, like the sky sphere).
func follow(head: Vector3) -> void:
	if _cyl != null:
		_cyl.global_transform = Transform3D(Basis(), head + Vector3(0.0, cylinder_centre_height(), 0.0))
	if _cap != null:
		_cap.global_transform = Transform3D(cap_basis(), head + Vector3(0.0, RADIUS, 0.0))

## PT Fade's strength for the sky over the room (1: full). The pictures are
## worked out again with it (a few frames), only when it changes.
func set_fade(fade: float, over_room: bool = false) -> void:
	fade = clampf(fade, 0.0, 1.0)
	if is_equal_approx(fade, _fade) and over_room == _over_room:
		return
	_fade = fade
	_over_room = over_room
	if _cyl_mat != null:
		_t0 = Time.get_ticks_msec()
		_apply_strength()
		_cyl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if _cap_vp != null:
			_cap_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_frames = 0

func _apply_strength() -> void:
	for m in [_cyl_mat, _cap_mat]:
		if m == null:
			continue
		m.set_shader_parameter("fade", _fade)
		m.set_shader_parameter("by_brightness", 0.0 if _over_room else 1.0)
	# The curved layer is the lowest: with nothing under it but black, adding
	# its light (alpha 0) and laying it down unblended give the same picture,
	# and unblended spares SteamVR's compositor a blend over the whole view
	# each frame (3D at 144 Hz needs that time). Over the room it blends.
	_apply_blend()

## Whether everything Nightfall draws in its own picture in front of the sky
## band is fine to lose there (main.gd checks once a second): unblended,
## SteamVR shows the sky band over Nightfall's own picture (for one, a
## controller drawn in the 3D scene was hidden in the band).
var scene_clear := false
func set_scene_clear(clear: bool) -> void:
	if clear != scene_clear:
		scene_clear = clear
		_apply_blend()

## Off: SteamVR's own passthrough (the controller's Steam button
## pressed twice) shows the room only where the app's layers blend, so an
## unblended band walled the user in with the room visible only above and
## below. Until Nightfall can tell that SteamVR's passthrough is on, the band
## always blends.
const UNBLENDED_ALLOWED := false

func _apply_blend() -> void:
	if _cyl != null:
		_cyl.set_alpha_blend(not UNBLENDED_ALLOWED or _over_room or not scene_clear)

## The overhead square faces down: its +Z (the side it shows) points down,
## its picture's top edge (+Y) points toward +Z.
static func cap_basis() -> Basis:
	return Basis(Vector3.RIGHT, PI / 2.0)

static func cap_half_size() -> float:
	return RADIUS * tan(deg_to_rad(CAP_REACH_DEG))

## The cylinder's height over its radius (TOP_DEG up to BOTTOM_DEG down), and
## how far its middle sits above the eyes (Godot centres a cylinder on its pose).
static func cylinder_height_r() -> float:
	return tan(deg_to_rad(TOP_DEG)) + tan(deg_to_rad(BOTTOM_DEG))

static func cylinder_centre_height() -> float:
	return RADIUS * (tan(deg_to_rad(TOP_DEG)) - tan(deg_to_rad(BOTTOM_DEG))) / 2.0

## Width over height of the cylinder (Godot: height = radius * angle / aspect).
static func cylinder_aspect() -> float:
	return cyl_angle() / cylinder_height_r()

## The whole Artemis picture in one file (8192 x 4096, made for the layer):
## the near ground and the stars at full
## sharpness, where the three-file set keeps them at half. Read as WebP (not
## compressed) and without smaller copies: the layer reads it at full detail,
## and only while it is worked out.
const FULL_FILE := "res://src/assets/sky/artemis_schluter_8k.webp.bin"
## Headset test (Advanced Settings > Legacy > Artemis Version, not saved):
## other versions of the whole picture, artemis_schluter_opt_<name>.webp.bin
## beside FULL_FILE. "" is the normal picture.
const OPTION_PREFIX := "artemis_schluter_opt_"
static var version := ""
static func versions() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at("res://src/assets/sky/"):
		if f.begins_with(OPTION_PREFIX) and f.ends_with(".webp.bin"):
			out.append(f.trim_prefix(OPTION_PREFIX).trim_suffix(".webp.bin"))
	out.sort()
	# "long-fade" / "original-fade" left the menu (the uneven fade was
	# kept); the shader keeps them (fade_kind 1 / 0) for a later test.
	return out
static func full_file() -> String:
	if version != "":
		var f := "res://src/assets/sky/%s%s.webp.bin" % [OPTION_PREFIX, version]
		if FileAccess.file_exists(f):
			return f
	return FULL_FILE

func _read_pictures(file: String) -> void:
	if FileAccess.file_exists(file):
		var full: Image = NightSky.read_ready_made(file)
		_images = [full]
		return
	var w := NightSky.READY_ARTEMIS_SCHLUTER
	var out: Array = []
	for f in [NightSky.READY_FILES[w], NightSky.READY_BANDS[w], NightSky.READY_CAPS[w]]:
		var img: Image = NightSky.read_gpu_ready(f)
		if img != null and not img.is_empty() and not img.has_mipmaps():
			img.generate_mipmaps()
		out.append(img)
	_images = out

func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _reading_version != version and (_wanted or _cyl != null):
			_images = []
			_start_reading()
		elif _cyl != null:
			_change_picture()
		elif _wanted:
			_build()
		else:
			_images = []
	if _frames >= 0 and (not shown_check.is_valid() or shown_check.call()):
		_frames += 1
		if _frames >= BAKE_FRAMES:
			_cyl_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if _cap_vp != null:
				_cap_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_frames = -1
			_log("[SKY] layers ready %d ms after they were picked (cylinder %dx%d, overhead %dx%d, strength %d%%), now left alone"
				% [Time.get_ticks_msec() - _t0, CYL_SIZE.x, CYL_SIZE.y, CAP_PX, CAP_PX, int(round(_fade * 100.0))])
	if _hidden_since >= 0.0 and Time.get_ticks_msec() / 1000.0 - _hidden_since >= FREE_AFTER_S:
		free_layers()
		_log("[SKY] layers freed (hidden for %d s)" % int(FREE_AFTER_S))

func _take_textures() -> Array:
	var textures: Array = []
	for img in _images:
		textures.append(ImageTexture.create_from_image(img))
	_images = []
	while textures.size() < 3:
		textures.append(textures[0])
	return textures

## The layers stay; only what is drawn into them changes (hidden ones, within
## FREE_AFTER_S, are freed instead and made again when next shown).
func _change_picture() -> void:
	if not _wanted:
		free_layers()
		return
	if not (_images.size() in [1, 3]) or _images.has(null):
		_images = []
		_log("[SKY] layers: Artemis's pictures did not read")
		return
	var one := _images.size() == 1
	var textures := _take_textures()
	for m in [_cyl_mat, _cap_mat]:
		m.set_shader_parameter("one_picture", one)
		m.set_shader_parameter("sky", textures[0])
		m.set_shader_parameter("band", textures[1])
		m.set_shader_parameter("cap", textures[2])
	_cyl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_cap_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_frames = 0
	_log("[SKY] picture changed in the same layers (%s)" % (version if version != "" else "base"))

func _build() -> void:
	if not (_images.size() in [1, 3]) or _images.has(null) or _origin == null:
		_log("[SKY] layers: Artemis's pictures did not read")
		return
	var one := _images.size() == 1
	var size_read: Vector2i = _images[0].get_size()
	var textures := _take_textures()
	_cyl_vp = _bake_viewport(CYL_SIZE, cylinder_shader(), textures)
	_cyl_mat = (_cyl_vp.get_child(0) as ColorRect).material
	_cyl_mat.set_shader_parameter("one_picture", one)
	_cyl_mat.set_shader_parameter("fade_kind", 0 if version == ORIGINAL_FADE else (1 if version == LONG_FADE else 2))
	_cap_vp = _bake_viewport(Vector2i(CAP_PX, CAP_PX), cap_shader(), textures)
	_cap_mat = (_cap_vp.get_child(0) as ColorRect).material
	_cap_mat.set_shader_parameter("one_picture", one)
	_log("[SKY] layer drawn from %s (%dx%d)" % [("one picture (%s)" % (version if version != "" else "base")) if one else "the picture, band and cap", size_read.x, size_read.y])
	_apply_strength()
	_cyl = OpenXRCompositionLayerCylinder.new()
	_cyl.name = "SkyLayerCylinder"
	_cyl.layer_viewport = _cyl_vp
	_cyl.radius = RADIUS
	_cyl.central_angle = cyl_angle()
	_log("[SKY] curved layer %.9f rad round" % cyl_angle())
	_cyl.aspect_ratio = cylinder_aspect()
	_cyl.set_sort_order(CYL_SORT)
	_cyl.set_enable_hole_punch(false)
	_cyl.set_alpha_blend(not UNBLENDED_ALLOWED or _over_room or not scene_clear)
	_origin.add_child(_cyl)
	_cap = OpenXRCompositionLayerQuad.new()
	_cap.name = "SkyLayerOverhead"
	_cap.layer_viewport = _cap_vp
	_cap.quad_size = Vector2.ONE * cap_half_size() * 2.0
	_cap.set_sort_order(CAP_SORT)
	_cap.set_enable_hole_punch(false)
	_cap.set_alpha_blend(true)
	_origin.add_child(_cap)
	_log("[SKY] layers: curved %s, flat (overhead) %s"
		% ["offered" if _cyl.is_natively_supported() else "NOT offered", "offered" if _cap.is_natively_supported() else "NOT offered"])
	_frames = 0
	if not _wanted:
		hide_layers()

func _bake_viewport(size: Vector2i, shader: Shader, textures: Array) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var rect := ColorRect.new()
	rect.size = Vector2(size)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("sky", textures[0])
	mat.set_shader_parameter("band", textures[1])
	mat.set_shader_parameter("cap", textures[2])
	rect.material = mat
	vp.add_child(rect)
	add_child(vp)
	return vp

## The sky by direction, read exactly as the sky sphere reads it: the sphere's
## own layout (u from atan(x, z), v from the angle down from straight up), the
## horizon band over it and the overhead cap over that, with the same fades.
## The pictures come out gamma-encoded, as stored, which is what a 2D picture
## in a layer shows; between texels they are blended in linear light
## (texture_linear). Detail level 0: the layer pictures hold about as much
## detail as the sharpest picture. Written out premultiplied
## with no opacity (blend_premul_alpha, alpha 0): light added to what is under.
static func _sky_code() -> String:
	return """
render_mode blend_premul_alpha;
uniform sampler2D sky : filter_linear_mipmap, repeat_enable;
uniform sampler2D band : filter_linear_mipmap, repeat_enable;
// All three alike: texture_linear() takes any of them, and reads texels
// itself (it wraps across and clamps up and down on its own).
uniform sampler2D cap : filter_linear_mipmap, repeat_enable;
uniform float fade = 1.0;
// The whole sky in one picture (no band or cap read).
uniform bool one_picture = false;
// 1 with Passthrough off (opacity from brightness), 0 over the room.
uniform float by_brightness = 1.0;
// Premultiplied colour as stored; opacity its brightest channel.
// Over the room: the colour scaled by PT Fade and almost no opacity
// (2 of 255; 0 would be skipped), so the sky's light is added over the room,
// which Nightfall's own background dims by PT Fade everywhere, the patch
// under the feet included (as the sky sphere's see-through drawing does).
vec4 straight(vec3 s, float k) {
	s *= k;
	if (by_brightness > 0.5) {
		return vec4(s, max(max(s.r, s.g), s.b));
	}
	return vec4(s * fade, 2.0 / 255.0);
}
// The pictures store gamma-encoded (sRGB) values. Blending those directly
// takes light out of small bright points: a one-pixel star landing between
// texels comes out at well under half its light, and by how much depends on
// where it lands. So the four texels round the point are decoded to linear
// light, blended, and encoded again.
vec3 srgb_to_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}
vec3 lin_to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
int wrap_or_clamp(int i, int n, bool wrap) {
	if (!wrap) {
		return clamp(i, 0, n - 1);
	}
	if (i < 0) {
		return i + n;
	}
	if (i >= n) {
		return i - n;
	}
	return i;
}
vec3 texture_linear(sampler2D t, vec2 uv, bool wrap_x) {
	ivec2 n = textureSize(t, 0);
	vec2 p = uv * vec2(n) - 0.5;
	vec2 f = fract(p);
	ivec2 i = ivec2(floor(p));
	int x0 = wrap_or_clamp(i.x, n.x, wrap_x);
	int x1 = wrap_or_clamp(i.x + 1, n.x, wrap_x);
	int y0 = clamp(i.y, 0, n.y - 1);
	int y1 = clamp(i.y + 1, 0, n.y - 1);
	vec3 a = srgb_to_lin(texelFetch(t, ivec2(x0, y0), 0).rgb);
	vec3 b = srgb_to_lin(texelFetch(t, ivec2(x1, y0), 0).rgb);
	vec3 c = srgb_to_lin(texelFetch(t, ivec2(x0, y1), 0).rgb);
	vec3 e = srgb_to_lin(texelFetch(t, ivec2(x1, y1), 0).rgb);
	return lin_to_srgb(mix(mix(a, b, f.x), mix(c, e, f.x), f.y));
}
vec3 sky_at(vec3 d) {
	d = normalize(d);
	vec2 uv = vec2(fract(atan(d.x, d.z) / TAU), acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 col = texture_linear(sky, uv, true);
	if (one_picture) {
		return col;
	}
	float t = (uv.y - %.8f) / %.8f;
	// The band's upper edge fades over 0.35 of its height (about 6 degrees):
	// at the layer's full sharpness a shorter fade shows the band's finer
	// stars against the main picture's softer ones as a curved seam.
	float kb = smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.92, 1.0, t));
	if (kb > 0.0) {
		col = mix(col, texture_linear(band, vec2(uv.x, clamp(t, 0.0, 1.0)), true), kb);
	}
	float from_overhead = acos(clamp(d.y, -1.0, 1.0)) / %.8f;
	vec2 c = clamp(vec2(0.5) + 0.5 * from_overhead * d.xz / max(length(d.xz), 0.00001), vec2(0.0), vec2(1.0));
	float kc = smoothstep(%.8f, %.8f, d.y);
	if (kc > 0.0) {
		col = mix(col, texture_linear(cap, c, false), kc);
	}
	// The darkest stored level (1 of 255, the void round the feet) down to
	// true black, so it adds nothing. The one-picture file's black is true 0
	// already, so it keeps its faintest light (returned above).
	return max(col - vec3(1.0 / 255.0), vec3(0.0)) * (255.0 / 254.0);
}
float overhead_share(float up_deg) {
	return smoothstep(%.8f, %.8f, up_deg);
}
""" % [NightSky.BAND_TOP, NightSky.BAND_BOTTOM - NightSky.BAND_TOP, NightSky.CAP_ANGLE, sin(deg_to_rad(52.0)), sin(deg_to_rad(58.0)), CAP_FADE_FROM_DEG, CAP_FADE_TO_DEG]

## The cylinder's picture: across, the angle round (the middle faces -Z, then
## on toward +X, as Godot lays a cylinder layer out); down, the height on the
## cylinder from TOP_DEG above the horizon to BOTTOM_DEG below. Near its top it
## gives way to the overhead square (the two shares add up to one).
static func cylinder_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type canvas_item;
%s
// 0 the picture's own fade, 1 even long fade, 2 uneven.
uniform int fade_kind = 2;
float dither_noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
// The ground's fade to the dark under your feet, re-faded (SMOOTH_FADE_*):
// the picture's own smoothstep divided out, a longer smootherstep put in,
// never above the picture's own brightness; then +-1 level of noise
// (triangular) on the ground's faint last levels, none on the black.
vec3 refade(vec3 col, float up, vec2 px, float a, vec2 uv) {
	if (fade_kind == 0 || up > %.4f + 2.0) {
		return col;
	}
	float lo = %.4f;
	float span = %.4f;
	float t = 0.0;
	if (fade_kind == 1) {
		t = (up - lo) / span;
	} else {
		// Slow waves round the horizon: the black end 0 to about 4 degrees
		// higher, the start about 2 degrees either way.
		float lo_off = max(2.0 + 1.2 * sin(3.0 * a + 1.3) + 0.7 * sin(7.0 * a + 4.1) + 0.35 * sin(17.0 * a + 2.2), 0.0);
		float hi_off = min(1.0 * sin(4.0 * a + 0.5) + 0.6 * sin(9.0 * a + 2.9) + 0.3 * sin(23.0 * a + 5.0), 0.5); // never above 3.5 degrees down (a few places reached too far)
		float l = lo + lo_off;
		t = (up - l) / (lo + span + hi_off - l);
		// Brighter ground (lit rock, slopes) lasts a little longer than its
		// shadows: against the ground's average within about a degree.
		float here = dot(col, vec3(0.299, 0.587, 0.114));
		float round_it = 0.0;
		for (int k = 0; k < 8; k++) {
			float w = float(k) * 0.7853982;
			vec2 o = vec2(cos(w) / 360.0, sin(w) / 180.0);
			round_it += dot(texture_linear(sky, uv + o, true), vec3(0.299, 0.587, 0.114));
		}
		round_it /= 8.0;
		t += clamp(0.25 * (here - round_it) / max(round_it, 0.02), -0.12, 0.12);
	}
	t = clamp(t, 0.0, 1.0);
	float want = t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
	float had = smoothstep(%.4f, %.4f, up);
	col *= min(want / max(had, 0.0001), 1.0);
	float n = dither_noise(px) + dither_noise(px + vec2(17.31, 5.17)) - 1.0;
	float lit = smoothstep(0.0, 2.0 / 255.0, max(max(col.r, col.g), col.b));
	return max(col + vec3(n / 255.0 * lit), vec3(0.0));
}
void fragment() {
	float a = -0.5 * PI + (UV.x - 0.5) * %.8f;
	float h = %.8f - UV.y * %.8f;
	vec3 d = vec3(cos(a), h, sin(a));
	float up = degrees(atan(h));
	float edge = smoothstep(%.4f, %.4f, up);
	vec2 uv = vec2(fract(atan(d.x, d.z) / TAU), acos(clamp(normalize(d).y, -1.0, 1.0)) / PI);
	COLOR = straight(refade(sky_at(d), up, FRAGCOORD.xy, atan(d.x, d.z), uv) * edge, 1.0 - overhead_share(up));
}
""" % [_sky_code(), SMOOTH_FADE_TO_DEG, SMOOTH_FADE_FROM_DEG, SMOOTH_FADE_TO_DEG - SMOOTH_FADE_FROM_DEG, PICTURE_FADE_FROM_DEG, PICTURE_FADE_TO_DEG, cyl_angle(), tan(deg_to_rad(TOP_DEG)), cylinder_height_r(), -BOTTOM_DEG, -BOTTOM_DEG + BOTTOM_FADE_DEG]
	return s

## The overhead square's picture: a flat view straight up (left to
## right is +X, the top edge +Z), taking over from the cylinder between
## CAP_FADE_FROM_DEG and CAP_FADE_TO_DEG above the horizon. The two shares
## add up to one, and SteamVR adds the light of the two (opacity is the
## light's own brightness), so the hand-over has no edge.
static func cap_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type canvas_item;
%s
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * %.8f;
	vec3 d = vec3(p.x, 1.0, -p.y);
	float up = degrees(asin(normalize(d).y));
	COLOR = straight(sky_at(d), overhead_share(up));
}
""" % [_sky_code(), tan(deg_to_rad(CAP_REACH_DEG))]
	return s

func _log(line: String) -> void:
	if log_to.is_valid():
		log_to.call(line)
