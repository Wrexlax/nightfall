class_name ColorPickerPage
extends RefCounted

## Steam Frame: Advanced > Controllers & Cursor > Colors > a colour's
## button opens this page of the menu. A map to point at (hue across, white
## over the full colours to black downwards, with a strip of grays beside it),
## Hue, Saturation and Lightness to fine-tune, and a hex code typed or pasted
## on Nightfall's keyboard. What you pick shows on the real thing at once;
## SettingsController.set_picked_color() keeps it.

const WHITE_TIP := "White; for the controllers, SteamVR's own look."
var _default_btn: Button
const TITLES := {"cursor": "Cursor Color", "beam": "Beam Color", "controller": "Controller Color", "glow": "Glow Color"}
const MAP := Rect2(0, 0, 560, 400)
const GRAYS := Rect2(574, 0, 48, 400)
const RIGHT := 664.0
const WIDTH := 1352.0
const HEIGHT := 480.0
const BAR_X := 76.0       # a slider's bar, between its - and + buttons
const LIVE_MS := 80       # how often the real thing follows a drag

## The colour last opened (the page's title).
static var kind := "cursor"

var ui
var main
var page: Control
var active := false

var _hsl := Vector3(0.0, 100.0, 50.0)   # degrees, percent, percent
var _is_default := false
var _before: Array = []
var _typing := false
var _typed := ""
var _opened_keyboard := false
var _live_ms := 0
var _marks: Control
var _bars: Array = []      # [button, its Gradient, the value's label, its largest value]
var _now: Button
var _before_btn: Button
var _hex_btn: Button
var _note: Label

func _init(ui_controller, main_node) -> void:
	ui = ui_controller
	main = main_node

# --- colours -----------------------------------------------------------------

static func hsl_to_color(hsl: Vector3) -> Color:
	var full := Color.from_hsv(fposmod(hsl.x, 360.0) / 360.0, 1.0, 1.0)
	var gray := Color(0.5, 0.5, 0.5).lerp(full, hsl.y / 100.0)
	var l := hsl.z / 100.0
	return Color.BLACK.lerp(gray, l * 2.0) if l <= 0.5 else gray.lerp(Color.WHITE, l * 2.0 - 1.0)

## A gray has no hue and black and white no saturation: those stay as `keep` has them.
static func color_to_hsl(c: Color, keep: Vector3 = Vector3(0.0, 0.0, 0.0)) -> Vector3:
	var top := maxf(c.r, maxf(c.g, c.b))
	var low := minf(c.r, minf(c.g, c.b))
	var l := (top + low) / 2.0
	if top <= 0.0 or low >= 1.0:
		return Vector3(keep.x, keep.y, l * 100.0)
	var s := (top - low) / (1.0 - absf(2.0 * l - 1.0))
	return Vector3(c.h * 360.0 if s > 0.0 else keep.x, s * 100.0, l * 100.0)

## "#1A2B3C" from a typed or pasted code, with or without "#", 6 or 3 digits
## long; "" for anything else.
static func clean_hex(text: String) -> String:
	var t := text.strip_edges().trim_prefix("#").to_upper()
	if t.length() == 3:
		t = t[0] + t[0] + t[1] + t[1] + t[2] + t[2]
	if t.length() != 6:
		return ""
	for digit in t:
		if not digit in "0123456789ABCDEF":
			return ""
	return "#" + t

static func hex_of(c: Color) -> String:
	return "#" + c.to_html(false).to_upper()

## Black or white, whichever reads better on a colour.
static func ink_on(c: Color) -> Color:
	return Color.BLACK if c.srgb_to_linear().get_luminance() > 0.18 else Color.WHITE

# --- the page ----------------------------------------------------------------

func build_page() -> Control:
	page = Control.new()
	page.name = "ColorPage"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top = 76
	page.offset_left = 24
	page.offset_right = -24
	page.offset_bottom = -24
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.visible = false
	_bars.clear()
	var map := _area(MAP, _on_map)
	map.name = "ColorMap"
	_fill(map, _hue_gradient(Vector3(0, 100, 50)))
	_fill(map, _gradient([Color.WHITE, Color(1, 1, 1, 0), Color(0, 0, 0, 0), Color.BLACK], [0.0, 0.5, 0.5001, 1.0]), true)
	var grays := _area(GRAYS, _on_grays)
	grays.name = "GrayStrip"
	_fill(grays, _gradient([Color.WHITE, Color.BLACK], [0.0, 1.0]), true)
	# The ring that marks the colour, over both.
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.position = Vector2.ZERO
	_marks.size = Vector2(GRAYS.end.x, MAP.end.y)
	_marks.draw.connect(_draw_mark)
	page.add_child(_marks)
	_before_btn = _swatch(Rect2(RIGHT, 0, 196, 92), "Before", _put_back)
	_now = _swatch(Rect2(RIGHT + 208, 0, 196, 92), "Now", Callable())
	_hex_btn = _button("", Rect2(RIGHT + 416, 0, WIDTH - RIGHT - 416, 92), _start_typing, "Opens the keyboard to type a color code, such as FF8000. The sixth digit finishes it.\nPaste works too. Esc goes back.")
	_hex_btn.add_theme_font_size_override("font_size", 28)
	_bar(0, 112.0, "Hue", 359)
	_bar(1, 212.0, "Saturation", 100)
	_bar(2, 312.0, "Lightness", 100)
	_button("Back", Rect2(0, 416, 200, 64), close, "")
	_default_btn = _button("Default", Rect2(212, 416, 200, 64), _set_default, WHITE_TIP)
	_note = _text(Rect2(RIGHT, 424, WIDTH - RIGHT, 48), 22)
	_note.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	return page

func _text(rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", font_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(label)
	return label

func _button(text: String, rect: Rect2, action: Callable, tip: String) -> Button:
	var b: Button = ui.make_action_btn(text)
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = rect.size
	b.position = rect.position
	b.size = rect.size
	if tip != "":
		ui._set_button_tooltip(b, tip)
	page.add_child(b)
	b.button_down.connect(action)
	return b

## A spot to press and drag on. A button, so that the press doesn't pick the
## menu up (XRInteraction._ui_point_is_empty()) and the drag stays with it.
func _area(rect: Rect2, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.position = rect.position
	b.size = rect.size
	b.gui_input.connect(_on_area_input.bind(b, action))
	page.add_child(b)
	return b

func _on_area_input(event: InputEvent, b: Button, action: Callable) -> void:
	var done := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		done = not event.pressed
	elif not (event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		return
	var at := Vector2(clampf(event.position.x / b.size.x, 0.0, 1.0), clampf(event.position.y / b.size.y, 0.0, 1.0))
	_stop_typing()
	action.call(at)
	_changed(done)

func _swatch(rect: Rect2, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size", 22)
	b.text = title
	b.set_meta("title", title)
	page.add_child(b)
	if action.is_valid():
		b.button_down.connect(action)
		ui._set_button_tooltip(b, "The color you had when you opened this page. Press to go back to it.")
	return b

func _paint(b: Button, c: Color, is_default: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.13, 0.13, 0.16) if is_default and kind == "controller" else c
	box.set_corner_radius_all(16)
	box.set_border_width_all(2)
	box.border_color = Color(1, 1, 1, 0.35)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, box)
	# The menu's own hover pass puts these back (UIController._collect_buttons()).
	b.set_meta("dual_hover_norm", box)
	b.set_meta("dual_hover_hover", box)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(color, ink_on(box.bg_color))
	b.text = Localization.t(b.get_meta("title")) + ("\n" + Localization.t("Default") if is_default else "")

func _bar(index: int, y: float, title: String, largest: int) -> void:
	var label := _text(Rect2(RIGHT + BAR_X, y, 300, 30), 22)
	label.text = title
	var value := _text(Rect2(WIDTH - BAR_X - 150, y, 150, 30), 22)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button("−", Rect2(RIGHT, y + 27, 64, 64), _step.bind(index, -1), "")
	_button("+", Rect2(WIDTH - 64, y + 27, 64, 64), _step.bind(index, 1), "")
	var area := _area(Rect2(RIGHT + BAR_X, y + 32, WIDTH - RIGHT - BAR_X * 2.0, 54), func(at: Vector2): _hsl[index] = roundf(at.x * largest))
	var gradient := _hue_gradient(Vector3(0, 100, 50)) if index == 0 else _gradient([Color.BLACK, Color.GRAY, Color.WHITE], [0.0, 0.5, 1.0])
	_fill(area, gradient)
	var knob := Control.new()
	knob.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knob.draw.connect(func():
		var x := clampf(_hsl[index] / largest, 0.0, 1.0) * knob.size.x
		knob.draw_rect(Rect2(x - 5, -4, 10, knob.size.y + 8), Color.BLACK)
		knob.draw_rect(Rect2(x - 3, -2, 6, knob.size.y + 4), Color.WHITE))
	area.add_child(knob)
	_bars.append([knob, gradient, value, largest])

static func _gradient(colors: Array, offsets: Array) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	return g

## Seven stops a sixth of the wheel apart: between two of them every part of a
## colour changes in a straight line, so the bar is exact.
static func _hue_gradient(hsl: Vector3) -> Gradient:
	var colors := []
	var offsets := []
	for i in 7:
		colors.append(hsl_to_color(Vector3(i * 60.0, hsl.y, hsl.z)))
		offsets.append(i / 6.0)
	return _gradient(colors, offsets)

func _fill(parent: Control, gradient: Gradient, down: bool = false) -> void:
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4 if down else 384
	texture.height = 400 if down else 4
	if down:
		texture.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)

func _draw_mark() -> void:
	if _is_default:
		return
	var y := (1.0 - _hsl.z / 100.0) * MAP.size.y
	var at := Vector2(_hsl.x / 360.0 * MAP.size.x, y) if _hsl.y >= 0.5 else Vector2(GRAYS.get_center().x, y)
	_marks.draw_arc(at, 13.0, 0.0, TAU, 40, Color.BLACK, 6.0, true)
	_marks.draw_arc(at, 13.0, 0.0, TAU, 40, Color.WHITE, 3.0, true)

# --- opening and closing -----------------------------------------------------

func open(which: String) -> void:
	kind = which
	var controller = main.settings_controller
	_before = controller.color_state(kind)
	_read()
	_paint(_before_btn, controller.color_now(kind), _is_default)
	_note.text = ""
	_refresh()

func set_active(on: bool) -> void:
	if active and not on:
		_stop_typing()
	active = on
	if page:
		page.visible = on

func close() -> void:
	ui.close_color_page()

## The page's state from the settings.
func _read() -> void:
	var controller = main.settings_controller
	_is_default = controller.color_is_default(kind)
	ui._set_button_tooltip(_default_btn, "Blue" if kind == "glow" else WHITE_TIP)
	_hsl = Vector3(0.0, 100.0, 50.0) if _is_default and kind != "glow" else color_to_hsl(controller.color_now(kind), Vector3(_hsl.x, 0.0, 0.0))

func _refresh() -> void:
	var c := hsl_to_color(_hsl)
	_paint(_now, Color.WHITE if _is_default and kind != "glow" else c, _is_default)
	_hex_btn.text = "Hex  " + ("#" + _typed + "_" if _typing else (Localization.t("Default") if _is_default else hex_of(c)))
	_hex_btn.add_theme_font_size_override("font_size", 22 if _is_default and not _typing else 28)   # a long word for Default must fit
	_hex_btn.add_theme_color_override("font_color", Color(1.0, 0.72, 0.25) if _typing else Color(1, 1, 1, 0.85))
	var hue_bar := _hue_gradient(_hsl)
	_bars[0][1].colors = hue_bar.colors
	_bars[1][1].colors = PackedColorArray([hsl_to_color(Vector3(_hsl.x, 0, _hsl.z)), hsl_to_color(Vector3(_hsl.x, 50, _hsl.z)), hsl_to_color(Vector3(_hsl.x, 100, _hsl.z))])
	_bars[2][1].colors = PackedColorArray([Color.BLACK, hsl_to_color(Vector3(_hsl.x, _hsl.y, 50)), Color.WHITE])
	for i in 3:
		_bars[i][2].text = ("%d°" if i == 0 else "%d%%") % roundi(_hsl[i])
		_bars[i][0].queue_redraw()
	_marks.queue_redraw()
	if main.has_method("wake_menu_picture"):
		main.wake_menu_picture()

# --- picking -----------------------------------------------------------------

func _on_map(at: Vector2) -> void:
	_hsl = Vector3(minf(at.x * 360.0, 359.0), 100.0, (1.0 - at.y) * 100.0)

func _on_grays(at: Vector2) -> void:
	_hsl = Vector3(_hsl.x, 0.0, (1.0 - at.y) * 100.0)

func _step(index: int, by: int) -> void:
	_stop_typing()
	var v := roundf(_hsl[index]) + by
	_hsl[index] = fposmod(v, 360.0) if index == 0 else clampf(v, 0.0, 100.0)
	_changed(true)

## The colour changed: shown here at once, on the real thing every LIVE_MS
## while dragging, and kept when let go.
func _changed(done: bool) -> void:
	_is_default = false
	_note.text = ""
	_refresh()
	var now := Time.get_ticks_msec()
	if done or now - _live_ms >= LIVE_MS:
		_live_ms = now
		main.settings_controller.set_picked_color(kind, hex_of(hsl_to_color(_hsl)), done)

func _set_default() -> void:
	_stop_typing()
	main.settings_controller.set_picked_color(kind, "", true)
	_read()
	_refresh()

func _put_back() -> void:
	_stop_typing()
	main.settings_controller.restore_color(kind, _before)
	_read()
	_refresh()

# --- the hex code, on Nightfall's keyboard -----------------------------------

func _start_typing() -> void:
	if _typing:
		_stop_typing()
		_refresh()
		return
	_typing = true
	_typed = ""
	_note.text = "Type 6 digits: 0-9 and A-F."
	var keyboard = main.get("virtual_keyboard")
	if keyboard and not keyboard.visible:
		keyboard.toggle()
		_opened_keyboard = true
	_refresh()

func _stop_typing() -> void:
	if not _typing:
		return
	_typing = false
	_note.text = ""
	var keyboard = main.get("virtual_keyboard")
	if _opened_keyboard and keyboard and keyboard.visible:
		keyboard.toggle()
	_opened_keyboard = false

## A key of Nightfall's keyboard. True while a code is being typed: the key
## then stays here instead of going to the PC. (Nightfall's own keys, such as
## the panels' tabs, still work.)
func take_key(key_code: int) -> bool:
	if not _typing or not active or main.get("ui_visible") == false:
		return false
	if key_code == VirtualKeyboard.SHORTCUT_PASTE:
		_paste()
		return true
	if key_code < 0:
		return false
	match key_code:
		KEY_ESCAPE:
			_stop_typing()
		KEY_BACKSPACE:
			_typed = _typed.left(-1)
		KEY_ENTER, KEY_KP_ENTER:
			_use_code(_typed)
			return true
		_:
			if (key_code >= KEY_0 and key_code <= KEY_9) or (key_code >= KEY_A and key_code <= KEY_F):
				_typed += char(key_code)
				if _typed.length() == 6:
					_use_code(_typed)
					return true
	_refresh()
	return true

func _use_code(text: String) -> void:
	var hex := clean_hex(text)
	if hex == "":
		_note.text = "That isn't a color code. Type 6 digits: 0-9 and A-F."
		_refresh()
		return
	_stop_typing()
	_hsl = color_to_hsl(Color(hex), _hsl)
	_is_default = false
	main.settings_controller.set_picked_color(kind, hex, true)
	_refresh()

func _paste() -> void:
	var sharing = main.get("clipboard_sharing")
	var text: String = await sharing.read_local.call() if sharing else DisplayServer.clipboard_get()
	if _typing:
		_use_code(text.left(20))
