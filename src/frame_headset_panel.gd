class_name FrameHeadsetPanel
extends RefCounted

## Steam Frame: the thermometer beside the signal bars and the Headset
## page it opens: temperatures, power, how hard the chips work. What it says
## is worked out by FrameHeadset; this reads the figures (plain files under
## /sys and /proc, nothing personal) and draws.
##
## Read on the main thread, so sparingly: the power once a second (three small
## files); the temperatures (about 25 sensors), clock, load and memory once a
## second while the page is open, else every READ_EVERY_CLOSED seconds, which
## keeps the trend and the session's coolest and hottest going.

const TITLE_FONT := 22
const PAGE_FONT := 22
const READ_EVERY_CLOSED := 5
const MAX_SENSORS := 40
## Samples kept for the trend (seconds).
const HISTORY_SECONDS := 200.0
## Time left only after this many seconds unplugged (until then the minute
## still holds plugged-in readings).
const TIME_LEFT_AFTER := 30

var ui
var main
var button: Button
var page: VBoxContainer

var _icon: Control
var _bodies := {}          # "temps", "power", "chips", "session" -> Label
var _second_elapsed := 0.0
var _seconds := 0
var _looked := false
var _gpu_zones: Array[String] = []
var _cpu_zones: Array[String] = []
var _memory_zones: Array[String] = []
var _gpu_slows_c := 0
var _gpu_limit_c := 0       # where the system steps in harder for the graphics chip ("hot" or "critical")
const SLOWED_HOLD_SECONDS := 15.0
var _cpu_slowed_until := -1.0
var _gpu_slowed_until := -1.0
var _slowed_until := -1.0   # the icon stays amber this long after the brakes were last seen on
var _cpu_limit_c := 0
var _memory_limit_c := 0
var _smooth := {}         # "gpu", "cpu", "memory" -> [[seconds, celsius], ...]
var _status := ""
var _on_battery := false
var _clock_path := ""
var _clock_max_mhz := 0
var _battery := ""
var _stat_before := PackedInt64Array()
var _now := {}
var _history: Array = []   # [[seconds, graphics chip's 10-second average], ...]
var _trend_state := 0
var _minute: Array = []    # watts, the last 60 readings
var _session_sum := 0.0
var _session_count := 0
var _ranges := {}          # "gpu", "cpu", "memory", "battery" -> [coolest, hottest] this session
var _shown_hottest := -2.0
# The headset's own heat slowdown ("cooling devices": the processor's
# speed limits, cpufreq-cpu*, and the graphics chip's, devfreq-*gpu*; a state
# above 0 is the system slowing that chip for heat), the fan, the power
# monitor's rails. Learnt from frame-perf-overlay's source (no code taken).
var _cooling_cpu: Array[String] = []
var _cooling_gpu: Array[String] = []
var _fan := ""
var _rails: Array = []
var _rail_recent: Array = []   # [[seconds, {total, cpu, gpu, ai}], ...] for 10 s
var _rail_minute: Array = []   # totals, the last 60
var _was_slowed := false
var _tone_was := FrameHeadset.TONE_NONE  # the icon's colour until now (FrameHeadset.tone())
var _warned := false
var _clear_since := -1.0
## The heat popup comes once a slowdown, and again only after the headset
## has gone this long without one.
const WARN_REARM_SECONDS := 600.0
const WARN_SECONDS := 8.0

func _init(ui_controller, main_node) -> void:
	ui = ui_controller
	main = main_node

## Whether Advanced Settings > Heat Icon shows it (1 Gauge, 2 Number).
func shown() -> bool:
	return _style() != 0

const GAUGE_RADIUS := 13.0
const NUMBER_FONT := 22

func _style() -> int:
	return int(main.settings.frame_heat_icon) if main != null and main.settings != null else 1

func apply_style() -> void:
	if button:
		button.custom_minimum_size = Vector2(60, 36)
	if _icon:
		_icon.queue_redraw()

func build_button() -> Button:
	button = Button.new()
	button.name = "HeadsetButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(60, 36)
	_icon = Control.new()
	_icon.name = "HeatIcon"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.draw.connect(_draw_icon)
	button.add_child(_icon)
	return button

# --- the battery icon (Advanced Settings > Battery Icon) ---------------------

## Advanced Settings > Battery Icon: off, the icon, or Number:
## the charge as a white number inside a coloured battery (was the
## icon with "NN%" beside it). It opens the Headset page like the heat icon.
const BATTERY_ICON_LABELS := ["Off", "Icon", "Number"]
## Number style: the battery's size, and its number's.
const BATTERY_BODY_NUMBER := Vector2(52, 26)
const BATTERY_NUMBER_FONT := 22  # the heat number's size (NUMBER_FONT)
var battery_button: Button
var _battery_icon: Control

func battery_style() -> int:
	return int(main.settings.frame_battery_icon) if main != null and main.settings != null else 0

func build_battery_button() -> Button:
	battery_button = Button.new()
	battery_button.name = "BatteryButton"
	battery_button.focus_mode = Control.FOCUS_NONE
	_battery_icon = Control.new()
	_battery_icon.name = "BatteryIcon"
	_battery_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_battery_icon.draw.connect(_draw_battery)
	battery_button.add_child(_battery_icon)
	apply_battery_style()
	return battery_button

func apply_battery_style() -> void:
	if battery_button == null:
		return
	battery_button.custom_minimum_size = Vector2(84 if battery_style() == 2 else 56, 36)
	_battery_icon.queue_redraw()

## The battery's colour: green when charging, amber at 20% and below, red at
## 10% and below, else the menu's white. The white, amber and red are the
## heat icon's and the signal bars' (StatusPalette), so they match side by side.
static func battery_color(pct: int, charging: bool) -> Color:
	if charging:
		return StatusPalette.GREEN
	if pct >= 0 and pct <= 10:
		return FrameHeadset.TONE_HOT
	if pct >= 0 and pct <= 20:
		return FrameHeadset.TONE_WARM
	return FrameHeadset.TONE_NORMAL

func _draw_battery() -> void:
	var pct: int = int(_now.get("battery_pct", -1))
	var charging: bool = bool(_now.get("charging", false))
	if battery_style() == 2:
		_draw_battery_number(pct, charging)
		return
	var color := battery_color(pct, charging)
	var body := Vector2(30, 16)
	var mid := _battery_icon.size * 0.5
	var left := mid.x - body.x * 0.5 - 1.5
	var top := mid.y - body.y * 0.5
	_battery_icon.draw_rect(Rect2(Vector2(left, top), body), color, false, 2.0, true)
	_battery_icon.draw_rect(Rect2(Vector2(left + body.x + 1, mid.y - 3.5), Vector2(3, 7)), color, true)
	if pct >= 0:
		var inner := (body.x - 5.0) * pct / 100.0
		if inner > 0.5:
			_battery_icon.draw_rect(Rect2(Vector2(left + 2.5, top + 2.5), Vector2(inner, body.y - 5.0)), color, true)
	if charging:
		_draw_bolt(Vector2(left + body.x * 0.5, mid.y), Color(0.08, 0.08, 0.1))

## A lightning bolt about 14 px tall, centred on c.
func _draw_bolt(c: Vector2, color: Color) -> void:
	var bolt := PackedVector2Array([c + Vector2(1.5, -7), c + Vector2(-4, 1), c + Vector2(-0.5, 1), c + Vector2(-1.5, 7), c + Vector2(4, -1), c + Vector2(0.5, -1)])
	_battery_icon.draw_colored_polygon(bolt, color)

## The fill of the Number style: green, amber at 20% and below, red at 10%
## and below (StatusPalette).
static func battery_number_fill(pct: int) -> Color:
	if pct >= 0 and pct <= 10:
		return StatusPalette.RED
	if pct >= 0 and pct <= 20:
		return StatusPalette.AMBER
	return StatusPalette.GREEN

## Number style, like a phone's: the charge as a white number inside the
## battery, which fills to the charge in green (amber, red when low); a
## bolt beside it while charging.
func _draw_battery_number(pct: int, charging: bool) -> void:
	var body := BATTERY_BODY_NUMBER
	var mid := _battery_icon.size * 0.5
	var left := mid.x - (body.x + 4.0 + (12.0 if charging else 0.0)) * 0.5
	var top := mid.y - body.y * 0.5
	var outline := StatusPalette.WHITE
	if pct >= 0:
		var inner := (body.x - 4.0) * pct / 100.0
		if inner > 0.5:
			_battery_icon.draw_rect(Rect2(Vector2(left + 2, top + 2), Vector2(inner, body.y - 4.0)), battery_number_fill(pct), true)
	_battery_icon.draw_rect(Rect2(Vector2(left, top), body), outline, false, 2.0, true)
	_battery_icon.draw_rect(Rect2(Vector2(left + body.x + 1, mid.y - 4), Vector2(3, 8)), outline, true)
	var text := str(pct) if pct >= 0 else "--"
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BATTERY_NUMBER_FONT).x
	var baseline := mid.y + (font.get_ascent(BATTERY_NUMBER_FONT) - font.get_descent(BATTERY_NUMBER_FONT)) * 0.5
	var at := Vector2(left + (body.x - width) * 0.5, baseline)
	# A dark edge keeps the white number readable over the green, amber or red.
	_battery_icon.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, BATTERY_NUMBER_FONT, 2, Color(0.05, 0.05, 0.07, 0.4))
	# The same white as the heat number and the signal bars (was 100%).
	_battery_icon.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, BATTERY_NUMBER_FONT, StatusPalette.WHITE)
	if charging:
		_draw_bolt(Vector2(left + body.x + 13, mid.y), StatusPalette.WHITE)

func build_page() -> VBoxContainer:
	page = VBoxContainer.new()
	page.name = "HeadsetPage"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top = 76
	page.offset_left = 24
	page.offset_right = -24
	page.offset_bottom = -24
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 18)
	page.visible = false
	_bodies.clear()
	# Two columns that each stack on their own, so This Session follows Power
	# instead of waiting for the longer Temperatures (and isn't cut off at the
	# bottom of the menu).
	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation", 28)
	columns.add_child(_column([["Temperatures", "temps"], ["Chips", "chips"]]))
	columns.add_child(_column([["Power", "power"], ["This Session", "session"]]))
	page.add_child(columns)
	return page

func _column(entries: Array) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 18)
	for entry in entries:
		var cell := VBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 2)
		var heading := _label(TITLE_FONT)
		heading.text = Localization.t(entry[0])
		heading.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0, 1.0))
		cell.add_child(heading)
		var body := _label(PAGE_FONT)
		cell.add_child(body)
		_bodies[entry[1]] = body
		column.add_child(cell)
	return column

func _label(font_size: int) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## A gauge whose needle and arc follow
## the nearest chip's room to its limit, or that chip's temperature as a
## number; in the icon's tone either way.
func _draw_icon() -> void:
	var hottest: float = _now.get("hottest_c", -1.0)
	var room: float = _now.get("room_c", 999.0)
	var color := FrameHeadset.tone(hottest, room, _tone_was, bool(_now.get("slowed_shown", false)), float(_now.get("hard_room_c", 999.0)))
	_tone_was = color
	var mid := _icon.size * 0.5
	if _style() == 2:
		var near: float = _now.get("nearest_c", -1.0)
		var text := "%d°" % roundi(near) if near >= 0.0 else "--"
		# The size of the menu's other header text, centred up and down.
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT).x
		var baseline := mid.y + (font.get_ascent(NUMBER_FONT) - font.get_descent(NUMBER_FONT)) * 0.5
		_icon.draw_string(font, Vector2(mid.x - width * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT, color)
		return
	# A dial two thirds of a circle round, as tall as the icons beside it and
	# centred like them.
	var f := FrameHeadset.fill(room)
	var r := GAUGE_RADIUS
	var centre := Vector2(mid.x, mid.y + r * 0.25)
	var from := PI * 5.0 / 6.0
	var sweep := PI * 4.0 / 3.0
	_icon.draw_arc(centre, r, from, from + sweep, 40, StatusPalette.track(color), 3.0, true)
	_icon.draw_arc(centre, r, from, from + sweep * f, 40, color, 3.0, true)
	var a := from + sweep * f
	_icon.draw_line(centre, centre + Vector2(cos(a), sin(a)) * (r - 3.5), color, 2.0, true)
	_icon.draw_circle(centre, 2.4, color)

func set_active(active: bool) -> void:
	if page:
		page.visible = active
	if active:
		if _take_readings():
			_start_reading(true)
		refresh()

## Every frame. Cheap unless a second has passed.
func process(delta: float) -> void:
	if button == null:
		return
	_second_elapsed += delta
	if _second_elapsed < 1.0:
		return
	_second_elapsed = 0.0
	_seconds += 1
	# The files are read on a worker thread: read here, on the drawing thread,
	# the power monitor (on a slow chip bus) would hold up frames.
	# This thread only takes the readings.
	if not _take_readings():
		return   # still reading (the sensors were slow): next second
	var open := page != null and page.visible
	_start_reading(open or _seconds % READ_EVERY_CLOSED == 0 or not _looked)
	if main.ui_visible:
		refresh()

func refresh() -> void:
	var near: float = _now.get("nearest_c", -1.0) + float(_now.get("room_c", 0.0)) * 0.001
	if near != _shown_hottest:
		_shown_hottest = near
		_icon.queue_redraw()
	if page == null or not page.visible:
		return
	var panels := FrameHeadset.sections(_now)
	for key in _bodies:
		var lines: Array = panels[key]
		if key == "power":
			lines = FrameHeadset.padded(lines, FrameHeadset.POWER_LINES)
		_bodies[key].text = "\n".join(lines)

# --- reading (on a worker thread) ---------------------------------------------

var _task := -1
var _pending := {}

## Takes the last reading if it is done; false while it is still going.
func _take_readings() -> bool:
	if _task < 0:
		return true
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var raw := _pending
	_pending = {}
	if not raw.is_empty():
		_apply(raw)
	return true

## Waits for a reading still going (when the app closes).
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)

func _start_reading(full: bool) -> void:
	_task = WorkerThreadPool.add_task(_collect.bind(full), false, "Headset readings")

## On the worker: every file read, into one dictionary for _apply(). Touches
## only the paths (set by _look(), also here) and its own dictionary.
func _collect(full: bool) -> void:
	var raw := {"t": Time.get_ticks_msec() / 1000.0, "full": full, "logs": []}
	if not _looked:
		_look(raw["logs"])
	if not _rails.is_empty():
		raw["rails"] = FramePowerWatch.read_rails(_rails)
	if not _battery.is_empty():
		raw["battery_w"] = FramePowerWatch.watts(FrameNetworkWatch.file_text(_battery.path_join("power_now")),
			FrameNetworkWatch.file_text(_battery.path_join("current_now")),
			FrameNetworkWatch.file_text(_battery.path_join("voltage_now")))
		raw["status"] = FrameNetworkWatch.file_text(_battery.path_join("status")).strip_edges().to_lower()
		raw["capacity"] = FrameNetworkWatch.file_text(_battery.path_join("capacity")).strip_edges()
	if full:
		if not _cooling_cpu.is_empty() or not _cooling_gpu.is_empty():
			raw["slowed_cpu"] = _any_above_zero(_cooling_cpu)
			raw["slowed_gpu"] = _any_above_zero(_cooling_gpu)
		if _fan != "":
			raw["fan"] = FrameSystemStats._read(_fan)
		raw["gpu"] = _hottest_of(_gpu_zones)
		raw["cpu"] = _hottest_of(_cpu_zones)
		raw["memory"] = _hottest_of(_memory_zones)
		if _clock_path != "":
			raw["clock"] = FrameSystemStats._read(_clock_path)
		raw["stat"] = FrameSystemStats._read("/proc/stat")
		raw["meminfo"] = FrameNetworkWatch.file_text("/proc/meminfo")
		if not _battery.is_empty():
			raw["reading"] = FramePowerWatch.read(_battery)
			raw["battery_temp"] = FrameNetworkWatch.file_text(_battery.path_join("temp")).strip_edges()
			raw["energy_wh"] = _energy_wh()
	_pending = raw

## On the drawing thread: the readings into _now (arithmetic only).
func _apply(raw: Dictionary) -> void:
	for line in raw.get("logs", []):
		_log_once(line)
	_apply_power(raw)
	var capacity: String = raw.get("capacity", "")
	if capacity.is_valid_int():
		var pct := clampi(int(capacity), 0, 100)
		var charging := String(raw.get("status", "")) == "charging"
		if pct != int(_now.get("battery_pct", -1)) or charging != bool(_now.get("charging", false)):
			_now["battery_pct"] = pct
			_now["charging"] = charging
			if _battery_icon:
				_battery_icon.queue_redraw()
	if raw.get("full", false):
		_apply_all(raw)

func _look(logs: Array) -> void:
	var thermal := "/sys/class/thermal"
	for name in FrameSystemStats._directories(thermal):
		if not name.begins_with("thermal_zone") or _gpu_zones.size() + _cpu_zones.size() + _memory_zones.size() >= MAX_SENSORS:
			continue
		var folder := thermal.path_join(name)
		if not FrameSystemStats._read(folder.path_join("temp")).is_valid_int():
			continue
		var type := FrameSystemStats._read(folder.path_join("type")).to_lower()
		if type.contains("gpu"):
			_gpu_zones.append(folder.path_join("temp"))
			if _gpu_slows_c == 0:
				_gpu_slows_c = _passive_trip(folder)
			if _gpu_limit_c == 0:
				_gpu_limit_c = _limit_trip(folder)
		elif type.begins_with("cpu"):
			_cpu_zones.append(folder.path_join("temp"))
			var limit := _limit_trip(folder)
			if limit > 0 and (_cpu_limit_c == 0 or limit < _cpu_limit_c):
				_cpu_limit_c = limit
		elif type.begins_with("ddr"):
			_memory_zones.append(folder.path_join("temp"))
			if _memory_limit_c == 0:
				_memory_limit_c = _limit_trip(folder)
	var devfreq := "/sys/class/devfreq"
	for name in FrameSystemStats._directories(devfreq):
		var lower := name.to_lower()
		if lower.contains("gpu") or lower.contains("kgsl"):
			var path := devfreq.path_join(name)
			if FrameSystemStats._read(path.path_join("cur_freq")).is_valid_int():
				_clock_path = path.path_join("cur_freq")
				var top := 0
				for step in FrameSystemStats._read(path.path_join("available_frequencies")).split(" ", false):
					if step.is_valid_int():
						top = maxi(top, step.to_int())
				if top == 0 and FrameSystemStats._read(path.path_join("max_freq")).is_valid_int():
					top = FrameSystemStats._read(path.path_join("max_freq")).to_int()
				_clock_max_mhz = roundi(top / 1.0e6)
				break
	_battery = FramePowerWatch.find()
	for name in FrameSystemStats._directories(thermal):
		if not name.begins_with("cooling_device"):
			continue
		var folder := thermal.path_join(name)
		var type := FrameSystemStats._read(folder.path_join("type"))
		if type.begins_with("cpufreq-cpu"):
			_cooling_cpu.append(folder.path_join("cur_state"))
		elif type.begins_with("devfreq-") and type.contains("gpu"):
			_cooling_gpu.append(folder.path_join("cur_state"))
	var hwmon := "/sys/class/hwmon"
	for name in FrameSystemStats._directories(hwmon):
		if _fan == "" and FileAccess.file_exists(hwmon.path_join(name).path_join("fan1_input")):
			_fan = hwmon.path_join(name).path_join("fan1_input")
	_rails = FramePowerWatch.find_rails()
	logs.append("[HEADSET] readings: %d processor and %d graphics heat-slowdown devices, fan %s, power monitor %s" % [
		_cooling_cpu.size(), _cooling_gpu.size(), "found" if _fan != "" else "not found",
		"%d channels" % _rails.size() if not _rails.is_empty() else "not found"])
	# Which percentage Steam's menu shows; see FramePowerWatch.gauge.
	var gauge_text := FramePowerWatch.describe_gauge(FramePowerWatch.gauge(_battery))
	if gauge_text != "":
		logs.append("[HEADSET] battery %d%% (the system's figure); %s" % [
			int(FrameNetworkWatch.file_text(_battery.path_join("capacity"))), gauge_text])
	_looked = true

func _log_once(line: String) -> void:
	if main != null and main.has_method("_log"):
		main._log(line)

static func _any_above_zero(paths: Array[String]) -> bool:
	for p in paths:
		var raw := FrameSystemStats._read(p)
		if raw.is_valid_int() and raw.to_int() > 0:
			return true
	return false

## The sensor's "passive" trip point (where the system starts slowing the
## chip), in degrees; 0 when it has none.
static func _passive_trip(folder: String) -> int:
	for i in 12:
		var type := FrameSystemStats._read(folder.path_join("trip_point_%d_type" % i))
		if type == "":
			break
		if type == "passive":
			var c := FrameSystemStats._celsius(FrameSystemStats._read(folder.path_join("trip_point_%d_temp" % i)))
			return roundi(c) if c > 0.0 else 0
	return 0

## The lowest "hot" or "critical" trip point (where the system acts),
## in degrees; 0 when it has none. On the Frame: 110 for the processor's
## sensors and the memory's.
static func _limit_trip(folder: String) -> int:
	var lowest := 0
	for i in 12:
		var type := FrameSystemStats._read(folder.path_join("trip_point_%d_type" % i))
		if type == "":
			break
		if type == "hot" or type == "critical":
			var c := roundi(FrameSystemStats._celsius(FrameSystemStats._read(folder.path_join("trip_point_%d_temp" % i))))
			if c > 0 and (lowest == 0 or c < lowest):
				lowest = c
	return lowest

## The session's coolest and hottest of one part (as shown: averaged).
func _note_range(part: String, c: float) -> void:
	if c < 0.0:
		return
	var r: Array = _ranges.get(part, [c, c])
	_ranges[part] = [minf(r[0], c), maxf(r[1], c)]

## The mean of the last SMOOTH_SECONDS of one group's readings (-1 if none).
func _smoothed(key: String, t: float, c: float) -> float:
	if c < 0.0:
		return -1.0
	var list: Array = _smooth.get(key, [])
	list.append([t, c])
	while list.size() > 1 and t - float(list[0][0]) > FrameHeadset.SMOOTH_SECONDS:
		list.pop_front()
	_smooth[key] = list
	return FrameHeadset.recent_mean(list, FrameHeadset.SMOOTH_SECONDS)

func _hottest_of(paths: Array[String]) -> float:
	var hottest := -1.0
	for path in paths:
		var raw := FrameSystemStats._read(path)
		if not raw.is_valid_int():
			continue
		var c := raw.to_float()
		if c > 1000.0:
			c /= 1000.0
		if c < 150.0:
			hottest = maxf(hottest, c)
	return hottest

func _apply_power(raw: Dictionary) -> void:
	if raw.has("rails"):
		var t: float = raw["t"]
		var r: Dictionary = raw["rails"]
		if float(r["total"]) >= 0.0:
			_rail_recent.append([t, r])
			while _rail_recent.size() > 1 and t - float(_rail_recent[0][0]) > FrameHeadset.SMOOTH_SECONDS:
				_rail_recent.pop_front()
			_rail_minute.append(float(r["total"]))
			if _rail_minute.size() > 60:
				_rail_minute.pop_front()
			var avg := {}
			for k in ["total", "cpu", "gpu", "ai"]:
				var sum := 0.0
				var ok := true
				for e in _rail_recent:
					if float(e[1][k]) < 0.0:
						ok = false
					sum += float(e[1][k])
				avg[k] = sum / _rail_recent.size() if ok else -1.0
			_now["rail_now"] = avg
			var msum := 0.0
			for w in _rail_minute:
				msum += w
			_now["rail_minute"] = msum / _rail_minute.size() if _rail_minute.size() >= 10 else -1.0
	if not raw.has("battery_w"):
		return
	var w: float = raw["battery_w"]
	if w < 0.0:
		return
	# A change between plugged in and not starts the minute afresh, and only
	# that change: plugged in, the battery says full, not charging and charging
	# in turn.
	var status: String = raw.get("status", "")
	# Plugged in or not from FramePowerWatch.on_battery, not from the
	# status alone (it says "discharging" now and then while plugged in).
	var rail_total := -1.0
	var rails_now: Dictionary = _now.get("rail_now", {})
	if not rails_now.is_empty():
		rail_total = float(rails_now["total"])
	var on_battery := FramePowerWatch.on_battery(status, w, rail_total)
	if on_battery != _on_battery:
		_minute.clear()
	_status = status
	_on_battery = on_battery
	_now["on_battery"] = on_battery
	_minute.append(w)
	if _minute.size() > 60:
		_minute.pop_front()
	# Shown as a 10-second average, like the temperatures.
	var recent: Array = _minute.slice(maxi(0, _minute.size() - int(FrameHeadset.SMOOTH_SECONDS)))
	var rsum := 0.0
	for x in recent:
		rsum += float(x)
	_now["watts"] = rsum / recent.size()
	# The session's average: the battery's figure unplugged (the whole draw),
	# the power monitor's plugged in.
	var rail_now: Dictionary = _now.get("rail_now", {})
	if on_battery:
		_session_sum += w
		_session_count += 1
	elif not rail_now.is_empty() and float(rail_now["total"]) >= 0.0:
		_session_sum += float(rail_now["total"])
		_session_count += 1

func _apply_all(raw: Dictionary) -> void:
	var t: float = raw["t"]
	if raw.has("slowed_cpu"):
		# Held SLOWED_HOLD_SECONDS after the brakes were last on: the headset
		# steps them on and off second by second at its limit, and the page
		# would flip between the two lines.
		if raw["slowed_cpu"]:
			_cpu_slowed_until = t + SLOWED_HOLD_SECONDS
		if raw["slowed_gpu"]:
			_gpu_slowed_until = t + SLOWED_HOLD_SECONDS
		_now["slowed_cpu"] = t < _cpu_slowed_until
		_now["slowed_gpu"] = t < _gpu_slowed_until
		_heat_warning(t, bool(_now["slowed_cpu"]), bool(_now["slowed_gpu"]))
	if raw.has("fan"):
		var fan: String = raw["fan"]
		# fan1_input counts the fan's pulses, two a turn (frame-perf-overlay's reading)
		_now["fan_rpm"] = roundi(fan.to_float() / 2.0) if fan.is_valid_int() else -1
	var gpu: float = raw.get("gpu", -1.0)
	var cpu: float = raw.get("cpu", -1.0)
	var memory: float = raw.get("memory", -1.0)
	# Shown averaged over SMOOTH_SECONDS (the thermometer, the session's
	# coolest and hottest, and the trend's line too).
	_now["gpu_c"] = _smoothed("gpu", t, gpu)
	_now["cpu_c"] = _smoothed("cpu", t, cpu)
	_now["memory_c"] = _smoothed("memory", t, memory)
	_now["hottest_c"] = maxf(_now["gpu_c"], maxf(_now["cpu_c"], _now["memory_c"]))
	_now["gpu_slows_c"] = _gpu_slows_c
	_now["cpu_limit_c"] = _cpu_limit_c
	_now["memory_limit_c"] = _memory_limit_c
	var nearest := FrameHeadset.nearest_limit([
		[_now["gpu_c"], _gpu_slows_c if _gpu_slows_c > 0 else FrameHeadset.DEFAULT_GPU_LIMIT],
		[_now["cpu_c"], _cpu_limit_c if _cpu_limit_c > 0 else FrameHeadset.DEFAULT_OTHER_LIMIT],
		[_now["memory_c"], _memory_limit_c if _memory_limit_c > 0 else FrameHeadset.DEFAULT_OTHER_LIMIT]])
	_now["nearest_c"] = nearest[0]
	_now["room_c"] = nearest[1]
	# For the icon's colour: the room to where the system steps in
	# harder, and whether the brakes are on (held a little, as they come and
	# go while the system holds a chip at its limit).
	_now["hard_room_c"] = FrameHeadset.nearest_limit([
		[_now["gpu_c"], _gpu_limit_c if _gpu_limit_c > 0 else FrameHeadset.DEFAULT_HARD_LIMIT],
		[_now["cpu_c"], _cpu_limit_c if _cpu_limit_c > 0 else FrameHeadset.DEFAULT_HARD_LIMIT],
		[_now["memory_c"], _memory_limit_c if _memory_limit_c > 0 else FrameHeadset.DEFAULT_HARD_LIMIT]])[1]
	if bool(_now.get("slowed_cpu", false)) or bool(_now.get("slowed_gpu", false)):
		_slowed_until = t + FrameHeadset.SMOOTH_SECONDS
	_now["slowed_shown"] = t < _slowed_until
	var followed: float = _now["gpu_c"] if _now["gpu_c"] >= 0.0 else _now["hottest_c"]
	if followed >= 0.0:
		_history.append([t, followed])
		while _history.size() > 2 and t - float(_history[0][0]) > HISTORY_SECONDS:
			_history.pop_front()
	for part in ["gpu", "cpu", "memory", "battery"]:
		_note_range(part, _now.get(part + "_c", -1.0))
	_now["ranges"] = _ranges
	_now["trend"] = FrameHeadset.trend_per_minute(_history)
	_trend_state = FrameHeadset.trend_state(_now["trend"], _trend_state)
	_now["trend_state"] = _trend_state
	if raw.has("clock"):
		var hz: String = raw["clock"]
		if hz.is_valid_int():
			_now["clock_mhz"] = roundi(hz.to_float() / 1.0e6)
			_now["clock_max_mhz"] = _clock_max_mhz
	var stat := FrameHeadset.parse_stat_line(String(raw.get("stat", "")))
	_now["load_percent"] = FrameHeadset.load_percent(_stat_before, stat)
	_stat_before = stat
	var mem := FrameHeadset.memory_gb(String(raw.get("meminfo", "")))
	if not mem.is_empty():
		_now["memory_used_gb"] = mem[0]
		_now["memory_total_gb"] = mem[1]
	if raw.has("reading"):
		var reading: Dictionary = raw["reading"]
		_now["percent"] = reading["percent"]
		_now["status"] = reading["status"]
		var tenths: String = raw.get("battery_temp", "")
		_now["battery_c"] = tenths.to_float() / 10.0 if tenths.is_valid_int() else -1.0
		var minute_avg := -1.0
		if _minute.size() >= TIME_LEFT_AFTER:
			var sum := 0.0
			for w in _minute:
				sum += w
			minute_avg = sum / _minute.size()
		_now["watts_minute"] = minute_avg
		_now["hours_left"] = FrameHeadset.hours_left(bool(_now.get("on_battery", false)), float(raw.get("energy_wh", -1.0)), minute_avg)
		_now["session_watts"] = _session_sum / _session_count if _session_count >= 60 else -1.0
		_now["session_minutes"] = _session_count / 60

## One popup when the headset starts slowing a chip for heat (its own
## thresholds), saying what helps; again only after WARN_REARM_SECONDS with
## no slowdown. Advanced Settings > Heat Warning turns it off.
func _heat_warning(t: float, cpu: bool, gpu: bool) -> void:
	var slowed := cpu or gpu
	if slowed != _was_slowed:
		_log_once("[HEADSET] heat slowdown %s%s" % ["started: " if slowed else "ended", FrameHeadset.slowed_parts(cpu, gpu) if slowed else ""])
	if slowed:
		_clear_since = -1.0
		if not _warned and _warning_on():
			_warned = true
			var on_headset: bool = main != null and main.settings_controller != null and main.settings_controller._frame_depth_running()
			var text := FrameHeadset.heat_warning_text(on_headset)
			_log_once("[HEADSET] heat warning shown: %s" % text)
			if main.comp and main.comp.has_method("show_notice"):
				main.comp.show_notice(text, WARN_SECONDS)
	else:
		if _was_slowed:
			_clear_since = t
		if _warned and _clear_since >= 0.0 and t - _clear_since >= WARN_REARM_SECONDS:
			_warned = false
	_was_slowed = slowed

## Whether the headset is slowing a chip ("gpu" or "cpu") to cool it
## just now (held SLOWED_HOLD_SECONDS, as the page shows it), for Auto's heat steps.
func slowed(chip: String) -> bool:
	return bool(_now.get("slowed_" + chip, false))

func _warning_on() -> bool:
	return main != null and main.settings != null and bool(main.settings.frame_heat_warning)

## Energy left in the battery in watt-hours; -1 when the system doesn't say.
func _energy_wh() -> float:
	var energy := FrameNetworkWatch.file_text(_battery.path_join("energy_now")).strip_edges()
	if energy.is_valid_int():
		return energy.to_float() / 1.0e6
	var charge := FrameNetworkWatch.file_text(_battery.path_join("charge_now")).strip_edges()
	var volts := FrameNetworkWatch.file_text(_battery.path_join("voltage_now")).strip_edges()
	if charge.is_valid_int() and volts.is_valid_int():
		return charge.to_float() * volts.to_float() / 1.0e12
	return -1.0
