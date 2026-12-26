extends SceneTree
# Steam Frame: the keyboard under SteamVR's dashboard, and Hide Windows in
# Room View (FrameWindowHider).

class FakeKeyboard extends RefCounted:
	var visible := false
	var toggles := 0
	func toggle() -> void:
		visible = not visible
		toggles += 1

class FakeMain extends Node:
	var virtual_keyboard := FakeKeyboard.new()
	var ui_visible := false
	var screens_hidden := false
	func _toggle_ui() -> void: ui_visible = not ui_visible
	func set_screens_hidden(value: bool) -> void: screens_hidden = value
	func _log(_line: String) -> void: pass

const FRAME := 0.0139
var m: FakeMain
var h: FrameWindowHider

func _fresh(keyboard := false, menu := false, screens_hidden := false) -> void:
	if m: m.free()
	m = FakeMain.new()
	m.virtual_keyboard.visible = keyboard
	m.ui_visible = menu
	m.screens_hidden = screens_hidden
	h = FrameWindowHider.new(m)

func _run(seconds: float, away := false, shown := true, room := false, setting := false) -> void:
	for i in maxi(1, int(ceil(seconds / FRAME))):
		h.process(FRAME, away, shown, room, setting)

func _init() -> void:
	# Dashboard: an open keyboard goes and comes back; menu and screens stay.
	_fresh(true, true)
	_run(0.5)
	assert(m.virtual_keyboard.toggles == 0)
	_run(1.0, true)
	assert(not m.virtual_keyboard.visible and m.ui_visible and not m.screens_hidden)
	_run(0.1)
	assert(m.virtual_keyboard.visible and m.virtual_keyboard.toggles == 2)
	# A closed keyboard stays closed; one opened under the dashboard waits for its end.
	_fresh()
	_run(1.0, true)
	_run(0.1)
	assert(m.virtual_keyboard.toggles == 0)
	_run(1.0, true)
	m.virtual_keyboard.toggle()
	_run(0.05, true)
	assert(not m.virtual_keyboard.visible)
	_run(0.1)
	assert(m.virtual_keyboard.visible)
	# Proximity blip: focus gone a few frames, then not shown for half a second, then back: nothing moves.
	_fresh(true)
	_run(0.04, true)
	_run(0.53, true, false)
	_run(0.04, true)
	_run(0.1)
	assert(m.virtual_keyboard.toggles == 0)
	# The headset off for long, dashboard not up: nothing moves either.
	_run(60.0, true, false)
	_run(0.1)
	assert(m.virtual_keyboard.toggles == 0)
	# Taken off with the dashboard up: still away until the focus is back.
	_run(0.5, true)
	_run(5.0, true, false)
	_run(0.5, true)
	assert(not m.virtual_keyboard.visible)
	_run(0.1)
	assert(m.virtual_keyboard.visible)
	# Room view with the setting off: everything stays.
	_fresh(true, true)
	_run(1.0, false, true, true, false)
	assert(m.virtual_keyboard.visible and m.ui_visible and not m.screens_hidden)
	# Switched on during room view: waits for the next room view.
	_run(1.0, false, true, true, true)
	assert(m.virtual_keyboard.visible and m.ui_visible and not m.screens_hidden)
	_run(0.1, false, true, false, true)
	_run(0.02, false, true, true, true)
	assert(not m.virtual_keyboard.visible and not m.ui_visible and m.screens_hidden)
	_run(5.0, false, true, true, true)
	_run(0.02, false, true, false, true)
	assert(m.virtual_keyboard.visible and m.ui_visible and not m.screens_hidden)
	# Only what was open comes back; screens hidden by hand stay hidden.
	_fresh(false, false, true)
	_run(1.0, false, true, true, true)
	_run(0.1, false, true, false, true)
	assert(m.virtual_keyboard.toggles == 0 and not m.ui_visible and m.screens_hidden)
	# Opened by hand during room view: stays open then and afterwards.
	_fresh(true, true)
	_run(0.1, false, true, true, true)
	m._toggle_ui()
	_run(1.0, false, true, true, true)
	assert(m.ui_visible and m.screens_hidden and not m.virtual_keyboard.visible)
	_run(0.1, false, true, false, true)
	assert(m.ui_visible and m.virtual_keyboard.visible and not m.screens_hidden)
	# Opened and closed again by hand during room view: closed afterwards.
	_fresh(true, true)
	_run(0.1, false, true, true, true)
	m._toggle_ui()
	m.virtual_keyboard.toggle()
	_run(0.1, false, true, true, true)
	m._toggle_ui()
	m.virtual_keyboard.toggle()
	_run(0.1, false, true, true, true)
	_run(0.1, false, true, false, true)
	assert(not m.ui_visible and not m.virtual_keyboard.visible and not m.screens_hidden)
	# Setting switched off during room view: the windows come back at once.
	_fresh(true)
	_run(0.1, false, true, true, true)
	_run(0.02, false, true, true, false)
	assert(m.virtual_keyboard.visible and not m.screens_hidden)
	# Dashboard opened during room view: the keyboard stays away until both are over, either order.
	_fresh(true)
	_run(0.1, false, true, true, true)
	_run(1.0, true, true, true, true)
	_run(0.1, false, true, true, true)
	assert(not m.virtual_keyboard.visible and m.screens_hidden)
	_run(1.0, true, true, true, true)
	_run(1.0, true, true, false, true)
	assert(not m.virtual_keyboard.visible and not m.screens_hidden)
	_run(0.1)
	assert(m.virtual_keyboard.visible)
	# Room view reached from the dashboard.
	_fresh(true)
	_run(1.0, true, true, false, true)
	_run(0.1, true, true, true, true)
	_run(1.0, false, true, true, true)
	assert(not m.virtual_keyboard.visible)
	_run(0.1, false, true, false, true)
	assert(m.virtual_keyboard.visible and m.virtual_keyboard.toggles == 2)
	# Off unless chosen, saved, and wired up.
	assert(not AppSettings.new().hide_in_room_view)
	var main_src := FileAccess.get_file_as_string("res://main.gd")
	assert(main_src.contains("_window_hider.process(delta, pointer_away(), _session_watch.shown,"))
	assert(main_src.contains("settings_controller.room_view_on, settings.hide_in_room_view)"))
	assert(FileAccess.get_file_as_string("res://src/settings_persistence.gd").count("\"hide_in_room_view\"") == 2)
	m.free()
	print("All frame_window_hider tests passed")
	quit()
