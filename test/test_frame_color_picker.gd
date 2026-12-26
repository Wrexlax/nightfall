extends SceneTree
## The colour picker page: colours and codes, picking, the hex code on
## Nightfall's keyboard, what is saved, and what an earlier build makes of it.

class State extends RefCounted:
	var saves := 0
	func save_state() -> void: saves += 1

class Keyboard extends Node3D:
	func toggle() -> void: visible = not visible

class Sharing extends RefCounted:
	var text := ""
	var read_local: Callable = func() -> String: return text

class Settings extends SettingsController:
	var applied: Array = []
	func _apply_color(kind: String) -> void: applied.append(kind)

class Menu extends UIController:
	var closed := 0
	func close_color_page() -> void: closed += 1

class Main extends Node3D:
	var settings := AppSettings.new()
	var state_manager := State.new()
	var virtual_keyboard := Keyboard.new()
	var clipboard_sharing := Sharing.new()
	var settings_controller
	var ui_visible := true
	var _btn_style := StyleBoxFlat.new()
	var _btn_hover := StyleBoxFlat.new()
	var ambient_colors: Array = [Color.WHITE, Color(1.0, 0.12, 0.08), Color(1.0, 0.72, 0.45)]
	func _log(_text: String) -> void: pass

func _init() -> void:
	call_deferred("_run")

func _press(b: Button, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at * b.size
	b.gui_input.emit(e)

func _run() -> void:
	# HSL there and back, every tenth of each colour part.
	for r in 11: for g in 11: for b in 11:
		var c := Color(r / 10.0, g / 10.0, b / 10.0)
		assert(ColorPickerPage.hsl_to_color(ColorPickerPage.color_to_hsl(c)).is_equal_approx(c), str(c))
	assert(ColorPickerPage.clean_hex(" ff8000 ") == "#FF8000" and ColorPickerPage.clean_hex("#1af") == "#11AAFF")
	for bad in ["", "#", "12", "12345", "GG0000", "#1234567", "-12345", "0x1234", "red"]:
		assert(ColorPickerPage.clean_hex(bad) == "", bad)
	# The slider's gradients are exact between their stops.
	for h in range(0, 360, 7):
		var g := ColorPickerPage._hue_gradient(Vector3(0, 63, 38))
		assert(g.sample(h / 360.0).is_equal_approx(ColorPickerPage.hsl_to_color(Vector3(h, 63, 38))))

	var main := Main.new()
	root.add_child(main)
	main.add_child(main.virtual_keyboard)
	main.virtual_keyboard.visible = false
	var sc := Settings.new(main)
	main.settings_controller = sc
	var menu := Menu.new(main)
	var page := ColorPickerPage.new(menu, main)
	main.add_child(page.build_page())
	var s: AppSettings = main.settings

	# Opening changes nothing and saves nothing, whatever an earlier build saved.
	for pick in [Vector2i(-2, 100), Vector2i(-3, 45), Vector2i(67, 50), Vector2i(8, 155), Vector2i(-1, 100)]:
		s.beam_hue = pick.x
		s.beam_tone = pick.y
		var was := sc.color_now("beam")
		page.open("beam")
		page.set_active(true)
		assert(s.beam_hue == pick.x and s.beam_tone == pick.y and s.beam_hex == "" and sc.color_now("beam") == was and main.state_manager.saves == 0)
		assert(page._is_default == (pick.x in [-2, -1]))
		if not page._is_default:
			assert(ColorPickerPage.hsl_to_color(page._hsl).is_equal_approx(was))

	# The map: shown while dragging, saved when let go. The middle row is the full colours.
	page.open("cursor")
	var map: Button = page.page.get_node("ColorMap")
	_press(map, Vector2(1.0 / 3.0, 0.5), true)
	assert(s.cursor_hex == "#00FF00" and main.state_manager.saves == 0 and sc.applied == ["cursor"])
	_press(map, Vector2(2.0 / 3.0, 0.75), false)
	assert(s.cursor_hex == "#000080" and main.state_manager.saves == 1, s.cursor_hex)
	assert(PcCursorShapes.is_dark(sc.color_now("cursor")), "navy gets the white outline")
	_press(page.page.get_node("GrayStrip"), Vector2(0.5, 1.0), false)
	assert(s.cursor_hex == "#000000")
	# A step on each slider's buttons.
	page._hsl = Vector3(0, 100, 50)
	page._step(0, -1)
	assert(roundi(page._hsl.x) == 359)
	page._step(2, 1)
	assert(roundi(page._hsl.z) == 51)
	# Before puts the old one back exactly.
	page._put_back()
	assert(s.cursor_hex == "" and sc.color_is_default("cursor") and page._is_default)

	# The hex code, typed: the keyboard opens, keeps its keys here, and goes away again.
	page.open("controller")
	assert(sc.color_is_default("controller") and not page.take_key(KEY_A))
	page._start_typing()
	assert(main.virtual_keyboard.visible)
	for key in [KEY_F, KEY_F, KEY_8, KEY_Z, KEY_SHIFT, KEY_0, KEY_1, KEY_BACKSPACE, KEY_0]:
		assert(page.take_key(key))
	assert(page._typed == "FF800" and s.controller_hex == "")
	assert(not page.take_key(VirtualKeyboard.SHORTCUT_TRACKPAD))
	assert(page.take_key(KEY_0) and s.controller_hex == "#FF8000" and not main.virtual_keyboard.visible and not page.take_key(KEY_A))
	assert(not sc.color_is_default("controller") and sc.color_now("controller") == Color("#FF8000"))
	main.clipboard_sharing.text = "#abc\n"
	page._start_typing()
	assert(page.take_key(VirtualKeyboard.SHORTCUT_PASTE))
	await process_frame
	assert(s.controller_hex == "#AABBCC")
	main.clipboard_sharing.text = "hello"
	page._start_typing()
	page.take_key(VirtualKeyboard.SHORTCUT_PASTE)
	await process_frame
	assert(s.controller_hex == "#AABBCC" and page._typing)
	main.ui_visible = false
	assert(not page.take_key(KEY_A), "with the menu closed the keys go to the PC")
	main.ui_visible = true
	page.set_active(false)
	assert(not page._typing and not main.virtual_keyboard.visible)

	# Saved exactly; an earlier build finds the nearest hue and tone.
	var cfg := ConfigFile.new()
	SettingsPersistence.write_app(cfg, s)
	var back := AppSettings.new()
	SettingsPersistence.read_app(cfg, back, true, [0])
	assert(back.controller_hex == "#AABBCC" and SettingsController.color_from(back, main.ambient_colors, "controller") == Color("#AABBCC"))
	assert(cfg.get_value("colors", "controller_hue") == s.controller_hue and s.controller_hue != SettingsController.HUE_DEFAULT)
	for pick in [Vector2i(67, 50), Vector2i(8, 155), Vector2i(-3, 90), Vector2i(0, 100)]:
		assert(SettingsController.nearest_pick(SettingsController.color_at(pick.x, pick.y)) == pick)
	sc.set_picked_color("controller", "", true)
	assert(sc.color_is_default("controller") and s.controller_hue == SettingsController.HUE_DEFAULT)
	main.free()
	print("Color picker tests passed")
	quit()
