class_name FrameGpuUse
extends RefCounted

## Where the graphics chip's time goes, a line a minute while a stream
## runs ([GPU-USE]). The power monitor says how much the graphics chip draws,
## not who asks it to work. Two parts:
##
## 1. Per program, from the graphics driver itself. Linux's DRM drivers (the
##    Frame's is msm) write, for every program that has the graphics chip
##    open, how long the chip has worked for it in total ("drm-engine-gpu:
##    N ns" in /proc/<pid>/fdinfo/<fd>; the Frame offers these lines). Two readings a minute apart give each program's
##    share of the chip: Nightfall, SteamVR's compositor (which combines the
##    layers Nightfall hands it), the desktop, and so on. A program this one
##    may not look into (another user's, or one started with extra rights)
##    is left out; SteamVR's compositor is named when that happens.
## 2. Nightfall's own pictures, timed by Godot: the eye pictures and each
##    picture redrawn every frame (main.gd asks once a second on the drawing
##    thread, where the timing can be read without holding it up).
##
## Read on a worker thread: /proc can be slow, and the drawing thread must
## never wait for it (see FramePowerWatch).

const PROC := "/proc"

## {"id": client id, "ns": the chip's time for that client} from one fdinfo
## file's text, or {} when it isn't a graphics-chip client with that counter.
static func parse_fdinfo(text: String) -> Dictionary:
	var drm := false
	var id := ""
	var ns := -1
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("drm-driver:"):
			drm = true
		elif line.begins_with("drm-client-id:"):
			id = line.get_slice(":", 1).strip_edges()
		elif line.begins_with("drm-engine-gpu:"):
			var value := line.get_slice(":", 1).strip_edges().get_slice(" ", 0)
			if value.is_valid_int():
				ns = value.to_int()
	if not drm or id == "" or ns < 0:
		return {}
	return {"id": id, "ns": ns}

## One reading of every graphics-chip client this process can see:
## {"clients": {client id: [program, ns]}, "unseen": [programs with the chip
## that couldn't be looked into, only SteamVR's for now]}.
static func scan(proc: String = PROC) -> Dictionary:
	var clients := {}
	var unseen: Array[String] = []
	var dir := DirAccess.open(proc)
	if dir == null:
		return {"clients": clients, "unseen": unseen}
	for pid in dir.get_directories():
		if not pid.is_valid_int():
			continue
		var base := proc.path_join(pid)
		var program := FrameNetworkWatch.file_text(base.path_join("comm")).strip_edges()
		var fds := DirAccess.open(base.path_join("fd"))
		if fds == null:
			if program.contains("vrcompositor") and not unseen.has(program):
				unseen.append(program)
			continue
		fds.include_hidden = true
		for fd in fds.get_files():
			if fds.is_link(fd) and not fds.read_link(fd).begins_with("/dev/dri/"):
				continue
			var c := parse_fdinfo(FrameNetworkWatch.file_text(base.path_join("fdinfo").path_join(fd)))
			if c.is_empty():
				continue
			# The same client can be open more than once (a copied handle):
			# its counter is the client's, so it is counted once.
			clients[c["id"]] = [program, int(c["ns"])]
	return {"clients": clients, "unseen": unseen}

## {program: percent of the chip's time} between two scans `seconds` apart.
## A client that is new in `now` counts from zero only if it is also new to
## the system (unknown before): it may have started inside the minute, so its
## whole counter would overstate it; it is left for the next line instead.
static func shares(before: Dictionary, now: Dictionary, seconds: float) -> Dictionary:
	var out := {}
	if seconds <= 0.0:
		return out
	for id in now:
		if not before.has(id):
			continue
		var used := int(now[id][1]) - int(before[id][1])
		if used <= 0:
			continue
		var program: String = now[id][0]
		out[program] = float(out.get(program, 0.0)) + 100.0 * float(used) / (seconds * 1.0e9)
	return out

## "Nightfall 31%, vrcompositor 24%, gamescope-wl 4% (together 59%)".
static func describe_shares(by_program: Dictionary) -> String:
	if by_program.is_empty():
		return "no program's use could be read"
	var names: Array = by_program.keys()
	names.sort_custom(func(a, b): return float(by_program[a]) > float(by_program[b]))
	var parts: Array[String] = []
	var total := 0.0
	for n in names:
		total += float(by_program[n])
		if float(by_program[n]) >= 0.5:
			parts.append("%s %.0f%%" % [n, by_program[n]])
	if parts.is_empty():
		parts.append("each under 1%")
	return "%s (together %.0f%%)" % [", ".join(parts), total]

## "eye pictures 4.1, ControllerPicture_0_0 0.6 ..." from {name: [sum, count]}.
static func describe_pictures(sums: Dictionary) -> String:
	var avg := {}
	for n in sums:
		if int(sums[n][1]) > 0:
			avg[n] = float(sums[n][0]) / int(sums[n][1])
	if avg.is_empty():
		return ""
	var names: Array = avg.keys()
	names.sort_custom(func(a, b): return float(avg[a]) > float(avg[b]))
	var parts: Array[String] = []
	var total := 0.0
	for n in names:
		total += float(avg[n])
		parts.append("%s %.2f" % [n, avg[n]])
	return "%s (together %.1f ms)" % [", ".join(parts), total]

# --- a scan a minute, on a worker -----------------------------------------

var _before := {}
var _before_at := -1.0
var _task := -1
var _pending := {}
var _last_line := ""

## Once a minute: collects the scan that ran since the last call and starts
## the next. Returns the program part of the line ("" the first time).
func minute() -> String:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return _last_line
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var scan_now: Dictionary = _pending
		_pending = {}
		var now: Dictionary = scan_now.get("clients", {})
		var at: float = float(scan_now.get("at", 0.0))
		if _before_at >= 0.0:
			_last_line = describe_shares(shares(_before, now, at - _before_at))
			var unseen: Array = scan_now.get("unseen", [])
			if not unseen.is_empty():
				_last_line += "; not readable here: %s" % ", ".join(unseen)
		_before = now
		_before_at = at
	_task = WorkerThreadPool.add_task(_collect, false, "Graphics chip use")
	return _last_line

func _collect() -> void:
	var s := scan()
	s["at"] = Time.get_ticks_usec() / 1.0e6
	_pending = s

func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
