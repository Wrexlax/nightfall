class_name FrameSystemStats
extends RefCounted

# Steam Frame diagnostic. The headset's graphics chip changes its clock speed
# with load and heat, so the same picture can take very different times to
# draw. This reads the clock and a few temperatures from the system (plain files
# under /sys, nothing personal) so [FRAME-COST] can show them side by side.

const MAX_ZONES := 6

var devfreq_root := "/sys/class/devfreq"
var thermal_root := "/sys/class/thermal"
var _clock_path := ""
var _zones: Array = []  # [type, temp path]

static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	# /sys files claim a length they don't have; a line is all there is.
	return f.get_line().strip_edges()

static func _directories(path: String) -> PackedStringArray:
	return DirAccess.get_directories_at(path) if DirAccess.dir_exists_absolute(path) else PackedStringArray()

## Finds what can be read. Returns a line for the log.
func setup() -> String:
	_clock_path = ""
	_zones.clear()
	var found: Array[String] = []
	for name in _directories(devfreq_root):
		var lower := name.to_lower()
		if lower.contains("gpu") or lower.contains("kgsl"):
			var path := "%s/%s/cur_freq" % [devfreq_root, name]
			if _read(path).is_valid_int():
				_clock_path = path
				found.append("graphics clock from %s (steps: %s)" % [name, _read("%s/%s/available_frequencies" % [devfreq_root, name])])
				break
	var graphics: Array = []
	var processor: Array = []
	var other: Array = []
	for name in _directories(thermal_root):
		if not name.begins_with("thermal_zone"):
			continue
		var temp := "%s/%s/temp" % [thermal_root, name]
		if not _read(temp).is_valid_int():
			continue
		var type := _read("%s/%s/type" % [thermal_root, name]).to_lower()
		if type.contains("gpu"):
			graphics.append([type, temp])
		elif type.contains("cpu"):
			processor.append([type, temp])
		else:
			other.append([type, temp])
	_zones = (graphics + processor + other).slice(0, MAX_ZONES)
	if not _zones.is_empty():
		found.append("temperatures from %s" % ", ".join(_zones.map(func(z): return z[0])))
	# The processor's own sensors as well. The six above are five on the
	# graphics chip and one for the processor's area; the sensors on the
	# cores are the ones whose limit is lowest (critical 110 C on the Frame)
	# and a core can be hotter than its area reads. They are read every
	# CORE_EVERY samples, not every second: there are about twenty of them
	# and this runs on the main thread.
	_core_zones = processor.filter(func(z): return not _zones.has(z)).slice(0, MAX_CORE_ZONES)
	_core_hottest = -1.0
	_core_where = ""
	_samples = 0
	if not _core_zones.is_empty():
		found.append("every %d s also %d processor sensors (%s)" % [CORE_EVERY, _core_zones.size(), _names(_core_zones.map(func(z): return z[0]))])
	return "nothing readable" if found.is_empty() else "; ".join(found)

## "gpu clock 585 MHz, hottest 61 C (gpuss-0)", or "" when nothing can be read.
func sample() -> String:
	var parts: Array[String] = []
	if _clock_path != "":
		var hz := _read(_clock_path)
		if hz.is_valid_int():
			parts.append("gpu clock %d MHz" % roundi(hz.to_float() / 1.0e6))
	var hottest := -1.0
	var where := ""
	# The graphics chip's and the processor's hottest each on their
	# own (the overall hottest switched between parts with different limits).
	var graphics_c := -1.0
	var processor_c := -1.0
	for zone in _zones:
		var c := _zone_celsius(zone[1])
		if c > hottest:
			hottest = c
			where = zone[0]
		if String(zone[0]).contains("gpu"):
			graphics_c = maxf(graphics_c, c)
		elif String(zone[0]).contains("cpu"):
			processor_c = maxf(processor_c, c)
	if not _core_zones.is_empty():
		if _samples % CORE_EVERY == 0:
			_core_hottest = -1.0
			_core_where = ""
			for zone in _core_zones:
				var c := _zone_celsius(zone[1])
				if c > _core_hottest:
					_core_hottest = c
					_core_where = zone[0]
		_samples += 1
		processor_c = maxf(processor_c, _core_hottest)
		if _core_hottest > hottest:
			hottest = _core_hottest
			where = _core_where
	if graphics_c > 0.0:
		parts.append("graphics chip %d C" % roundi(graphics_c))
	if processor_c > 0.0:
		parts.append("processor %d C" % roundi(processor_c))
	if hottest > 0.0:
		parts.append("hottest %d C (%s)" % [roundi(hottest), where])
	return ", ".join(parts)

const CORE_EVERY := 5
const MAX_CORE_ZONES := 24
var _core_zones: Array = []
var _core_hottest := -1.0
var _core_where := ""
var _samples := 0

## A sensor's reading in degrees, or -1 when it can't be read or makes no sense.
func _zone_celsius(path: String) -> float:
	var raw := _read(path)
	if not raw.is_valid_int():
		return -1.0
	var c := raw.to_float()
	if c > 1000.0:
		c /= 1000.0  # most report thousandths of a degree
	return c if c < 150.0 else -1.0

# --- The limits the system itself sets -----------------------------------
# Linux keeps, for each temperature sensor, the temperatures at which it acts
# ("trip points": passive = slow the chip down, hot, critical = shut down),
# and a list of the brakes it can apply ("cooling devices"). Valve publishes
# no temperature limit for the Frame; these files are the headset's own.
# Read once, off the main thread (a few hundred small files).

const MAX_TRIPS := 12
const MAX_LIMIT_LINES := 14
const MAX_NAMES := 6

static func _celsius(raw: String) -> float:
	if not raw.is_valid_int():
		return -1000.0
	var c := raw.to_float()
	return c / 1000.0 if absf(c) > 1000.0 else c

static func _names(names: Array) -> String:
	if names.size() <= MAX_NAMES:
		return ", ".join(names)
	return "%s and %d more" % [", ".join(names.slice(0, MAX_NAMES)), names.size() - MAX_NAMES]

## Lines for the log: the sensors grouped by the limits set for them, then the
## brakes. Never empty: says so when nothing can be read.
static func limits(root: String) -> Array[String]:
	var groups := {}       # "passive 95 C, critical 115 C" -> [sensor names]
	var order: Array = []  # the groups, hottest-first limit last seen first
	var sensors := 0
	var without := 0
	var brakes: Array = []
	for name in _directories(root):
		var dir := "%s/%s" % [root, name]
		if name.begins_with("thermal_zone"):
			sensors += 1
			var type := _read(dir + "/type").to_lower()
			var trips: Array = []
			for n in MAX_TRIPS:
				var c := _celsius(_read("%s/trip_point_%d_temp" % [dir, n]))
				if c < -999.0:
					break
				if c <= 0.0 or c >= 200.0:
					continue  # a placeholder, not a limit
				var kind := _read("%s/trip_point_%d_type" % [dir, n])
				trips.append("%s %d C" % [kind if kind != "" else "trip", roundi(c)])
			if trips.is_empty():
				without += 1
				continue
			var key := ", ".join(trips)
			if not groups.has(key):
				groups[key] = []
				order.append(key)
			groups[key].append(type if type != "" else name)
		elif name.begins_with("cooling_device"):
			var type := _read(dir + "/type")
			var most := _read(dir + "/max_state")
			if type != "" and most.is_valid_int():
				var now := _read(dir + "/cur_state")
				brakes.append("%s %s of %s" % [type, now if now.is_valid_int() else "?", most])
	var lines: Array[String] = []
	if sensors == 0:
		lines.append("limits: none readable (the system lists no temperature sensors)")
		return lines
	if order.is_empty():
		lines.append("limits: %d sensors, none with a limit that can be read" % sensors)
	else:
		lines.append("limits the system sets, from %d sensors (%d of them without one):" % [sensors, without])
		for key in order.slice(0, MAX_LIMIT_LINES):
			lines.append("  %s: %s" % [key, _names(groups[key])])
		if order.size() > MAX_LIMIT_LINES:
			lines.append("  and %d more sets of limits" % (order.size() - MAX_LIMIT_LINES))
	if brakes.is_empty():
		lines.append("brakes the system has: none listed")
	else:
		lines.append("brakes the system has (%d; how far each is applied right now): %s" % [brakes.size(), _names_long(brakes)])
	return lines

static func _names_long(items: Array) -> String:
	const MOST := 40
	if items.size() <= MOST:
		return ", ".join(items)
	return "%s and %d more" % [", ".join(items.slice(0, MOST)), items.size() - MOST]

