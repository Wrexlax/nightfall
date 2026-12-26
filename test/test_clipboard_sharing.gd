extends SceneTree
# Clipboard sharing (ClipboardSharing): copy and paste between the headset
# and the PC during a stream, and clipboard text never reaching a log, the
# status line or saved settings.

const SECRET := "hunter2-clipboard-secret"

class FakeBackend extends RefCounted:
	var host_text := ""
	var calls: Array = []
	var fail := false
	func request_clipboard(host_id: int, write: bool, text: String, callback: Callable) -> void:
		calls.append([host_id, write])
		if fail:
			callback.call({"ok": false, "status": 401})
			return
		if write: host_text = text
		callback.call({"ok": true, "status": 200, "text": host_text})

class FakeUI extends RefCounted:
	var statuses: Array = []
	func set_status(text: String) -> void: statuses.append(text)

class FakeSettings extends RefCounted:
	var clipboard_sharing := true

class FakeMain extends Node3D:
	var settings := FakeSettings.new()
	var current_host_id := 7
	var is_streaming := true
	var stream_backend := FakeBackend.new()
	var ui_controller := FakeUI.new()
	var logged: Array = []
	func _log(msg: String) -> void: logged.append(msg)

func _initialize() -> void:
	var owner := FakeMain.new()
	root.add_child(owner)
	var sharing := ClipboardSharing.new(owner)
	var local := {"text": ""}
	sharing.read_local = func() -> String: return local.text
	sharing.write_local = func(text: String) -> void: local.text = text
	var pressed: Array = []
	var press := func(name: String) -> void: pressed.append(name)

	# Copy on the PC: the keys go first, then the PC's text lands on the headset.
	owner.stream_backend.host_text = SECRET
	await sharing.perform("copy", press.bind("copy"))
	assert(pressed == ["copy"], str(pressed))
	assert(local.text == SECRET, "the PC's copied text is on the headset's clipboard")
	assert(owner.stream_backend.calls == [[7, false]])
	# Paste of that same text: nothing to send, the PC pastes its own.
	await sharing.perform("paste", press.bind("paste"))
	assert(pressed == ["copy", "paste"] and owner.stream_backend.calls.size() == 1)
	# Text copied in another headset app goes to the PC before the keys.
	local.text = "from the headset " + SECRET
	await sharing.perform("paste", press.bind("paste"))
	assert(owner.stream_backend.host_text == local.text and owner.stream_backend.calls[-1] == [7, true])
	assert(pressed.size() == 3)
	# A failed write never pastes the PC's older clipboard.
	local.text = "newer " + SECRET
	owner.stream_backend.fail = true
	await sharing.perform("paste", press.bind("paste"))
	assert(pressed.size() == 3, "no paste after a failed write")
	assert(owner.ui_controller.statuses.size() == 1 and owner.ui_controller.statuses[0].contains("Share the clipboard with headsets"))
	owner.stream_backend.fail = false
	# Too big: not sent, not pasted.
	local.text = "x".repeat(ClipboardSharing.MAX_BYTES + 1)
	await sharing.perform("paste", press.bind("paste"))
	assert(pressed.size() == 3)
	# Leaving Nightfall puts the PC's clipboard on the headset's;
	# coming back puts a newer headset copy on the PC's.
	owner.stream_backend.host_text = "pc side " + SECRET
	await sharing.perform("pull", Callable())
	assert(local.text == "pc side " + SECRET, "pulled on focus out")
	local.text = "headset side " + SECRET
	await sharing.perform("push", Callable())
	assert(owner.stream_backend.host_text == "headset side " + SECRET, "pushed on focus in")
	var calls_now: int = owner.stream_backend.calls.size()
	await sharing.perform("push", Callable())
	assert(owner.stream_backend.calls.size() == calls_now, "nothing new: no request")
	# A proximity-sensor flicker (focus back within FOCUS_SETTLE_S) syncs nothing.
	var calls263: int = owner.stream_backend.calls.size()
	sharing.on_focus_out()
	await create_timer(0.05).timeout
	sharing.on_focus_in()
	await create_timer(ClipboardSharing.FOCUS_SETTLE_S + 0.2).timeout
	assert(owner.stream_backend.calls.size() == calls263, "a sensor flicker syncs nothing")
	# Really away: the PC's clipboard is read once the settle time has passed.
	sharing.on_focus_out()
	await create_timer(ClipboardSharing.FOCUS_SETTLE_S + 0.3).timeout
	assert(owner.stream_backend.calls.size() == calls263 + 1, "pulled after the settle time")
	sharing.on_focus_in()
	await create_timer(0.1).timeout
	# busctl's work runs on a thread of its own.
	assert(await sharing._in_thread(func() -> int: return 263) == 263)
	assert(FileAccess.get_file_as_string("res://src/clipboard_sharing.gd").contains("await _in_thread(klipper_get)"))
	# Each KDE program's bus first (where Klipper answers), own bus last; looked up on each use.
	var kwin := {"name": "kwin_wayland_wr", "bus": "unix:path=/tmp/a"}
	assert(ClipboardSharing.klipper_buses([kwin, {"name": "plasmashell", "bus": "unix:path=/tmp/p"}, kwin]) == ["--address=unix:path=/tmp/a", "--address=unix:path=/tmp/p", "--user"])
	assert(ClipboardSharing.klipper_buses([]) == ["--user"])
	var code265 := FileAccess.get_file_as_string("res://src/clipboard_sharing.gd")
	assert(not code265.contains("_klipper_bus_time") and not code265.contains("LOOK_AGAIN"), "nothing remembered between uses")
	assert(owner.logged.size() >= 3 and str(owner.logged).contains("[CLIPBOARD]"))
	# Advanced Settings > Clipboard Sharing Off: the keys alone, no request.
	owner.settings.clipboard_sharing = false
	var calls_off: int = owner.stream_backend.calls.size()
	local.text = "off " + SECRET
	await sharing.perform("paste", press.bind("paste"))
	assert(pressed.size() == 4 and owner.stream_backend.calls.size() == calls_off)
	owner.settings.clipboard_sharing = true
	pressed.pop_back()
	# Not streaming: the keys alone, no request.
	owner.is_streaming = false
	var calls_before: int = owner.stream_backend.calls.size()
	await sharing.perform("copy", press.bind("copy"))
	assert(pressed.size() == 4 and owner.stream_backend.calls.size() == calls_before)

	# Klipper's reply from busctl --json=short.
	var k259 := ClipboardSharing.parse_klipper_reply('{"type":"s","data":["a \\"b\\"\\nc"]}')
	assert(k259.ok and k259.text == "a \"b\"\nc")
	assert(not ClipboardSharing.parse_klipper_reply("").ok and not ClipboardSharing.parse_klipper_reply("Call failed").ok)
	# A variable from a /proc environ block.
	var env260 := "A=1".to_utf8_buffer() + PackedByteArray([0]) + "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus".to_utf8_buffer() + PackedByteArray([0]) + "B=2".to_utf8_buffer()
	assert(ClipboardSharing.env_value(env260, "DBUS_SESSION_BUS_ADDRESS") == "unix:path=/run/user/1000/bus" and ClipboardSharing.env_value(env260, "B") == "2" and ClipboardSharing.env_value(env260, "C") == "")
	# Steam's loader complaint before the JSON; /proc files read despite their 0 length.
	assert(ClipboardSharing.parse_klipper_reply("ERROR: ld.so: object 'x.so' from LD_PRELOAD cannot be preloaded\n{\"type\":\"s\",\"data\":[\"hi\"]}").text == "hi")
	assert(OS.get_name() != "Linux" or not ClipboardSharing.read_proc("/proc/self/comm").is_empty())
	# The startup report names displays and tools, never clipboard contents.
	var report := ClipboardSharing.environment_report()
	assert(report.begins_with("headset clipboard: DISPLAY=") and report.contains("; tools ") and not report.contains(SECRET))
	# Clipboard text never reaches a log or the status line.
	for line in owner.logged + owner.ui_controller.statuses:
		assert(not str(line).contains(SECRET), "clipboard text in: %s" % line)
	# The code paths that carry the text don't log at all: the app's sharing
	# code and the stream library's clipboard request.
	var code := FileAccess.get_file_as_string("res://src/clipboard_sharing.gd")
	for word in ["print(", "printerr(", "push_warning(", "push_error(", "print_debug(", "set_setting(", "save_state"]:
		assert(not code.contains(word), "clipboard_sharing.gd uses " + word)
	# Its log lines give sizes only.
	for line in code.split("\n"):
		if line.contains("_note(\"") or line.contains("_log("):
			var rest := line.replace("pc_text.length()", "").replace("mine.length()", "").replace("text.length()", "").replace("local.length()", "").replace("\"[CLIPBOARD] \" + line", "")
			for name in ["pc_text", "mine", "local", " text", "(text"]:
				assert(not rest.contains(name + ")") and not rest.contains("% " + name) and not rest.contains("+ " + name), "a log line carries clipboard text: " + line)
	var native := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/config/computer_manager.cpp")
	var start := native.find("void NightfallComputerManager::request_clipboard(")
	var end := native.find("void NightfallComputerManager::set_cursor_visible(")
	assert(start > 0 and end > start, "request_clipboard found in the stream library")
	var body := native.substr(start, end - start)
	assert(body.contains("/actions/clipboard") and not body.contains("NF_LOG") and not body.contains("printf") and not body.contains("UtilityFunctions::print"))
	# Keyboard Ctrl+C/X/V and the virtual keyboard's Copy/Cut/Paste go through it.
	assert(FileAccess.get_file_as_string("res://src/input_handler.gd").contains("main.clipboard_sharing.perform(CLIPBOARD_KEYS[event.keycode]"))
	assert(FileAccess.get_file_as_string("res://src/virtual_keyboard.gd").contains("sharing.perform(operation, _send_shortcut_raw.bind(shortcut_code))"))
	owner.free()
	print("All clipboard_sharing tests passed")
	quit()
