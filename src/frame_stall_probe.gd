class_name FrameStallProbe
extends RefCounted
## Steam Frame: why a launch sometimes stays at half the display rate
## (144 Hz showing ~72 frames a second, every frame shown twice) while
## another launch on the same settings holds 144. Asked once a second
## (main.gd, beside [FRAME-COST]). When Nightfall has drawn under 60% of the
## display rate for 3 seconds in a row it logs [STALL] start, then, for two
## seconds, has Godot time the main 3D view on the graphics chip and the
## drawing thread (that timing makes the two threads wait for each other, so
## it is only switched on while frames are already being lost), and logs
## what it measured; [STALL] end when the rate is back. Also on start: what
## the graphics driver's switch files say (Nightfall's own, and the one
## SteamVR gives every app), the process time and draw counts.

const LOW_SHARE := 0.6
const LOW_SECONDS := 3
const MEASURE_SECONDS := 2

var main_view: RID
var steamvr_switches_path := OS.get_environment("NIGHTFALL_STEAMVR_TU_DEBUG_FILE")
var own_switches_path := OS.get_environment("NIGHTFALL_TU_DEBUG_FILE")

var _last_frames := -1
var _low_run := 0
var stalled := false
var _stall_started_msec := 0
var _measuring_left := 0
var _gpu_sum := 0.0
var _gpu_max := 0.0
var _cpu_sum := 0.0
var _setup_sum := 0.0
var _samples := 0
var _stalls := 0

static func _switches(path: String) -> String:
	if path == "":
		return "(no file)"
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "(unreadable)"
	var text := f.get_as_text().strip_edges().replace("\n", " ")
	f.close()
	return "\"%s\"" % text if text != "" else "(empty: driver chooses)"

## The lines to log for this second (usually none). `frames_drawn` is
## Engine.get_frames_drawn(), `rate` the display rate in Hz.
func second(frames_drawn: int, rate: float) -> PackedStringArray:
	var out := PackedStringArray()
	if _last_frames < 0 or rate <= 0.0:
		_last_frames = frames_drawn
		return out
	var frames := frames_drawn - _last_frames
	_last_frames = frames_drawn
	var low := frames < rate * LOW_SHARE
	if _measuring_left > 0:
		_measuring_left -= 1
		if _measuring_left == 0:
			RenderingServer.viewport_set_measure_render_time(main_view, false)
			if _samples > 0:
				out.append("[STALL] measured over %d frames: main 3D view on the graphics chip %.2f ms (longest %.2f), drawing thread %.2f ms, frame setup %.2f ms (Godot's own timing)" % [
					_samples, _gpu_sum / _samples, _gpu_max, _cpu_sum / _samples, _setup_sum / _samples])
			else:
				out.append("[STALL] measured nothing (Godot returned no timing)")
	if not stalled:
		_low_run = _low_run + 1 if low else 0
		if _low_run >= LOW_SECONDS:
			stalled = true
			_stalls += 1
			_stall_started_msec = Time.get_ticks_msec()
			out.append("[STALL] start #%d: %d frames in the last second at %.0f Hz (%d seconds under %d%%); process %.2f ms, physics %.2f ms, %d draws, %d objects; driver switches: Nightfall's %s, SteamVR's %s; TU_AUTOTUNE_FLAGS=%s" % [
				_stalls, frames, rate, _low_run, int(LOW_SHARE * 100.0),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
				_switches(own_switches_path), _switches(steamvr_switches_path),
				OS.get_environment("TU_AUTOTUNE_FLAGS") if OS.get_environment("TU_AUTOTUNE_FLAGS") != "" else "(none)"])
			if main_view.is_valid():
				_gpu_sum = 0.0
				_gpu_max = 0.0
				_cpu_sum = 0.0
				_setup_sum = 0.0
				_samples = 0
				RenderingServer.viewport_set_measure_render_time(main_view, true)
				_measuring_left = MEASURE_SECONDS + 1
	elif not low:
		stalled = false
		_low_run = 0
		out.append("[STALL] end #%d after %.1f s: %d frames in the last second at %.0f Hz" % [
			_stalls, (Time.get_ticks_msec() - _stall_started_msec) / 1000.0, frames, rate])
	return out

## Every frame while measuring (main.gd _process).
func frame() -> void:
	# The first second after switching on has no timing yet.
	if _measuring_left <= 0 or _measuring_left > MEASURE_SECONDS:
		return
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(main_view)
	if gpu <= 0.0:
		return
	_samples += 1
	_gpu_sum += gpu
	_gpu_max = maxf(_gpu_max, gpu)
	_cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(main_view)
	_setup_sum += RenderingServer.get_frame_setup_time_cpu()

func measuring() -> bool:
	return _measuring_left > 0
