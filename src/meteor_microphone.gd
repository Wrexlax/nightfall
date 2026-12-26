class_name MeteorMicrophone
extends RefCounted

## Sends the headset's microphone to Nightfall Frame Meteor, which plays it into a
## "Nightfall Microphone" input device on the PC
## (docs/plans/active/meteor-microphone.md). Capture is native AAudio
## (addons/nightfall-stream/src/audio/meteor_mic.cpp); this decides when it
## runs: the Microphone setting is on, a stream goes through a Meteor that
## offers a microphone, the app has RECORD_AUDIO, and it isn't paused. The
## audio is encrypted for the key Meteor publishes in discovery.

const PERMISSION := "android.permission.RECORD_AUDIO"
const RETRY_SEC := 5.0
const LOG_EVERY_SEC := 10.0

var main
var _paused := false
var _running := false
var _host := ""
var _port := 0
var _retry_at := 0.0
var _last_error := ""
var _log_at := 0.0
var _logged_packets := 0
var _peak := 0.0
# Steam Frame: Meteor's address on the second link that the microphone is
# also being sent to ("" for none).
var _second := ""
# The session key Meteor was told about (MeteorClient.register_mic_session),
# or is being told now; "" for none yet.
var _registered := ""
var _register_busy := false
var _register_at := 0
## Steam Frame: the microphone can go silent for minutes while its packets
## keep flowing. After SILENT_CHECK_SEC of pure silence, once a stretch, the
## log says what kind of input the system is recording from and whether it is
## muted. Pure silence is normal between words too (the headset gates its
## microphone), so this is a clue to read with what was noticed in the
## headset, not an alarm. Never the input's name: it can carry the headphones' name or address.
const SILENT_CHECK_SEC := 30.0
const SILENT_DBFS := -90.0
var _silent_since := -1.0
var _silence_checked := false
## The three pactl runs happen on a worker thread, never on the main one (on
## it, each check froze Nightfall for a quarter of a second or more), and the
## line is written when they finish.
var _state_task := -1
var _state_box: Array = []
var _state_secs := 0.0

func _init(owner) -> void:
	main = owner

static func is_supported() -> bool:
	# Android (Quest) and Linux (Steam Frame, captured with miniaudio).
	return OS.get_name() == "Android" or OS.get_name() == "Linux"

static func has_permission() -> bool:
	# Only Android asks for a runtime permission.
	return OS.get_name() != "Android" or OS.get_granted_permissions().has(PERMISSION)

## Asks for RECORD_AUDIO when it's missing. Calls done(granted) once the
## user has answered (straight away when it's already granted).
func request_permission(done: Callable) -> void:
	if has_permission():
		done.call(true)
		return
	var tree: SceneTree = main.get_tree()
	var on_result := func(permission: String, granted: bool) -> void:
		if permission == PERMISSION:
			done.call(granted)
	tree.on_request_permissions_result.connect(on_result, CONNECT_ONE_SHOT)
	if OS.request_permission(PERMISSION):
		# Granted without a dialog: no result signal follows.
		if tree.on_request_permissions_result.is_connected(on_result):
			tree.on_request_permissions_result.disconnect(on_result)
		done.call(true)

func is_live() -> bool:
	return _running

## Stops capture while the app is paused (headset asleep, app in the
## background); process() starts it again after resume.
func set_paused(paused: bool) -> void:
	_paused = paused
	if paused and _running:
		_stop("app paused")

func process() -> void:
	if not is_supported():
		return
	_take_input_state()
	var native = _native()
	var offer: Dictionary = main.stream_manager.meteor_mic_info() if main.stream_manager else {}
	var wanted: bool = native != null and main.settings.microphone_enabled and main.is_streaming \
		and not offer.is_empty() and not _paused and has_permission()
	if not wanted:
		if _running:
			_stop("stream ended" if not main.is_streaming else "microphone turned off")
		_last_error = ""
		return
	var host: String = main.stream_manager.meteor_address()
	var port := int(offer["port"])
	if _running and (host != _host or port != _port):
		_stop("Meteor moved")
	var now := Time.get_ticks_msec() / 1000.0
	if not _running:
		if now < _retry_at:
			return
		var err: String = native.start_meteor_mic(host, port, String(offer["key"]), bool(offer.get("opus", false)))
		if err.is_empty():
			_running = true
			_second = ""
			_host = host
			_port = port
			_log_at = now
			_logged_packets = 0
			_peak = 0.0
			_last_error = ""
			main._log("[METEOR-MIC] Sending the microphone to %s:%d as %s" % [host, port, "Opus" if offer.get("opus", false) else "PCM"])
			main.ui_controller.show_temporary_status("Microphone on", 2.0)
		else:
			_retry_at = now + RETRY_SEC
			if err != _last_error:
				_last_error = err
				main._log("[METEOR-MIC] Can't start: %s" % err)
				main.ui_controller.show_temporary_status("Microphone unavailable", 2.0)
		return
	var status: Dictionary = native.get_meteor_mic_status()
	if not status.get("running", false):
		main._log("[METEOR-MIC] Capture stopped: %s" % status.get("error", "unknown"))
		_running = false
		_retry_at = now + RETRY_SEC
		return
	_peak = maxf(_peak, float(status.get("level", 0.0)))
	var session: String = status.get("session", "")
	if MeteorClient.mic_wants_register(offer) and not session.is_empty() and session != _registered and not _register_busy \
			and Time.get_ticks_msec() >= _register_at:
		_register(session)
	# Steam Frame: over the second link as well, while there is one and
	# Stream Connection isn't "Wi-Fi only" (main.side_channel_second_address()).
	var second: String = main.side_channel_second_address() if main.has_method("side_channel_second_address") else ""
	if second != _second and native.has_method("set_meteor_mic_second"):
		var problem: String = native.set_meteor_mic_second(second)
		_second = second
		if not problem.is_empty():
			main._log("[METEOR-MIC] Not over the second link: %s" % problem)
		else:
			main._log("[METEOR-MIC] %s" % ("Also over the second link" if not second.is_empty() else "Over the stream's own link only"))
	if now - _log_at >= LOG_EVERY_SEC:
		var packets := int(status.get("packets", 0))
		var peak_db := linear_to_db(maxf(_peak, 0.00001))
		main._log("[METEOR-MIC] %.0f packets/s, peak %.0f dBFS" % [
			(packets - _logged_packets) / (now - _log_at), peak_db])
		if peak_db > SILENT_DBFS:
			_silent_since = -1.0
			_silence_checked = false
		elif _silent_since < 0.0:
			_silent_since = _log_at
		if _silent_since >= 0.0 and not _silence_checked and now - _silent_since >= SILENT_CHECK_SEC and OS.get_name() == "Linux":
			_silence_checked = true
			_ask_input_state(now - _silent_since)
		_log_at = now
		_logged_packets = packets
		_peak = 0.0

func _ask_input_state(seconds: float) -> void:
	if _state_task >= 0:
		return
	_state_secs = seconds
	_state_box = []
	_state_task = WorkerThreadPool.add_task(_collect_input_state.bind(_state_box))

static func _collect_input_state(into: Array) -> void:
	into.append(input_state())

## Writes the silence line once the worker has read the input (never waits for it).
func _take_input_state() -> void:
	if _state_task < 0 or not WorkerThreadPool.is_task_completed(_state_task):
		return
	WorkerThreadPool.wait_for_task_completion(_state_task)
	_state_task = -1
	main._log("[METEOR-MIC] silent for %.0f s: %s" % [_state_secs, _state_box[0] if not _state_box.is_empty() else "the system's input can't be read"])

## Tells Meteor this session's key; tried again on the next check if it
## didn't take (Meteor plays the session by the older rule until then).
func _register(session: String) -> void:
	_register_busy = true
	var ok: bool = await main.stream_manager.register_meteor_mic(session)
	_register_busy = false
	if ok:
		_registered = session
		main._log("[METEOR-MIC] Meteor knows this microphone session")
		return
	_register_at = Time.get_ticks_msec() + 5000
	if _registered != "failed:" + session:
		_registered = "failed:" + session
		main._log("[METEOR-MIC] Couldn't tell Meteor this microphone session; trying again")

## Waits for a reading still under way (at most a few seconds: pactl has a 2 s limit).
func finish() -> void:
	if _state_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_state_task)
		_state_task = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _state_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_state_task)

## The system's recording input, for the log: its kind, muted or not, volume.
static func input_state() -> String:
	var name := _pactl(["get-default-source"])
	if name.is_empty():
		return "the system's input can't be read"
	var kind := "Bluetooth" if name.contains("bluez") else ("built-in" if name.begins_with("alsa_input") else ("monitor" if name.ends_with(".monitor") else "other"))
	var mute := _pactl(["get-source-mute", "@DEFAULT_SOURCE@"])
	var volume := _pactl(["get-source-volume", "@DEFAULT_SOURCE@"])
	var pct := RegEx.create_from_string("(\\d+)%").search(volume)
	return "input %s, %s, volume %s" % [kind, "muted" if mute.contains("yes") else ("not muted" if mute.contains("no") else "mute unknown"), (pct.get_string(1) + "%") if pct else "unknown"]

static func _pactl(arguments: Array) -> String:
	var output := []
	var code := OS.execute("/usr/bin/env", ["-u", "LD_LIBRARY_PATH", "-u", "LD_PRELOAD", "timeout", "2", "pactl"] + arguments, output)
	return String(output[0]).strip_edges() if code == 0 and not output.is_empty() else ""

func _stop(reason: String) -> void:
	var native = _native()
	if native:
		native.stop_meteor_mic()
	_running = false
	_second = ""
	main._log("[METEOR-MIC] Stopped (%s)" % reason)

func _native():
	var backend = main.stream_backend
	if backend and backend._v2 and backend._v2.has_method("start_meteor_mic"):
		return backend._v2
	return null
