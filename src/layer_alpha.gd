## Advanced Settings > Legacy > Layer Alpha, a headset test for this run only
## (not saved): how the beam, menu, keyboard and cursor layers hand their
## colour to SteamVR.
## Current: as before. Curve-corrected: the layer's own picture keeps drawing
## as before into a hidden picture of the same size (its own viewport, which
## the rest of the app still uses for input and updates); a second picture
## made here reads it as a normal texture and hands SteamVR the colour
## premultiplied in linear light, put back on the sRGB curve. The second
## picture is what the layer shows, so SteamVR still gets one picture per
## layer: the layer count does not change.
## (Reading back the layer's own picture gave black on the
## headset, because those pictures are drawn straight into SteamVR's images.)
class_name LayerAlpha
extends Node

const LABELS := ["Current", "Curve-corrected"]
const TARGETS := ["CompLaserRightLayer", "CompLaserLeftLayer", "CompUILayer", "CompKBLayer",
	"CompCursorLayer", "LeftCompCursorLayer"]
const META_CONTENT := "nf_alpha_content"
const META_DISPLAY := "nf_alpha_display"
const SHADER := """shader_type canvas_item;
render_mode blend_disabled, unshaded;
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
vec3 to_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)); }
void fragment() {
	// The hidden picture holds colour already times opacity, in sRGB values
	// (Godot's 2D blending over a clear background).
	vec4 c = texture(TEXTURE, UV);
	vec3 straight = c.a > 0.0 ? clamp(c.rgb / c.a, 0.0, 1.0) : vec3(0.0);
	COLOR = vec4(to_srgb(to_linear(straight) * c.a), c.a);
}
"""

var mode := 0
var _scan_in := 0.0
var _report_in := -1.0
var _material: ShaderMaterial = null
## display viewport -> content viewport, for every wrapped layer.
var _pairs := {}

func set_mode(m: int) -> void:
	mode = clampi(m, 0, LABELS.size() - 1)
	_scan_in = 0.0
	_report_in = 2.0
	_scan()

func _process(delta: float) -> void:
	_mirror()
	if mode == 0 and _report_in < 0.0 and _pairs.is_empty():
		return
	_scan_in -= delta
	if _scan_in <= 0.0:
		_scan_in = 1.0
		_scan()
	if _report_in >= 0.0:
		_report_in -= delta
		if _report_in < 0.0:
			_report()

## Each display picture follows its hidden picture's size and update mode, so
## a beam whose viewport the app stops also stops here.
func _mirror() -> void:
	for d in _pairs.keys():
		var c = _pairs[d]
		if not is_instance_valid(d) or not is_instance_valid(c):
			_pairs.erase(d)
			continue
		if d.size != c.size:
			d.size = c.size
		if d.render_target_update_mode != c.render_target_update_mode:
			d.render_target_update_mode = c.render_target_update_mode

func _scan() -> int:
	var wrapped := 0
	for n in get_tree().root.find_children("*", "OpenXRCompositionLayer", true, false):
		var l := n as OpenXRCompositionLayer
		if not String(l.name) in TARGETS:
			continue
		if mode == 1:
			if _wrap(l):
				wrapped += 1
		else:
			_unwrap(l)
	return wrapped

## The viewport the layer would show without this test (null while the layer
## census has taken its picture away).
func _current_viewport(l: OpenXRCompositionLayer) -> SubViewport:
	if l.layer_viewport != null:
		return l.layer_viewport
	if l.has_meta("nf_freed_viewport"):
		return l.get_meta("nf_freed_viewport")
	return null

func _wrap(l: OpenXRCompositionLayer) -> bool:
	var vp := _current_viewport(l)
	if vp == null or not is_instance_valid(vp):
		return false
	if _pairs.has(vp):
		return true
	# The app put the plain viewport back (or this is the first time): make
	# or reuse a display picture for it.
	var display: SubViewport = vp.get_meta(META_DISPLAY) if vp.has_meta(META_DISPLAY) else null
	if display == null or not is_instance_valid(display):
		display = _make_display(vp)
		vp.set_meta(META_DISPLAY, display)
	_pairs[display] = vp
	if l.layer_viewport == vp:
		l.set_layer_viewport(display)
	elif l.layer_viewport == null:
		l.set_meta("nf_freed_viewport", display)
	return true

func _unwrap(l: OpenXRCompositionLayer) -> void:
	var vp := _current_viewport(l)
	if vp == null or not _pairs.has(vp):
		return
	var content: SubViewport = _pairs[vp]
	_pairs.erase(vp)
	if l.layer_viewport == vp:
		l.set_layer_viewport(content)
	elif l.layer_viewport == null:
		l.set_meta("nf_freed_viewport", content)
	content.remove_meta(META_DISPLAY)
	vp.queue_free()

func _make_display(content: SubViewport) -> SubViewport:
	if _material == null:
		var sh := Shader.new()
		sh.code = SHADER
		_material = ShaderMaterial.new()
		_material.shader = sh
	var d := SubViewport.new()
	d.name = String(content.name) + "NfAlpha"
	d.disable_3d = true
	d.transparent_bg = true
	d.size = content.size
	d.render_target_update_mode = content.render_target_update_mode
	d.set_meta(META_CONTENT, content)
	var r := TextureRect.new()
	r.name = "Converted"
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.texture = content.get_texture()
	r.material = _material
	d.add_child(r)
	content.get_parent().add_child(d)
	return d

func _report() -> void:
	var wrapped := _scan()
	var names := []
	for d in _pairs.keys():
		if is_instance_valid(d):
			names.append("%s %dx%d" % [String(_pairs[d].name), d.size.x, d.size.y])
	var main = get_parent()
	if main and main.has_method("_log"):
		main._log("[LAYERS] Layer alpha %s: %d of %d layers converted: %s" % [LABELS[mode], wrapped if mode == 1 else 0, TARGETS.size(), ", ".join(names)])
