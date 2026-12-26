class_name FrameTimeProbe
extends Node

## Where a frame's time goes on the Steam Frame, in more detail than
## main._process's parts. Once a second (log_second) this logs, per
## frame on average and the slowest:
##   scripts   every node's _process, from the first to the last (two
##             marker nodes at the lowest and highest process priority)
##   physics   every node's _physics_process, the same way
##   drawing   RenderingServer's frame_pre_draw to frame_post_draw: the
##             drawing on the main thread, including waits on the graphics
##             chip for earlier frames
##   pictures  the processor time of drawing each SubViewport (the screens'
##             layers, the menu, the keyboard, the bar...), the largest named
## and how many frames the scripts and drawing together took longer than
## one display period.

var main: Node
var _first: Node
var _last: Node
var _pfirst: Node
var _plast: Node

var _scripts_start := 0
var _physics_start := 0
var _draw_start := 0

var _frames := 0
var _scripts_sum := 0
var _scripts_max := 0
var _physics_sum := 0
var _physics_max := 0
var _physics_steps := 0
var _draw_sum := 0
var _draw_max := 0
var _frame_scripts := 0
var _over_budget := 0
var _pictures: Array[SubViewport] = []
var _picture_cpu := {}
var _picture_frames := 0

class _Mark extends Node:
	var on_process: Callable
	var on_physics: Callable
	func _process(_d: float) -> void:
		on_process.call()
	func _physics_process(_d: float) -> void:
		if on_physics.is_valid():
			on_physics.call()

func setup(owner: Node) -> void:
	main = owner
	_first = _mark(-1000000, _scripts_began)
	_last = _mark(1000000, _scripts_ended)
	_pfirst = _mark(-1000000, Callable(), _physics_began)
	_plast = _mark(1000000, Callable(), _physics_ended)
	RenderingServer.frame_pre_draw.connect(_draw_began)
	RenderingServer.frame_post_draw.connect(_draw_ended)
	# Every SubViewport has its render time measured: those there now, and
	# new ones as they are added (no tree walks later, which would show up
	# as a slow frame of their own).
	for v in get_tree().root.find_children("*", "SubViewport", true, false):
		_add_picture(v)
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is SubViewport:
		_add_picture.call_deferred(n)

func _add_picture(v: Node) -> void:
	var sub := v as SubViewport
	if sub == null or not is_instance_valid(sub) or _pictures.has(sub) or main.render_thread_separate:
		return
	RenderingServer.viewport_set_measure_render_time(sub.get_viewport_rid(), true)
	_pictures.append(sub)

func _mark(priority: int, process: Callable, physics: Callable = Callable()) -> Node:
	var m := _Mark.new()
	m.on_process = process if process.is_valid() else func(): pass
	m.on_physics = physics
	m.process_priority = priority
	m.process_physics_priority = priority
	m.set_process(process.is_valid())
	m.set_physics_process(physics.is_valid())
	add_child(m)
	return m

func _scripts_began() -> void:
	_scripts_start = Time.get_ticks_usec()

func _scripts_ended() -> void:
	if _scripts_start == 0:
		return
	var took := Time.get_ticks_usec() - _scripts_start
	_scripts_sum += took
	_scripts_max = maxi(_scripts_max, took)
	_frame_scripts = took
	_sample_pictures()

func _physics_began() -> void:
	_physics_start = Time.get_ticks_usec()

func _physics_ended() -> void:
	if _physics_start == 0:
		return
	var took := Time.get_ticks_usec() - _physics_start
	_physics_sum += took
	_physics_max = maxi(_physics_max, took)
	_physics_steps += 1

func _draw_began() -> void:
	_draw_start = Time.get_ticks_usec()

func _draw_ended() -> void:
	if _draw_start == 0:
		return
	var took := Time.get_ticks_usec() - _draw_start
	_draw_sum += took
	_draw_max = maxi(_draw_max, took)
	_frames += 1
	var period_us := 1000000.0 / maxf(float(main.display_refresh_rate), 1.0)
	# With the separate render thread, drawing runs beside the scripts (and the
	# span above includes waiting for it), so only the scripts count.
	var used := _frame_scripts if main.render_thread_separate else _frame_scripts + took
	if used > period_us:
		_over_budget += 1

func _sample_pictures() -> void:
	if main.render_thread_separate:
		return # asking makes the threads wait for each other (see main)
	for sub in _pictures:
		if is_instance_valid(sub) and sub.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			var cpu := RenderingServer.viewport_get_measured_render_time_cpu(sub.get_viewport_rid())
			if cpu > 0.0:
				_picture_cpu[sub] = float(_picture_cpu.get(sub, 0.0)) + cpu
	_picture_frames += 1

static func _picture_name(sub: SubViewport) -> String:
	var parent := sub.get_parent()
	return "%s/%s" % [parent.name if parent else "", sub.name]

## Called once a second (with the frame-cost line).
func log_second() -> void:
	if _frames == 0:
		return
	var n := float(_frames)
	var pictures_total := 0.0
	var names: Array = _picture_cpu.keys().filter(func(s): return is_instance_valid(s))
	names.sort_custom(func(a, b): return float(_picture_cpu[a]) > float(_picture_cpu[b]))
	var top: Array[String] = []
	for sub in names:
		pictures_total += float(_picture_cpu[sub])
	for sub in names.slice(0, 4):
		top.append("%s %.2f" % [_picture_name(sub), float(_picture_cpu[sub]) / maxf(_picture_frames, 1)])
	main._log("[FRAME-TIME] ms a frame (slowest): scripts %.2f (%.1f), physics %.2f (%.1f) in %d steps, drawing %.2f (%.1f) | pictures' drawing %.2f: %s | %d of %d frames over %.1f ms" % [
		_scripts_sum / n / 1000.0, _scripts_max / 1000.0,
		_physics_sum / n / 1000.0, _physics_max / 1000.0, _physics_steps,
		_draw_sum / n / 1000.0, _draw_max / 1000.0,
		pictures_total / maxf(_picture_frames, 1), ", ".join(top),
		_over_budget, _frames, 1000.0 / maxf(float(main.display_refresh_rate), 1.0)]
		+ (" (drawing on its own thread: drawing includes waiting, pictures not asked)" if main.render_thread_separate else ""))
	_frames = 0
	_scripts_sum = 0
	_scripts_max = 0
	_physics_sum = 0
	_physics_max = 0
	_physics_steps = 0
	_draw_sum = 0
	_draw_max = 0
	_over_budget = 0
	_picture_cpu.clear()
	_picture_frames = 0
	_pictures = _pictures.filter(func(s): return is_instance_valid(s))
