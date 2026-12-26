class_name FrameWifiReturn
extends RefCounted

## Steam Frame: brings the headset's Wi-Fi back after it was lost while
## Nightfall is open.
##
## When SteamOS changes to another node of a mesh and the node stops answering
## halfway, NetworkManager takes that for a wrong password: it asks for one,
## and after two minutes it stops connecting by itself. The
## saved password is fine. So NetworkManager is asked to connect to the same
## saved network again, three times at most.
##
## Only when SteamOS has stopped: it waits for a password, or has done nothing
## for a while. Never after somebody disconnected or switched Wi-Fi off, never
## while NetworkManager is connecting, and only to the network a stream used.

const TRY_AT_SECONDS := [3, 15, 45]
const RECHECK_SECONDS := 5
## Without a password question SteamOS usually connects again by itself: it
## gets this long with nothing under way.
const IDLE_SECONDS := 20
## NetworkManager's numbers (nm-dbus-interface.h).
const STATE_UNAVAILABLE := 20
const STATE_ACTIVATED := 100
const STATE_NEED_AUTH := 60
const STATES_IDLE := [30, 120]  # disconnected, failed
const REASON_USER := 39

## Lines for the log, taken by the caller.
var lines := PackedStringArray()
## True once, after the last try failed.
var gave_up := false

var _saved := ""       # which saved network; never logged
var _streamed := false  # a stream ran on it
var _was_up := false
var _down_for := 0
var _next_at := 0
var _idle_since := -1
var _tries := 0
var _stopped := false
var _job := {}

## Once a second. `wifi`: "up", another word without a network, "" without
## such a device. `hold_off`: another part of Nightfall is moving Wi-Fi.
func step(wifi: String, streaming: bool, hold_off := false) -> void:
	if not _job.is_empty():
		if not _job_finished():
			return
		var job := _job
		_job = {}
		_answer(job["kind"], int(job["into"].get("code", -1)), str(job["into"].get("text", "")))
	if wifi.is_empty():
		return
	if wifi == "up":
		if _tries > 0:
			lines.append("Wi-Fi is back after %d s and %d tr%s" % [_down_for, _tries, "y" if _tries == 1 else "ies"])
		if not _was_up and _job.is_empty():
			_start("look", _show_command())
		_was_up = true
		_streamed = _streamed or (streaming and not _saved.is_empty())
		_down_for = 0
		_idle_since = -1
		_tries = 0
		_next_at = TRY_AT_SECONDS[0]
		_stopped = false
		gave_up = false
		return
	_was_up = false
	_down_for += 1
	if not _streamed or _stopped or hold_off or not _job.is_empty() or _down_for < _next_at:
		return
	_start("look", _show_command())

func _answer(kind: String, code: int, text: String) -> void:
	if kind == "try":
		lines.append("asked NetworkManager for the saved network again (try %d of %d): result %d" % [_tries, TRY_AT_SECONDS.size(), code])
		if _tries >= TRY_AT_SECONDS.size():
			_stopped = true
			gave_up = code != 0
		else:
			_next_at = maxi(TRY_AT_SECONDS[_tries], _down_for + 1)
		return
	var said := parse(text)
	if code != 0 or said.is_empty():
		_next_at = _down_for + RECHECK_SECONDS
		return
	var state: int = said["state"]
	if state == STATE_ACTIVATED:
		if said["saved"] != _saved:
			_saved = said["saved"]
			_streamed = false
		return
	if _was_up:
		# It answered while Wi-Fi was still settling: asked again next time round.
		_was_up = false
		return
	if _down_for < _next_at:
		return  # asked just before Wi-Fi was lost
	if said["reason"] == REASON_USER or state <= STATE_UNAVAILABLE:
		_stopped = true
		lines.append("Wi-Fi was %s: not connecting by itself" % ("disconnected by hand" if said["reason"] == REASON_USER else "switched off or can't be used"))
	elif state in STATES_IDLE and _idle_since < 0:
		_idle_since = _down_for
		_next_at = _down_for + RECHECK_SECONDS
	elif state in STATES_IDLE and _down_for - _idle_since < IDLE_SECONDS:
		_next_at = _down_for + RECHECK_SECONDS
	elif state in STATES_IDLE or state == STATE_NEED_AUTH:
		_tries += 1
		lines.append("no Wi-Fi for %d s (NetworkManager state %d, reason %d)" % [_down_for, state, said["reason"]])
		_start("try", ["timeout", "40", "nmcli", "--wait", "30", "connection", "up", "uuid", _saved, "ifname", "wlan0"])
	else:
		_idle_since = -1
		_next_at = _down_for + RECHECK_SECONDS

static func _show_command() -> Array:
	return ["timeout", "5", "nmcli", "-t", "-f", "GENERAL.STATE,GENERAL.REASON,GENERAL.CON-UUID", "device", "show", "wlan0"]

## nmcli's three lines, as { "state", "reason", "saved" }; {} if they aren't there.
static func parse(text: String) -> Dictionary:
	var out := {}
	for line in text.split("\n", false):
		var value := line.get_slice(":", 1).strip_edges()
		if line.begins_with("GENERAL.STATE:"):
			out["state"] = value.to_int() if value.left(1).is_valid_int() else -1
		elif line.begins_with("GENERAL.REASON:"):
			out["reason"] = value.get_slice(" ", 0).to_int()
		elif line.begins_with("GENERAL.CON-UUID:"):
			out["saved"] = value if value.length() == 36 else ""
	return out if out.size() == 3 and out["state"] >= 0 else {}

## Off the main thread: nmcli can take many seconds.
func _start(kind: String, arguments: Array) -> void:
	var into := {}
	_job = {"kind": kind, "into": into, "task": WorkerThreadPool.add_task(_run.bind(arguments, into))}

func _job_finished() -> bool:
	if not WorkerThreadPool.is_task_completed(_job["task"]):
		return false
	WorkerThreadPool.wait_for_task_completion(_job["task"])
	return true

static func _run(arguments: Array, into: Dictionary) -> void:
	var out := []
	into["code"] = OS.execute("/usr/bin/env", ["-u", "LD_LIBRARY_PATH", "-u", "LD_PRELOAD", "LC_ALL=C"] + arguments, out, true)
	into["text"] = str(out[0]) if not out.is_empty() else ""
