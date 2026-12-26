class_name PcCursorShapes
extends RefCounted

## Steam Frame: the VR cursor (Cursor Type: Pointer) takes the shape of
## the cursor the PC shows: the resize arrows at a window's edge, the text
## cursor over text, the hand over a link. Meteor says which ("cursor-shape";
## PcCursorWatch asks it). The pictures are KDE's Breeze cursors, redrawn by
## steam-frame/make_cursor_art.py as a white fill and a black outline (their
## credit and licence: licences/breeze-cursors.txt). 256 x 256, the arrow
## 176 x 256; it is shown 44 x 64 where the others are 64 x 64.

const ARROW := "arrow"
const ARROW_WIDTH := 44.0 / 64.0
## Meteor's name for a cursor a program drew itself that it can't tell.
const OTHER := "other"

## Where the point is in each picture, as a fraction from its top left
## (make_cursor_art.py prints them).
const HOT_SPOTS := {
	"arrow": Vector2(0.1131, 0.0894),
	"resize-we": Vector2(0.5, 0.5),
	"resize-ns": Vector2(0.5, 0.5),
	"resize-nwse": Vector2(0.5, 0.5),
	"resize-nesw": Vector2(0.5, 0.5),
	"move": Vector2(0.5, 0.5),
	"cross": Vector2(0.5, 0.5),
	"text": Vector2(0.5, 0.5),
	"no": Vector2(0.5, 0.5),
	"wait": Vector2(0.5, 0.5),
	"link": Vector2(0.4428, 0.0863),
	"busy": Vector2(0.0670, 0.0759),
	"grab": Vector2(0.6017, 0.5099),
	"grabbing": Vector2(0.5602, 0.3972),
	"zoom-in": Vector2(0.4046, 0.3814),
	"zoom-out": Vector2(0.4046, 0.3814),
	"copy": Vector2(0.0669, 0.0759),
	"alias": Vector2(0.0670, 0.0759),
	"help": Vector2(0.0669, 0.0759),
	"col-resize": Vector2(0.5, 0.5),
	"row-resize": Vector2(0.5, 0.5),
	"vertical-text": Vector2(0.5, 0.5),
	"cell": Vector2(0.5, 0.5),
	"scroll": Vector2(0.5, 0.5),
	"up": Vector2(0.5, 0.1045),
	"pen": Vector2(0.1319, 0.8681),
}

## The part of a picture that turns while it shows: its middle and radius, as
## fractions of the picture. The shader turns it, at Breeze's own speed.
const SPINNERS := {
	"wait": Vector3(0.5, 0.5, 0.4091),
	"busy": Vector3(0.6562, 0.7366, 0.1821),
}

static var _textures := {}

## Advanced > Controllers & Cursor > Cursor Color (set_tint()): multiplied into
## every cursor picture and the Circle (white fills take it, outlines stay
## black). On a very dark colour the outline is white instead, as on a black
## Windows cursor; the Circle, which has none, gets a thin white edge.
static var tint := Color.WHITE
static var white_outline := false

## Darker than this (relative luminance), a black outline has less than 2:1
## contrast with the fill: (0.05 + 0.05) / 0.05. Full blue, the darkest colour
## at Shade's middle, is 0.072 and keeps the black one.
const DARK := 0.05

static func is_dark(c: Color) -> bool:
	return c.srgb_to_linear().get_luminance() < DARK

static func set_tint(c: Color) -> void:
	tint = Color(c.r, c.g, c.b, 1.0)
	white_outline = is_dark(tint)

## A cursor picture (white fill, black outline) with the two chosen apart.
## `soften` picks a smaller copy of the picture than its size asks for, for a
## cursor that is shown smaller still later on (soften_for()).
const _CURSOR_CODE := """shader_type canvas_item;
uniform vec3 fill = vec3(1.0);
uniform vec3 edge = vec3(0.0);
uniform float alpha_mult = 1.0;
uniform float soften = 0.0;
uniform vec3 spinner = vec3(0.0);
const float TURN_SECONDS = 0.72;
void fragment() {
	vec2 across = dFdx(UV) / TEXTURE_PIXEL_SIZE;
	vec2 down = dFdy(UV) / TEXTURE_PIXEL_SIZE;
	float lod = max(log2(max(max(length(across), length(down)), 1.0)) + soften, 0.0);
	vec2 at = UV - spinner.xy;
	if (dot(at, at) < spinner.z * spinner.z) {
		float turn = TIME * TAU / TURN_SECONDS;
		at = vec2(at.x * cos(turn) + at.y * sin(turn), at.y * cos(turn) - at.x * sin(turn));
	}
	vec4 t = textureLod(TEXTURE, spinner.xy + at, lod);
	COLOR = vec4(mix(edge, fill, t.r), t.a * alpha_mult);
}
"""
## The same for the 3D scene's cursors.
const _SCENE_CODE := """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, blend_mix;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 fill : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = mix(vec3(1.0), fill.rgb, t.r);
	ALPHA = t.a;
}
"""
static var _cursor_shader: Shader
static var _scene_shader: Shader

## Puts the tint on a cursor picture and turns what turns in it; `dim` is the
## faint look of a cursor whose controller is asleep.
static func paint(item: TextureRect, dim: Color = Color.WHITE, shape: String = ARROW) -> void:
	var m := item.material as ShaderMaterial
	if m == null:
		if _cursor_shader == null:
			_cursor_shader = Shader.new()
			_cursor_shader.code = _CURSOR_CODE
		m = ShaderMaterial.new()
		m.shader = _cursor_shader
		item.material = m
		item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var edge := 1.0 if white_outline else 0.0
	m.set_shader_parameter("fill", Vector3(tint.r * dim.r, tint.g * dim.g, tint.b * dim.b))
	m.set_shader_parameter("edge", Vector3(dim.r, dim.g, dim.b) * edge)
	m.set_shader_parameter("alpha_mult", dim.a)
	m.set_shader_parameter("spinner", SPINNERS.get(shape, Vector3.ZERO))

## The headset shows the 64-pixel cursor layer smaller than that (`degrees`
## tall, at about 20 pixels a degree), and shrinks it without smoothing: a
## thin outline then comes and goes as the cursor moves. How much softer to
## draw it, in halvings, so that it holds together.
const HEADSET_PIXELS_PER_DEGREE := 20.0
static func soften_for(degrees: float) -> float:
	return clampf(log(64.0 / maxf(degrees * HEADSET_PIXELS_PER_DEGREE, 1.0) * 0.6) / log(2.0), 0.0, 3.0)

static func set_soften(item: TextureRect, amount: float) -> void:
	if item and item.material is ShaderMaterial:
		(item.material as ShaderMaterial).set_shader_parameter("soften", amount)

## Puts the tint on a cursor in the 3D scene. Its own material keeps the
## black outline; the one for dark colours is drawn in its place.
static func paint_scene(cursor: MeshInstance3D) -> void:
	var own := cursor.get_meta("own_material", cursor.material_override) as StandardMaterial3D
	if own == null:
		return
	cursor.set_meta("own_material", own)
	own.albedo_color = tint
	if not white_outline:
		cursor.material_override = own
		return
	var m := cursor.material_override as ShaderMaterial
	if m == null:
		if _scene_shader == null:
			_scene_shader = Shader.new()
			_scene_shader.code = _SCENE_CODE
		m = ShaderMaterial.new()
		m.shader = _scene_shader
		m.render_priority = own.render_priority
		m.set_shader_parameter("tex", cursor.get_meta("dark_texture", own.albedo_texture))
		cursor.material_override = m
	m.set_shader_parameter("fill", tint)

## Puts the tint on a circle_cursor.gdshader material.
static func tint_circle(material: Material) -> void:
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		(material as ShaderMaterial).set_shader_parameter("white_edge", white_outline)

## The shape over Nightfall's own handles beside a screen, Meteor or
## not: a corner's diagonal resize arrow, the move arrows on the grab bar,
## also while one is being dragged (the ray can slip off it). Corners by
## VRScreen.create_corner_handles' order: top-left, top-right, bottom-left,
## bottom-right.
static func for_handles(role: StringName, corner: int, dragged_corner: int, dragging_bar: bool) -> String:
	if dragged_corner >= 0:
		return corner_shape(dragged_corner)
	if dragging_bar:
		return "move"
	if role == &"corner" and corner >= 0:
		return corner_shape(corner)
	if role == &"grab_bar":
		return "move"
	return ARROW

static func corner_shape(corner: int) -> String:
	return "resize-nwse" if corner == 0 or corner == 3 else "resize-nesw"

## The shape drawn for a name Meteor gave: one with a picture, else the
## arrow ("other", "hidden", or a name from a newer Meteor).
static func drawn(name: String) -> String:
	return name if HOT_SPOTS.has(name) else ARROW

## The shape for an answer. A cursor Meteor can't tell keeps the one that was
## showing for as long as a mouse button is held; after that it is OTHER, apart
## from the arrow until it is drawn (as the arrow, by drawn()).
static func after(shape: String, name: String, held: bool) -> String:
	if name == OTHER:
		return shape if held else OTHER
	return drawn(name)

static func hot_spot(name: String) -> Vector2:
	return HOT_SPOTS.get(name, Vector2.ZERO)

## The same in the square the Frame's cursor layer shows: the arrow has its
## left side only.
static func hot_spot_in_square(name: String) -> Vector2:
	return hot_spot(name) * Vector2(ARROW_WIDTH if name == ARROW else 1.0, 1.0)

## A shape's picture, loaded the first time, with its smaller copies (made here:
## the import settings that would make them aren't in the repository).
static func texture(name: String) -> Texture2D:
	if not HOT_SPOTS.has(name):
		return null
	if not _textures.has(name):
		var picture: Texture2D = load("res://src/assets/cursors/%s.png" % name)
		var image := picture.get_image() if picture else null
		if image and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			image.generate_mipmaps()
			picture = ImageTexture.create_from_image(image)
		_textures[name] = picture
	return _textures[name]
