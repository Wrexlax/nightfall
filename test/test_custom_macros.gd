extends SceneTree

# Custom Shortcuts: made, named, changed and deleted on the keyboard's Win panel,
# sent from there, and used as a controller button's job.

class Stream extends RefCounted:
	var keys: Array = []
	func send_keyboard_event(code: int, action: int, _modifiers: int) -> void: keys.append([code, action])
	func send_mouse_button_event(_action: int, _button: int) -> void: pass

class State extends RefCounted:
	var saves := 0
	func save_state() -> void: saves += 1

class Interaction extends RefCounted:
	var _active_hand := "right"

class Sharing extends RefCounted:
	var asked: Array = []
	func perform(operation: String, send: Callable) -> void:
		asked.append(operation)
		send.call()

class Menu extends UIController:
	func refresh_ui_buttons() -> void: pass

class Owner extends Node3D:
	var device_is_steam_frame := true
	var is_streaming := true
	var browser_prototype = null
	var screen_sources = null
	var composition_panels = null
	var pcvr_handover = null
	var clipboard_sharing = null
	var controller_mapper = null
	var ui_controller = null
	var _ui_status_label = null
	var _btn_style := StyleBoxFlat.new()
	var _btn_hover := StyleBoxFlat.new()
	var settings := AppSettings.new()
	var state_manager := State.new()
	var stream_backend := Stream.new()
	var xr_interaction := Interaction.new()
	var right_hand := XRController3D.new()
	var button_bindings: ButtonBindings
	var input_handler: InputHandler
	var logged: Array = []
	func _init() -> void:
		input_handler = InputHandler.new(self)
		add_child(right_hand)
	func hover_buzz(_hand: String) -> void: pass
	func _log(text: String) -> void: logged.append(text)

var owner: Owner
var keyboard: VirtualKeyboard

func _kd(key_code: int) -> Dictionary:
	for kd in keyboard._key_data:
		if kd["key"] == key_code and kd["btn"].visible:
			return kd
	return {}

func _press(key_code: int, other_hand := false) -> void:
	var kd := _kd(key_code)
	assert(not kd.is_empty(), "key %d is not shown" % key_code)
	var at: Vector2 = kd["btn"].position + kd["btn"].size / 2.0
	if other_hand:
		keyboard.handle_secondary_key(at, true)
		keyboard.handle_secondary_key(at, false)
	else:
		keyboard.handle_pointer(at, true, false, owner.right_hand)
		keyboard.handle_pointer(at, false, true, owner.right_hand)

func _sent() -> Array:
	var keys := owner.stream_backend.keys.duplicate()
	owner.stream_backend.keys.clear()
	return keys

# What is shown on the Win panel: inside it, nothing over anything else, and
# every label inside its key.
func _check_layout() -> void:
	var rects: Array[Rect2] = []
	if keyboard._macro_text.visible:
		rects.append(Rect2(keyboard._macro_text.position, keyboard._macro_text.size))
	for kd in keyboard._key_data:
		var btn: Button = kd["btn"]
		if kd.get("panel", -1) != VirtualKeyboard.PANEL_WIN or not btn.visible:
			continue
		var rect := Rect2(btn.position, btn.size)
		assert(keyboard._side_area().grow(0.5).encloses(rect), "%s: outside" % btn.text)
		for other in rects:
			assert(not rect.grow(-1.0).intersects(other), "%s: over another" % btn.text)
		rects.append(rect)
		var size := btn.get_theme_font("font").get_multiline_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, btn.get_theme_font_size("font_size"))
		assert(size.x <= btn.size.x - 8.0 and size.y <= btn.size.y - 4.0, "%s: does not fit (%s in %s)" % [btn.text, size, btn.size])

func _menu_texts(node: Node, texts: Array = []) -> Array:
	if (node is Label or node is Button) and node.text != "":
		texts.append(node.text)
	for child in node.get_children():
		_menu_texts(child, texts)
	return texts

func _text_fits() -> void:
	var label := keyboard._macro_text
	assert(label.get_line_count() * label.get_line_height() <= label.size.y, "too tall: " + label.text)

func _initialize() -> void:
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CustomMacros.SAVE_PATH))
	CustomMacros.reload()

	# Combinations: held keys in one order, one other key, nothing else.
	assert(CustomMacros.clean_keys([KEY_S, KEY_SHIFT, KEY_CTRL]) == [KEY_CTRL, KEY_SHIFT, KEY_S])
	assert(CustomMacros.clean_keys([KEY_A, KEY_B]) == [KEY_A] and CustomMacros.clean_keys("x").is_empty() and CustomMacros.clean_keys([-5]).is_empty())
	assert(CustomMacros.combo_label([KEY_CTRL, KEY_META, KEY_PERIOD]) == "Ctrl+Win+." and CustomMacros.key_label(KEY_F5) == "F5")
	for row in [VirtualKeyboard.SHORTCUT_CHORDS.keys(), range(VirtualKeyboard.MACRO_NEXT, VirtualKeyboard.MACRO_SHOW_DEFAULT + 1)]:
		for code in row:
			assert(not VirtualKeyboard.is_panel_tab(code) and (code > VirtualKeyboard.MACRO_BASE or code <= VirtualKeyboard.MACRO_BASE - CustomMacros.SLOTS))

	owner = Owner.new()
	root.add_child(owner)
	owner.button_bindings = ButtonBindings.new(owner)
	owner.settings.keyboard_trackpad = true
	owner.settings.keyboard_panel = VirtualKeyboard.PANEL_WIN
	keyboard = VirtualKeyboard.new(owner)
	keyboard.viewport = SubViewport.new()
	keyboard.viewport.size = keyboard.viewport_size
	root.add_child(keyboard.viewport)
	keyboard._kb_root = Control.new()
	keyboard.viewport.add_child(keyboard._kb_root)
	keyboard._has_panels = true
	keyboard._build_keys()
	keyboard._build_trackpad()
	keyboard._build_panels()
	keyboard._side_from_settings()
	keyboard.visible = true
	await process_frame

	# Default is what the panel always had, with the switch above it.
	assert(not _kd(VirtualKeyboard.SHORTCUT_EMOJI).is_empty() and _kd(VirtualKeyboard.MACRO_EDIT).is_empty() and _kd(VirtualKeyboard.MACRO_BASE).is_empty())
	_check_layout()
	_press(VirtualKeyboard.MACRO_SHOW_CUSTOM)
	assert(owner.settings.keyboard_win_custom and owner.state_manager.saves == 1 and _kd(VirtualKeyboard.SHORTCUT_EMOJI).is_empty())
	assert(_kd(VirtualKeyboard.MACRO_EDIT).is_empty(), "nothing to edit yet")
	for slot in CustomMacros.SLOTS:
		assert(_kd(VirtualKeyboard.MACRO_BASE - slot)["btn"].text == "+")
	_check_layout()
	var cfg := ConfigFile.new()
	SettingsPersistence.write_app(cfg, owner.settings)
	var read_back := AppSettings.new()
	SettingsPersistence.read_app(cfg, read_back, true, [])
	assert(read_back.keyboard_win_custom)

	# The menu's Buttons tab says where they are made.
	var menu := Menu.new(owner)
	owner.ui_controller = menu
	menu._bind_box = VBoxContainer.new()
	root.add_child(menu._bind_box)
	menu._bind_show("action", "right", "a", "macros")
	assert(_menu_texts(menu._bind_box).any(func(t): return t.begins_with("None yet.")))

	# Make one. A Shift left down on the PC goes up first, and from then on
	# nothing at all is sent, from either hand.
	_press(KEY_SHIFT)
	_press(KEY_META)
	_sent()
	keyboard._super_latched = true
	keyboard._super_down = true
	_press(VirtualKeyboard.MACRO_BASE)
	var ups := _sent()
	assert(ups.has([KEY_SHIFT, 4]) and ups.has([KEY_META, 4]) and ups.size() == 2, str(ups))
	_check_layout()
	_text_fits()
	_press(VirtualKeyboard.MACRO_NEXT)
	assert(keyboard._macro_step == VirtualKeyboard.MacroStep.KEYS, "no keys, no next")
	_press(KEY_CTRL)
	_press(KEY_META, true)
	_press(KEY_META)
	_press(KEY_A)
	_press(KEY_S, true)
	_press(KEY_SHIFT)
	_press(KEY_CAPSLOCK)
	assert(keyboard._macro_note != "" and not keyboard._caps_on)
	_press(VirtualKeyboard.SHORTCUT_MIC)
	_text_fits()
	assert(keyboard._macro_keys == [KEY_CTRL, KEY_SHIFT, KEY_S], str(keyboard._macro_keys))
	_press(VirtualKeyboard.MACRO_NEXT)
	for code in [KEY_S, KEY_A, KEY_V, KEY_BACKSPACE, KEY_V, KEY_E, KEY_SPACE, KEY_SHIFT, KEY_1]:
		_press(code, code == KEY_A)
	assert(keyboard._macro_name == "Save !", keyboard._macro_name)
	_text_fits()
	_check_layout()
	_press(KEY_ENTER)
	assert(_sent().is_empty(), "keys for a macro went to the PC")
	assert(keyboard._macro_step == VirtualKeyboard.MacroStep.NONE and not keyboard._shift_on)
	assert(_kd(VirtualKeyboard.MACRO_BASE)["btn"].text == "Save !")
	_check_layout()

	# The open menu page has it at once.
	assert(_menu_texts(menu._bind_box).has("Save !") and ButtonBindings.action_tip(CustomMacros.action_of(0)) == "Use this. It presses Ctrl+Shift+S.")
	menu._bind_show("action", "right", "a", "all")
	assert(_menu_texts(menu._bind_box).has("Save !"))

	# It is sent as one combination, let go in reverse; from the other hand too.
	var whole := [[KEY_CTRL, 3], [KEY_SHIFT, 3], [KEY_S, 3], [KEY_S, 4], [KEY_SHIFT, 4], [KEY_CTRL, 4]]
	_press(VirtualKeyboard.MACRO_BASE)
	assert(_sent() == whole)
	_press(VirtualKeyboard.MACRO_BASE, true)
	assert(_sent() == whole)
	# And the keyboard types as it did.
	_press(KEY_A)
	assert(_sent() == [[KEY_A, 3], [KEY_A, 4]])

	# The file holds it, and a controller button can do it: held while held.
	CustomMacros.reload()
	var job := CustomMacros.action_of(0)
	assert(CustomMacros.at(0)["name"] == "Save !" and ButtonBindings.is_action(job) and not ButtonBindings.is_action("macro:99"))
	var bb := owner.button_bindings
	assert(ButtonBindings.category_rows("macros") == [[job]] and ButtonBindings.category_rows("all").back() == [job])
	bb.set_binding("a", job)
	bb.set_chord_binding("b", job)
	assert(bb.label_for("a") == "Save !" and ButtonBindings.new(owner).bindings["a"] == job, "kept over a restart")
	bb.save_profile("Mine")
	menu._bind_show("hand", "right")
	bb._apply(job, true)
	assert(_sent() == whole.slice(0, 3))
	bb._apply(job, false)
	assert(_sent() == whole.slice(3))

	# Changing it while its button is down lets the old keys go, and the
	# button follows. No name typed: named after its keys.
	bb._down["a"] = true
	bb._down_action["a"] = job
	_press(VirtualKeyboard.MACRO_EDIT)
	_press(VirtualKeyboard.MACRO_BASE)
	_check_layout()
	_press(VirtualKeyboard.MACRO_CLEAR)
	for code in [KEY_CTRL, KEY_SHIFT, KEY_ESCAPE]:
		_press(code)
	assert(keyboard._macro_text.text.contains("Task Manager"))
	_text_fits()
	_press(VirtualKeyboard.MACRO_NEXT)
	_press(VirtualKeyboard.MACRO_CLEAR)
	_press(VirtualKeyboard.MACRO_NEXT)
	assert(_sent() == whole.slice(3), "the button's old keys stayed down")
	assert(CustomMacros.action_of(0) == job and bb.label_for("a") == "Ctrl+Shift+Esc" and not keyboard._macro_edit)
	_check_layout()

	assert(_menu_texts(menu._bind_box).has("Ctrl+Shift+Esc"), "the menu still shows the old name")

	# Cancel, a tab, and closing the keyboard all leave things as they were.
	for way in ["cancel", "tab", "hide"]:
		_press(VirtualKeyboard.MACRO_BASE - 1)
		_press(KEY_X)
		match way:
			"cancel": _press(VirtualKeyboard.MACRO_CANCEL)
			"tab":
				_press(VirtualKeyboard.PANEL_TAB_BASE - 1)
				assert(keyboard._panel == 1)
				_press(VirtualKeyboard.PANEL_TAB_BASE - VirtualKeyboard.PANEL_WIN)
			"hide": keyboard._stop_macro()
		assert(CustomMacros.at(1).is_empty() and keyboard._macro_step == VirtualKeyboard.MacroStep.NONE and not _kd(VirtualKeyboard.MACRO_BASE - 1).is_empty(), way)
	assert(_sent().is_empty())
	var source := FileAccess.get_file_as_string("res://src/virtual_keyboard.gd")
	assert(source.contains("func _on_hide():\n\t_stop_macro()"))

	# Copy as a macro goes through clipboard sharing, as the Copy key does.
	owner.clipboard_sharing = Sharing.new()
	_press(VirtualKeyboard.MACRO_BASE - 1)
	_press(VirtualKeyboard.SHORTCUT_COPY)
	_press(VirtualKeyboard.MACRO_NEXT)
	_press(VirtualKeyboard.MACRO_NEXT)
	_press(VirtualKeyboard.MACRO_BASE - 1)
	assert(owner.clipboard_sharing.asked == ["copy"] and _sent() == [[KEY_CTRL, 3], [KEY_C, 3], [KEY_C, 4], [KEY_CTRL, 4]])

	# Delete asks twice; the buttons and profiles that used it fall back, and
	# a macro made later in its place is not taken for it.
	_press(VirtualKeyboard.MACRO_EDIT)
	_press(VirtualKeyboard.MACRO_BASE)
	_press(VirtualKeyboard.MACRO_DELETE)
	assert(not CustomMacros.at(0).is_empty() and _kd(VirtualKeyboard.MACRO_DELETE)["btn"].text == "A button uses it. Delete?")
	_check_layout()
	_press(VirtualKeyboard.MACRO_DELETE)
	assert(CustomMacros.at(0).is_empty() and bb.bindings["a"] == ButtonBindings.CONTROLS["a"][3] and bb.chord_bindings.is_empty())
	assert(CustomMacros.store(0, "Other", [KEY_F5]) and CustomMacros.action_of(0) != job)
	bb.load_profile("Mine")
	assert(bb.bindings["a"] == ButtonBindings.CONTROLS["a"][3] and bb.chord_bindings.is_empty())
	_press(VirtualKeyboard.MACRO_EDIT)
	_press(VirtualKeyboard.MACRO_BASE)
	_press(VirtualKeyboard.MACRO_DELETE)
	assert(_kd(VirtualKeyboard.MACRO_DELETE)["btn"].text == "Press again to delete")
	_press(VirtualKeyboard.MACRO_DELETE)
	CustomMacros.reload()
	CustomMacros.store(0, "Again", [KEY_F6])
	assert(CustomMacros.at(0)["id"] == 4, "an id was used twice")

	# Every name and combination fits its key.
	for text in ["WWWWWWWWWWWWWWWWWWWW", "Paste as plain text", "Ctrl+Shift+Alt+Win+PgDn", "Ctrl+Shift+Alt+Win+QuoteLeft", "MMMM WWWWWWWWWWWWWWW"]:
		CustomMacros._macros[2] = {"id": 50, "name": text, "keys": [KEY_F1]}
		keyboard._apply_panel()
		_check_layout()
	keyboard._macro_step = VirtualKeyboard.MacroStep.NAME
	keyboard._macro_name = "WWWWWWWWWWWWWWWWWWWW"
	keyboard._macro_keys = [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META, KEY_PAGEDOWN]
	keyboard._apply_panel()
	_text_fits()

	# The log has no names and no keys.
	for line in owner.logged:
		for word in ["Save !", "Ctrl", "Other", "Again"]:
			assert(not line.contains(word), line)

	for node in [menu._bind_box, keyboard.viewport, keyboard, owner]:
		node.free()
	print("All custom macro tests passed")
	quit()
