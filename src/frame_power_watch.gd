class_name FramePowerWatch
extends RefCounted

## Steam Frame: the battery in the log, once a minute while a stream runs.
##
## Why: whether a depth model, a display rate or passthrough is worth its
## cost is partly a question of battery, and a drop over one sitting mixes
## several settings and can't be compared with anything. The system reports how much power is being drawn at this
## moment, so two minutes on each setting gives a figure for each.
##
## Read from /sys/class/power_supply, where Linux lists the batteries and
## chargers it knows. A controller's battery is listed there too, marked as
## belonging to a device; those are passed over and their names (which can
## carry a serial number) are never written.

const ROOT := "/sys/class/power_supply"

## Power in watts from what a battery's folder says: its own figure
## (microwatts) where it gives one, else current times voltage (microamps,
## microvolts). -1 when neither is there. The sign differs between systems
## and is dropped; "charging" or "discharging" says which way.
static func watts(power_now: String, current_now: String, voltage_now: String) -> float:
	var power := power_now.strip_edges()
	if power.is_valid_int():
		return absf(float(power)) / 1.0e6
	var current := current_now.strip_edges()
	var voltage := voltage_now.strip_edges()
	if current.is_valid_int() and voltage.is_valid_int():
		return absf(float(current)) * float(voltage) / 1.0e12
	return -1.0

## Whether a power supply's folder is the headset's own battery.
static func is_own_battery(type: String, scope: String) -> bool:
	return type.strip_edges() == "Battery" and scope.strip_edges() != "Device"

## `reading` as a sentence. With `average` (and the lowest and highest) of the
## readings since the last line, those are given: one reading a minute swings
## by several watts on the same setting, too much to compare settings by.
static func describe(reading: Dictionary, average: float = -1.0, lowest: float = -1.0, highest: float = -1.0) -> String:
	if reading.is_empty():
		return "no battery of the headset's own is listed by the system"
	var text := "battery %d%%, %s" % [reading["percent"], reading["status"]]
	if average >= 0.0:
		text += ", %.1f W on average since the last line (%.1f to %.1f)" % [average, lowest, highest]
	elif reading["watts"] >= 0.0:
		text += ", %.1f W" % reading["watts"]
	else:
		text += " (the system gives no power figure)"
	return text

## Whether the headset is running on its battery. The battery's status alone
## can't say: plugged in and nearly full, it flips between "discharging", "not
## charging" and "charging" every minute or so while the charger holds it near
## full, and the battery's own trickle (about 1 W) would show as the power
## draw. Unplugged, the battery carries the whole headset, so its figure is at
## least the main power line's; plugged in it is a fraction of it. So
## "discharging" counts as unplugged only when the battery's figure is at
## least half the main line's (or the main line can't be read).
const PLUGGED_IN_BELOW := 0.5

static func on_battery(status: String, battery_w: float, main_w: float) -> bool:
	if status.strip_edges().to_lower() != "discharging":
		return false
	if battery_w >= 0.0 and main_w > 0.0 and battery_w < main_w * PLUGGED_IN_BELOW:
		return false
	return true

## The folder of the headset's own battery, "" when the system lists none.
static func find() -> String:
	var dir := DirAccess.open(ROOT)
	if dir == null:
		return ""
	for supply in dir.get_directories():
		var folder := ROOT.path_join(supply)
		if is_own_battery(FrameNetworkWatch.file_text(folder.path_join("type")), FrameNetworkWatch.file_text(folder.path_join("scope"))):
			return folder
	return ""

## The fuel gauge's own figures, to find which percentage Steam's menu shows
## (it can read several points above the system's percentage): the charge left, what the battery holds when full now,
## and what it was rated to hold. Numbers only, in mAh (or Wh where the
## system gives energy instead of charge); {} when it gives neither.
static func gauge(folder: String) -> Dictionary:
	if folder.is_empty():
		return {}
	for kind in [["charge", 1000.0, "mAh"], ["energy", 1.0e6, "Wh"]]:
		var vals := {}
		for k in ["now", "full", "full_design"]:
			var t := FrameNetworkWatch.file_text(folder.path_join("%s_%s" % [kind[0], k])).strip_edges()
			if t.is_valid_int():
				vals[k] = t.to_float() / float(kind[1])
		if vals.has("now") and vals.has("full") and float(vals["full"]) > 0.0:
			vals["unit"] = kind[2]
			return vals
	return {}

## "fuel gauge 3800 of 4000 mAh when full now (95.0%), rated 4500 mAh (84.4%
## of rated)", or "".
static func describe_gauge(g: Dictionary) -> String:
	if g.is_empty():
		return ""
	var fmt := "%.0f" if g["unit"] == "mAh" else "%.2f"
	var text := "fuel gauge %s of %s %s when full now (%.1f%%)" % [fmt % g["now"], fmt % g["full"], g["unit"],
		100.0 * float(g["now"]) / float(g["full"])]
	if float(g.get("full_design", 0.0)) > 0.0:
		text += ", rated %s %s (%.1f%% of rated)" % [fmt % g["full_design"], g["unit"], 100.0 * float(g["now"]) / float(g["full_design"])]
	return text

## { "percent", "status" ("charging", "discharging", "full", ...), "watts" }
## from a battery's folder; empty for "".
static func read(folder: String) -> Dictionary:
	if folder.is_empty():
		return {}
	return {
		"percent": int(FrameNetworkWatch.file_text(folder.path_join("capacity"))),
		"status": FrameNetworkWatch.file_text(folder.path_join("status")).strip_edges().to_lower(),
		"watts": watts(FrameNetworkWatch.file_text(folder.path_join("power_now")),
			FrameNetworkWatch.file_text(folder.path_join("current_now")),
			FrameNetworkWatch.file_text(folder.path_join("voltage_now"))),
		"gauge": gauge(folder),
		# The battery's own temperature (it sits in the back strap, so
		# it isn't the chips'), tenths of a degree; -1000 when not read.
		"temp_c": battery_c(FrameNetworkWatch.file_text(folder.path_join("temp"))),
	}

## A battery's temp file (tenths of a degree C) in degrees, or -1000.0.
static func battery_c(text: String) -> float:
	var t := text.strip_edges()
	return t.to_float() / 10.0 if t.is_valid_int() else -1000.0

# --- The power monitor's rails -------------------------------------
# The Frame measures its power itself, on the main supply line from the
# battery and charger ("vph") and on the lines fed from it: the processor's
# three clusters (apc0 to apc2), the graphics chip (gfx) and the AI chip
# (nsp1, nsp2). They are hwmon devices named max34417_*, each channel a
# powerN_input in microwatts with its powerN_label. Unlike the battery's
# figure, vph is what the headset uses whether it is plugged in or not.
# Where these are, and what the labels mean, was learnt from
# frame-perf-overlay's source (sasaken1102r, MIT); no code was taken.

const HWMON := "/sys/class/hwmon"

## [[label, path], ...] of the power monitor's channels; [] where there are none.
static func find_rails() -> Array:
	var out := []
	var dir := DirAccess.open(HWMON)
	if dir == null:
		return out
	for hw in dir.get_directories():
		var base := HWMON.path_join(hw)
		if not FrameNetworkWatch.file_text(base.path_join("name")).strip_edges().begins_with("max34417"):
			continue
		for ch in range(1, 9):
			var input := base.path_join("power%d_input" % ch)
			if not FileAccess.file_exists(input):
				continue
			var label := FrameNetworkWatch.file_text(base.path_join("power%d_label" % ch)).strip_edges()
			if label == "" or label == "unused":
				continue
			out.append([label, input])
	return out

## { "total": vph, "cpu": apc0+1+2, "gpu": gfx, "ai": nsp1+nsp2 } in watts
## (-1 for what isn't there or didn't read) from `rails` (find_rails()).
static func read_rails(rails: Array) -> Dictionary:
	return group_rails(read_rail_watts(rails))

## {label: watts} for every channel in `rails` that read.
static func read_rail_watts(rails: Array) -> Dictionary:
	var watts := {}
	for r in rails:
		var raw := FrameNetworkWatch.file_text(r[1]).strip_edges()
		if raw.is_valid_int():
			watts[r[0]] = raw.to_float() / 1.0e6
	return watts

## The channels group_rails doesn't sum (the Frame's monitor has 11;
## the line named 7), so a cost outside the processor, graphics chip and AI
## chip shows by name: "other channels: ddr 1.2, mx 0.4".
const GROUPED_RAILS := ["vph", "apc0", "apc1", "apc2", "gfx", "nsp1", "nsp2"]

static func describe_other_rails(average: Dictionary) -> String:
	var names: Array = []
	for k in average:
		if not GROUPED_RAILS.has(k):
			names.append(k)
	if names.is_empty():
		return ""
	names.sort()
	var parts: Array[String] = []
	for k in names:
		parts.append("%s %.2f" % [k, average[k]])
	return "other channels: " + ", ".join(parts)

static func group_rails(watts: Dictionary) -> Dictionary:
	var sum_of := func(labels: Array) -> float:
		var total := 0.0
		for l in labels:
			if not watts.has(l):
				return -1.0
			total += float(watts[l])
		return total
	return {
		"total": float(watts.get("vph", -1.0)),
		"cpu": sum_of.call(["apc0", "apc1", "apc2"]),
		"gpu": float(watts.get("gfx", -1.0)),
		"ai": sum_of.call(["nsp1", "nsp2"]),
	}

## "headset 14.8 W (processor 3.1, graphics chip 2.4, AI chip 0.1)", or "".
static func describe_rails(average: Dictionary) -> String:
	if float(average.get("total", -1.0)) < 0.0:
		return ""
	var parts: Array[String] = []
	for entry in [["cpu", "processor"], ["gpu", "graphics chip"], ["ai", "AI chip"]]:
		if float(average.get(entry[0], -1.0)) >= 0.0:
			parts.append("%s %.1f" % [entry[1], average[entry[0]]])
	return "headset %.1f W%s" % [average["total"], " (%s)" % ", ".join(parts) if not parts.is_empty() else ""]

# --- a reading a second, a line a minute ----------------------------------

var _folder := ""
var _looked := false
var _sum := 0.0
var _count := 0
var _lowest := 0.0
var _highest := 0.0
var _rails: Array = []
var _rail_sums := {}
var _rail_count := 0
var _other_sums := {}
var _other_count := 0
var _last := {}
var _task := -1
var _pending := {}

## Once a second while a stream runs: takes the last reading of the power and
## starts the next. The files are read on a worker thread: read here, on the
## drawing thread, the power monitor would hold up frames.
func sample() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return   # still reading: next second
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var raw := _pending
		_pending = {}
		_add(raw)
	_task = WorkerThreadPool.add_task(_collect, false, "Power readings")

## On the worker: the readings into _pending (and, once, where they are).
func _collect() -> void:
	var raw := {}
	if not _looked:
		_folder = find()
		_rails = find_rails()
		_looked = true
	if not _rails.is_empty():
		var watts := read_rail_watts(_rails)
		raw["rails"] = group_rails(watts)
		raw["rails_all"] = watts
	if not _folder.is_empty():
		raw["reading"] = read(_folder)
	_pending = raw

## Waits for a reading still going (when the app closes).
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)

## On the drawing thread: one second's readings into the minute's sums.
func _add(raw: Dictionary) -> void:
	# The power monitor's rails too, averaged over the minute.
	if raw.has("rails"):
		var r: Dictionary = raw["rails"]
		if float(r["total"]) >= 0.0:
			for k in r:
				_rail_sums[k] = float(_rail_sums.get(k, 0.0)) + (float(r[k]) if float(r[k]) >= 0.0 else 0.0)
				if float(r[k]) < 0.0:
					_rail_sums[k + "_missing"] = true
			_rail_count += 1
	if raw.has("rails_all"):
		var all: Dictionary = raw["rails_all"]
		for k in all:
			if not GROUPED_RAILS.has(k):
				_other_sums[k] = float(_other_sums.get(k, 0.0)) + float(all[k])
		_other_count += 1
	if not raw.has("reading"):
		return
	_last = raw["reading"]
	var now: float = _last["watts"]
	if now < 0.0:
		return
	_lowest = now if _count == 0 else minf(_lowest, now)
	_highest = now if _count == 0 else maxf(_highest, now)
	_sum += now
	_count += 1

## The line for the log, from the readings since the last one.
func line() -> String:
	var text := describe(_last, _sum / _count if _count > 0 else -1.0, _lowest, _highest)
	if _rail_count > 0:
		var avg := {}
		for k in ["total", "cpu", "gpu", "ai"]:
			avg[k] = -1.0 if _rail_sums.get(k + "_missing", false) else float(_rail_sums.get(k, 0.0)) / _rail_count
		# "Discharging" while plugged in (see on_battery) is said so.
		if not _last.is_empty() and _count > 0 and not on_battery(String(_last.get("status", "")), _sum / _count, float(avg["total"])) \
				and String(_last.get("status", "")) == "discharging":
			text += " (plugged in: the charger holds it near full)"
		text += "; " + describe_rails(avg)
	if _other_count > 0:
		var others := {}
		for k in _other_sums:
			others[k] = float(_other_sums[k]) / _other_count
		var o := describe_other_rails(others)
		if o != "":
			text += "; " + o
	# The battery's temperature, as last read.
	if float(_last.get("temp_c", -1000.0)) > -100.0:
		text += "; battery %d C" % roundi(float(_last["temp_c"]))
	# The fuel gauge's figures beside the system's percentage.
	var g := describe_gauge(_last.get("gauge", {}))
	if g != "":
		text += "; " + g
	_sum = 0.0
	_count = 0
	_rail_sums = {}
	_rail_count = 0
	_other_sums = {}
	_other_count = 0
	return text
