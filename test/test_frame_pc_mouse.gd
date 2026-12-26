extends SceneTree

## The PC's cursor while someone moves the PC's own mouse (PcMouseWatch).

class Backend extends Node:
	var asked: Array[bool] = []
	var works := true
	func set_cursor_visible(_host: int, visible: bool, done: Callable) -> void:
		asked.append(visible)
		done.call({"status": "success" if works else "error"})

class Main extends Node3D:
	var settings := AppSettings.new()
	var is_streaming := true
	var stream_backend := Backend.new()
	var current_host_id := 1
	func _log(_line: String) -> void: pass

func _init() -> void:
	assert(PcMouseWatch.wanted_for(true, true, true))
	assert(not PcMouseWatch.wanted_for(false, true, true) and not PcMouseWatch.wanted_for(true, false, true))
	assert(not PcMouseWatch.wanted_for(true, true, false) and not PcMouseWatch.wanted_for(true, true, true, 2000))
	assert(StreamManager.tells_mouse({"fixes": ["cursor-shape", "mouse-moves"]}, "192.0.2.1"))
	assert(not StreamManager.tells_mouse({"fixes": ["cursor-shape"]}, "192.0.2.1") and not StreamManager.tells_mouse({}, "192.0.2.1"))
	assert(MeteorClient.parse_mouse_answer('{"moving": true}') == 1 and MeteorClient.parse_mouse_answer('{"moving": false}') == 0)
	for wrong in ["", "[]", "{}", '{"moving": 1}', '{"cursor": "arrow"}']:
		assert(MeteorClient.parse_mouse_answer(wrong) == -1, wrong)
	assert(MeteorClient.mouse_moves_url("192.0.2.1", 47984, true).ends_with("/meteor/mouse?seen=1"))

	var main := Main.new()
	var sc := SettingsController.new(main)
	main.settings.cursor_mode = AppSettings.CURSOR_MODE_POINTER
	main.settings.frame_hide_pc_cursor = true
	sc._cursor_hidden_by = "request"
	var asked := main.stream_backend.asked
	sc.pc_mouse_moves(false)
	assert(asked.is_empty())
	sc.pc_mouse_moves(true)
	sc.pc_mouse_moves(true)
	assert(asked.size() == 1 and asked[0] and main.settings.frame_hide_pc_cursor, "shown once, the choice kept")
	sc.pc_mouse_moves(false)
	assert(asked.size() == 2 and not asked[1])
	# A host that didn't take it is asked again at the next answer.
	main.stream_backend.works = false
	sc.pc_mouse_moves(true)
	assert(not sc._shown_for_mouse)
	main.stream_backend.works = true
	sc.pc_mouse_moves(true)
	assert(sc._shown_for_mouse)
	# Hide PC Cursor turned Off while it shows: it stays shown.
	main.settings.frame_hide_pc_cursor = false
	asked.clear()
	sc.pc_mouse_moves(false)
	assert(asked.is_empty() and not sc._shown_for_mouse)
	# Hidden with the shortcut: left alone.
	main.settings.frame_hide_pc_cursor = true
	sc._cursor_hidden_by = "shortcut"
	sc.pc_mouse_moves(true)
	assert(asked.is_empty())
	main.stream_backend.free()
	main.free()
	print("All PC mouse tests passed")
	quit()
