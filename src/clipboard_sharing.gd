class_name ClipboardSharing
extends RefCounted
# Copy and paste between the headset and the PC during a desktop stream
# (ported from upstream Nightfall's clipboard sharing, 69283512). It uses the
# host's own paired clipboard API (/actions/clipboard), which works only
# while this headset is streaming and only if the host allows it (Meteor's
# tray: "Share the clipboard with headsets").
#
# - Copy/Cut: the keys go to the PC, then the PC's copied text is put on the
#   headset's clipboard, for pasting in other headset apps.
# - Paste: text copied in another headset app since then is put on the PC's
#   clipboard first, then the keys go to the PC. Otherwise the PC pastes its
#   own clipboard.
#
# Also when Nightfall's window gains or loses focus (switching
# between the PC's desktop and other headset apps): on leaving, the PC's
# clipboard is put on the headset's; on coming back, text copied meanwhile
# in another headset app is put on the PC's. No polling. Clipboard text is
# never logged, shown or saved; the log has [CLIPBOARD] lines with sizes
# only (test_clipboard_sharing.gd checks it).

const MAX_BYTES := 65536

var main: Node3D
var _busy := false
var _queue: Array = []
var _epoch := 0
# What came from the PC last, so a later local copy can be told apart.
var _last_remote := ""
# Replaceable for tests: read and write the headset's own clipboard.
# SteamVR's desktop on the Frame is a nested KDE session ("KDE Wayland
# Compositor"), whose clipboard is Klipper's, not Nightfall's own X display's
# (DISPLAY=:1 under gamescope, no clipboard tools). So the
# headset's clipboard is Klipper's when it answers over D-Bus, and Nightfall's
# X clipboard is kept the same for its own fields.
# busctl runs on a thread of its own (await read_local.call()): run
# on the main thread, its 2-4 calls per focus change held Nightfall's frame
# for 105-147 ms at every proximity-sensor flicker.
var read_local: Callable = func() -> String:
	var k: Dictionary = await _in_thread(klipper_get)
	return str(k.text) if k.ok else DisplayServer.clipboard_get()
var write_local: Callable = func(text: String) -> void:
	DisplayServer.clipboard_set(text)
	await _in_thread(klipper_set.bind(text))

## A focus change counts only once it has lasted this long. The
## headset's proximity sensor flickers "not worn" for 20-80 ms, which SteamVR
## passes on as Nightfall losing focus; leaving for another app to copy
## something takes far longer.
const FOCUS_SETTLE_S := 1.0
var _focus_serial := 0
var _away := false

const KLIPPER_CALL := ["--json=short", "--timeout=1", "--", "call", "org.kde.klipper", "/klipper", "org.kde.klipper.klipper"]
## Programs of the SteamVR desktop's KDE session, whose D-Bus it may use.
const KDE_PROGRAMS := ["kwin_wayland", "kwin_wayland_wr", "kwin_x11", "startplasma-way", "plasmashell", "klipper", "kded6", "kded5", "krunner", "dolphin", "konsole"]
static var _busctl := ""
## What the last Klipper lookup found ("" none yet), for the log only:
## it notes changes (reachable / not), not every leave and return.
static var _klipper_seen := ""

static func _busctl_path() -> String:
	if _busctl.is_empty():
		_busctl = "-"
		for dir in ["/usr/bin", "/bin"] + Array(OS.get_environment("PATH").split(":", false)):
			if FileAccess.file_exists(str(dir).path_join("busctl")):
				_busctl = str(dir).path_join("busctl")
				break
	return _busctl

## Klipper's clipboard text from busctl's JSON reply ({"type":"s","data":["..."]}).
static func parse_klipper_reply(reply: String) -> Dictionary:
	# Skip any lines before the JSON (the loader's LD_PRELOAD complaints).
	var json_line := ""
	for line in reply.split("\n", false):
		if line.strip_edges().begins_with("{"):
			json_line = line.strip_edges()
			break
	if json_line.is_empty():
		return {"ok": false, "text": ""}
	var value = JSON.parse_string(json_line)
	if value is Dictionary and value.get("data") is Array and not value.data.is_empty():
		return {"ok": true, "text": str(value.data[0])}
	return {"ok": false, "text": ""}

## One variable from a process's environment block (NUL separated).
static func env_value(block: PackedByteArray, key: String) -> String:
	var text := ""
	var start := 0
	for i in block.size() + 1:
		if i == block.size() or block[i] == 0:
			text = block.slice(start, i).get_string_from_utf8()
			if text.begins_with(key + "="):
				return text.substr(key.length() + 1)
			start = i + 1
	return ""

## A /proc file's bytes. /proc files report a length of 0, so
## get_file_as_string() and get_file_as_bytes() read nothing (no KDE
## programs are found that way); read in pieces until the end instead.
static func read_proc(path: String) -> PackedByteArray:
	var out := PackedByteArray()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return out
	while out.size() < 1 << 20:
		var piece := f.get_buffer(4096)
		if piece.is_empty(): break
		out.append_array(piece)
		if f.eof_reached(): break
	return out

## The KDE programs running for this user: [{name, bus, display, wayland}].
static func kde_processes() -> Array:
	var found: Array = []
	for dir in DirAccess.get_directories_at("/proc"):
		if not dir.is_valid_int(): continue
		var name := read_proc("/proc/%s/comm" % dir).get_string_from_utf8().strip_edges()
		if not KDE_PROGRAMS.has(name): continue
		var block := read_proc("/proc/%s/environ" % dir)
		found.append({"name": name, "bus": env_value(block, "DBUS_SESSION_BUS_ADDRESS"),
			"display": env_value(block, "DISPLAY"), "wayland": env_value(block, "WAYLAND_DISPLAY")})
	return found

## The buses to try: the bus of each running KDE program of the SteamVR
## desktop first (where Klipper answers), Nightfall's own user bus
## last as the fallback.
static func klipper_buses(procs: Array) -> Array[String]:
	var buses: Array[String] = []
	for p in procs:
		if str(p.bus) != "" and not buses.has("--address=" + str(p.bus)): buses.append("--address=" + str(p.bus))
	buses.append("--user")
	return buses

func _klipper_run(bus: String, args: Array, out: Array) -> int:
	# Without Steam's LD_PRELOAD, whose loader complaint came first in
	# busctl's output; stderr is read only for the error message.
	return OS.execute("/usr/bin/env", ["-u", "LD_PRELOAD", _busctl_path(), bus] + KLIPPER_CALL + args, out, true)

## Looks for the bus Klipper answers on, afresh on every use (nothing
## remembered, so a desktop opened, closed or restarted is simply found or
## not the next time): each bus in klipper_buses() until one answers.
## "" when none does. The log notes only changes (reachable / not).
## Returns {bus, text}: the bus that answered and the clipboard text it gave
## (bus "" when none did), so a read needs no second call.
func _find_klipper_bus() -> Dictionary:
	if _busctl_path() == "-" or OS.get_name() != "Linux":
		_klipper_result("busctl not found", 1, "")
		return {"bus": "", "text": ""}
	var tried: Array[String] = []
	for bus in klipper_buses(kde_processes()):
		var out: Array = []
		var code := _klipper_run(bus, ["getClipboardContents"], out)
		var reply := str(out[0]) if out.size() > 0 else ""
		var parsed := parse_klipper_reply(reply)
		if code == 0 and parsed.ok:
			_klipper_result("reachable on " + bus, 0, "")
			return {"bus": bus, "text": parsed.text}
		# busctl's error says why. Only a failed call's output is logged: a
		# successful one could hold clipboard text.
		var why_lines: Array[String] = []
		for line in reply.split("\n", false):
			if not line.contains("ld.so"): why_lines.append(line.strip_edges())
		tried.append("%s (busctl exit %d: %s)" % [bus, code, " ".join(why_lines).left(120) if code != 0 else "unexpected reply"])
	_klipper_result("not reachable; tried " + ", ".join(tried), 1, "")
	return {"bus": "", "text": ""}

func _klipper_result(state: String, code: int, reply: String) -> Dictionary:
	if state != _klipper_seen:
		_klipper_seen = state
		_note("KDE desktop clipboard (Klipper): " + state)
	return {"ok": code == 0, "reply": reply}

## The KDE desktop's clipboard (Klipper), or ok false when it doesn't answer.
func klipper_get() -> Dictionary:
	var found := _find_klipper_bus()
	return {"ok": found.bus != "", "text": found.text}

func klipper_set(text: String) -> bool:
	var found := _find_klipper_bus()
	if found.bus == "": return false
	var out: Array = []
	return _klipper_run(found.bus, ["setClipboardContents", "s", text], out) == 0

func _init(owner: Node3D) -> void:
	main = owner
	(func() -> void: _note(environment_report())).call_deferred()

## Where the headset's clipboard lives, for the log (no clipboard
## text): Nightfall's display, the X and Wayland displays on the headset, and
## which clipboard tools are installed. SteamOS apps may use another display's
## clipboard than Nightfall's own (neither side saw the other).
static func environment_report() -> String:
	var parts: Array[String] = []
	for key in ["DISPLAY", "WAYLAND_DISPLAY", "XDG_SESSION_TYPE", "XDG_CURRENT_DESKTOP", "GAMESCOPE_WAYLAND_DISPLAY"]:
		parts.append("%s=%s" % [key, OS.get_environment(key) if OS.has_environment(key) else "-"])
	var x_displays: Array[String] = []
	for f in DirAccess.get_files_at("/tmp/.X11-unix"):
		x_displays.append(":" + f.trim_prefix("X"))
	parts.append("X displays " + (", ".join(x_displays) if x_displays.size() > 0 else "none"))
	var runtime := OS.get_environment("XDG_RUNTIME_DIR")
	var wayland: Array[String] = []
	if not runtime.is_empty():
		for f in DirAccess.get_files_at(runtime):
			if (f.begins_with("wayland-") or f.begins_with("gamescope-")) and not f.ends_with(".lock"):
				wayland.append(f)
	parts.append("Wayland displays " + (", ".join(wayland) if wayland.size() > 0 else "none"))
	var tools: Array[String] = []
	for tool in ["wl-copy", "wl-paste", "xclip", "xsel", "qdbus", "klipper"]:
		for dir in OS.get_environment("PATH").split(":", false):
			if FileAccess.file_exists(dir.path_join(tool)):
				tools.append(tool)
				break
	parts.append("tools " + (", ".join(tools) if tools.size() > 0 else "none"))
	return "headset clipboard: " + "; ".join(parts)

func _tree() -> SceneTree:
	return main.get_tree() if main.is_inside_tree() else Engine.get_main_loop() as SceneTree

func _context() -> Array:
	return [main.current_host_id, _epoch]

func _same(context: Array) -> bool:
	return main.is_streaming and context == _context()

# The app went to the background, or the stream or PC changed.
func cancel() -> void:
	_epoch += 1
	_queue.clear()

static func fits(text: String) -> bool:
	return text.to_utf8_buffer().size() <= MAX_BYTES

func _request(host_id: int, write: bool, text := "") -> Dictionary:
	var reply := {"done": false, "result": {}}
	main.stream_backend.request_clipboard(host_id, write, text, func(value):
		reply.result = value if value is Dictionary else {}
		reply.done = true)
	var deadline := Time.get_ticks_msec() + 3500
	while not reply.done and Time.get_ticks_msec() < deadline:
		await _tree().process_frame
	return reply.result

func _unavailable() -> void:
	main.ui_controller.set_status("Clipboard sharing unavailable: on the PC, tick \"Share the clipboard with headsets\" in Meteor's tray")

# Advanced Settings > Clipboard Sharing (on by default).
func enabled() -> bool:
	var settings = main.get("settings")
	return settings == null or bool(settings.get("clipboard_sharing"))

func _note(line: String) -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		_note.call_deferred(line)
		return
	if is_instance_valid(main) and main.has_method("_log"): main._log("[CLIPBOARD] " + line)

## Nightfall's window lost focus (another headset app in front): the PC's
## clipboard goes onto the headset's.
func on_focus_out() -> void:
	_focus_serial += 1
	var serial := _focus_serial
	await _tree().create_timer(FOCUS_SETTLE_S).timeout
	if serial != _focus_serial: return # back already: a sensor flicker
	_away = true
	perform("pull", Callable())

## Nightfall's window has focus again: text copied meanwhile in another
## headset app goes onto the PC's clipboard.
func on_focus_in() -> void:
	_focus_serial += 1
	if not _away: return # away too briefly to have copied anything
	_away = false
	perform("push", Callable())

## Runs work (busctl) on a thread of its own and waits for it frame by frame.
func _in_thread(work: Callable) -> Variant:
	var thread := Thread.new()
	if thread.start(work) != OK: return work.call()
	while thread.is_alive():
		await _tree().process_frame
	return thread.wait_to_finish()

# operation: "copy", "cut" or "paste" (send presses the keys on the PC), or
# "pull" / "push" on focus changes (send unused).
func perform(operation: String, send: Callable) -> void:
	if not main.is_streaming or not enabled():
		if send.is_valid(): send.call()
		return
	if _queue.size() >= 8: return
	_queue.append({"operation": operation, "send": send, "context": _context()})
	if _busy: return
	_busy = true
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		if _same(item.context): await _execute(item.operation, item.send, item.context)
	_busy = false

func _execute(operation: String, send: Callable, context: Array) -> void:
	if operation == "pull":
		var response := await _request(context[0], false)
		if not _same(context): return
		if not response.get("ok", false):
			_note("leaving Nightfall: the PC's clipboard couldn't be read (status %d)" % int(response.get("status", 0)))
			return
		var pc_text := str(response.get("text", ""))
		if pc_text.is_empty() or not fits(pc_text) or pc_text == str(await read_local.call()):
			_note("leaving Nightfall: the headset's clipboard already matches the PC's (or the PC's is empty or too big)")
			return
		_last_remote = pc_text
		await write_local.call(pc_text)
		var stuck: bool = str(await read_local.call()) == pc_text
		_note("leaving Nightfall: the PC's clipboard (%d characters) put on the headset's%s" % [pc_text.length(), "" if stuck else ", but it doesn't read back"])
		return
	if operation == "push":
		var mine := str(await read_local.call())
		if mine.is_empty():
			_note("back in Nightfall: the headset's clipboard reads empty here")
			return
		if mine == _last_remote:
			_note("back in Nightfall: nothing new on the headset's clipboard (%d characters, the PC's own)" % mine.length())
			return
		if not fits(mine):
			_note("back in Nightfall: the headset's clipboard is too big to share (%d characters)" % mine.length())
			return
		var response := await _request(context[0], true, mine)
		if not _same(context): return
		if response.get("ok", false):
			_last_remote = mine
			_note("back in Nightfall: the headset's clipboard (%d characters) put on the PC's" % mine.length())
		else:
			_note("back in Nightfall: the PC's clipboard couldn't be set (status %d)" % int(response.get("status", 0)))
		return
	if operation in ["copy", "cut"]:
		send.call()
		await _tree().create_timer(0.15).timeout
		if not _same(context): return
		var response := await _request(context[0], false)
		if not _same(context): return
		if not response.get("ok", false):
			_note("copy: the PC's clipboard couldn't be read (status %d)" % int(response.get("status", 0)))
			_unavailable()
			return
		var text := str(response.get("text", ""))
		if fits(text):
			_last_remote = text
			await write_local.call(text)
			_note("copy: the PC's copied text (%d characters) put on the headset's clipboard" % text.length())
		return
	if operation != "paste": return
	var local := str(await read_local.call())
	if local.is_empty() or local == _last_remote:
		send.call() # Nothing new on the headset: the PC pastes its own.
		return
	if not fits(local):
		main.ui_controller.set_status("Clipboard sharing takes text up to 64 KB")
		return
	var response := await _request(context[0], true, local)
	if not _same(context): return
	if not response.get("ok", false):
		_note("paste: the PC's clipboard couldn't be set (status %d)" % int(response.get("status", 0)))
		_unavailable()
		return # Never paste the PC's older clipboard after a failed write.
	_last_remote = local
	_note("paste: the headset's clipboard (%d characters) put on the PC's first" % local.length())
	send.call()
