class_name FrameHeadset
extends RefCounted

## Steam Frame: what the Headset page says, worked out from figures handed to
## it (FrameHeadsetPanel reads them). Kept apart so it can be tested without a
## headset.

## Each chip is judged against its own limit, not one temperature for all.
## Limits the system doesn't give are taken as the Frame's (graphics chip 95,
## processor and memory 110). A colour, once shown, is kept until the reading
## is TONE_HOLD degrees clear of where it began.
## The colour goes by what the headset is doing, not by a margin. Everything under a
## limit is ordinary running, so it is white. Amber: the headset is slowing a
## chip down to cool it (its own brakes, where they can be read), or the
## graphics chip is at its slow-down point. Red: a chip within RED_ROOM of
## the temperature where the system steps in harder (110 C on the Frame).
const RED_ROOM := 5
const TONE_HOLD := 2
const DEFAULT_HARD_LIMIT := 110
const DEFAULT_GPU_LIMIT := 95
const DEFAULT_OTHER_LIMIT := 110
## The gauge's scale, in "graphics chip degrees" (see nearest_limit()).
const SCALE_LOW_C := 30.0
const SCALE_HIGH_C := 100.0
## The trend is the slope of a straight line through the last minute of the
## graphics chip's 10-second average, which is the number the panel shows and
## moves smoothly (the hottest sensor jumps 4 to 6 degrees from second to
## second, processor cores taking turns), shown once there are
## TREND_MIN_SECONDS of readings. The word has a margin (STEADY_ENTER /
## STEADY_STAY) so it doesn't flicker at the edge: a change shows in 10 to 20
## seconds, and the word changes about once every one to two minutes.
const TREND_SECONDS := 60.0
const TREND_MIN_SECONDS := 45.0
## Sooner when it is plain. From TREND_EARLY_SECONDS on, a slope is
## shown if it is at least TREND_EARLY_SURE times its own uncertainty (worked
## out from how far the readings scatter about the line) and at least twice
## the "steady" band. A headset warming up from cold rises several degrees a
## minute, so that shows within the first minute; a slow drift still waits
## for the full TREND_MIN_SECONDS.
const TREND_EARLY_SECONDS := 20.0
const TREND_EARLY_SURE := 3.0
const TREND_EARLY_POINTS := 6
const STEADY_C_PER_MIN := 1.0
## "Rising" or "falling" from 1.5 degrees a minute, kept down to 0.6.
const STEADY_ENTER := 1.5
const STEADY_STAY := 0.6
## Temperatures shown (and the thermometer) are averaged over this long.
const SMOOTH_SECONDS := 10.0

const TONE_NORMAL := StatusPalette.WHITE
const TONE_WARM := StatusPalette.AMBER
const TONE_HOT := StatusPalette.RED
const TONE_NONE := StatusPalette.NO_READING

## The chip nearest its limit: [its temperature, its room to the limit].
## Readings: [[celsius, limit], ...] (celsius -1: not read; limit 0: unknown).
## [-1, 999] when nothing was read.
static func nearest_limit(readings: Array) -> Array:
	var best := [-1.0, 999.0]
	for r in readings:
		var c: float = r[0]
		if c < 0.0:
			continue
		var room: float = float(r[1]) - c
		if room < float(best[1]):
			best = [c, room]
	return best

## The icon's colour (-1 hottest: nothing read). `room`: the nearest chip's
## room to its limit (the graphics chip's is its slow-down point). `slowed`:
## the headset is holding a chip back for heat. `hard_room`: the nearest
## chip's room to where the system steps in harder. `was` is the colour shown
## until now: a colour is kept for TONE_HOLD degrees past where it would
## otherwise end, so a reading at an edge doesn't flicker.
static func tone(hottest: float, room: float, was: Color = TONE_NONE, slowed: bool = false, hard_room: float = 999.0) -> Color:
	if hottest < 0.0:
		return TONE_NONE
	if hard_room <= RED_ROOM or (was == TONE_HOT and hard_room <= RED_ROOM + TONE_HOLD):
		return TONE_HOT
	if slowed or room <= 0.0 or ((was == TONE_WARM or was == TONE_HOT) and room <= TONE_HOLD):
		return TONE_WARM
	return TONE_NORMAL

## How far round the gauge is, 0 to 1: the room to the nearest limit as if
## that limit were the graphics chip's 95 C, on SCALE_LOW_C to SCALE_HIGH_C.
static func fill(room: float) -> float:
	if room >= 999.0:
		return 0.0
	return clampf((float(DEFAULT_GPU_LIMIT) - room - SCALE_LOW_C) / (SCALE_HIGH_C - SCALE_LOW_C), 0.03, 1.0)

## Degrees a minute from samples [[seconds, celsius], ...] (oldest first):
## the slope of the least-squares line through the last TREND_SECONDS. NAN
## while they span less than TREND_MIN_SECONDS, unless the slope is already
## plain (TREND_EARLY_SECONDS).
static func trend_per_minute(samples: Array) -> float:
	if samples.size() < 3:
		return NAN
	var newest_t: float = float(samples[-1][0])
	var pts: Array = samples.filter(func(s): return newest_t - float(s[0]) <= TREND_SECONDS)
	var span: float = newest_t - float(pts[0][0])
	if span < TREND_EARLY_SECONDS or (span < TREND_MIN_SECONDS and pts.size() < TREND_EARLY_POINTS):
		return NAN
	var mt := 0.0
	var mc := 0.0
	for s in pts:
		mt += float(s[0])
		mc += float(s[1])
	mt /= pts.size()
	mc /= pts.size()
	var num := 0.0
	var den := 0.0
	for s in pts:
		num += (float(s[0]) - mt) * (float(s[1]) - mc)
		den += (float(s[0]) - mt) * (float(s[0]) - mt)
	if den <= 0.0:
		return NAN
	var per_minute := 60.0 * num / den
	if span >= TREND_MIN_SECONDS:
		return per_minute
	var scatter := 0.0
	for s in pts:
		var off: float = float(s[1]) - mc - (num / den) * (float(s[0]) - mt)
		scatter += off * off
	var unsure := 60.0 * sqrt(scatter / (pts.size() - 2) / den)
	return per_minute if absf(per_minute) >= maxf(TREND_EARLY_SURE * unsure, 2.0 * STEADY_C_PER_MIN) else NAN

## The mean of the readings [[seconds, value], ...] in the last `seconds`.
static func recent_mean(samples: Array, seconds: float) -> float:
	if samples.is_empty():
		return -1.0
	var newest_t: float = float(samples[-1][0])
	var sum := 0.0
	var n := 0
	for s in samples:
		if newest_t - float(s[0]) <= seconds:
			sum += float(s[1])
			n += 1
	return sum / n

## 1 rising, -1 falling, 0 steady; `was` is the last answer (the margin).
static func trend_state(per_minute: float, was: int = 0) -> int:
	if is_nan(per_minute):
		return 0
	if per_minute >= (STEADY_STAY if was == 1 else STEADY_ENTER):
		return 1
	if per_minute <= -(STEADY_STAY if was == -1 else STEADY_ENTER):
		return -1
	return 0

static func trend_text(per_minute: float, state: int = 2) -> String:
	if is_nan(per_minute):
		return Localization.t("Rising or falling: shown after 45 seconds")
	if state == 2:
		state = trend_state(per_minute)
	if state == 1:
		return Localization.t("Rising %.1f °C a minute") % per_minute
	if state == -1:
		return Localization.t("Falling %.1f °C a minute") % -per_minute
	return Localization.t("Steady")

static func status_word(status: String) -> String:
	match status:
		"charging": return Localization.t("charging")
		"discharging": return Localization.t("discharging")
		"full": return Localization.t("full")
		"not charging": return Localization.t("not charging")
	return status

## The page's four panels from `now`:
##   gpu_c, cpu_c, memory_c, battery_c, hottest_c (each -1 when not read),
##   gpu_slows_c, cpu_limit_c, memory_limit_c (0 when unknown), trend (degrees a minute or NAN),
##   watts (-1), watts_minute (-1), percent (-1), status, on_battery, hours_left (-1),
##   clock_mhz, clock_max_mhz (0), load_percent (-1), memory_used_gb, memory_total_gb (0),
##   ranges ({"gpu": [coolest, hottest], "cpu", "memory", "battery"}), session_watts (-1), session_minutes
## -> {"temps", "power", "chips", "session": [lines], "note": String}
## The Power section's last-minute line, or that it is still being
## worked out (just after opening the page, or after plugging in or out).
static func minute_line(watts_minute: float) -> String:
	if watts_minute >= 0.0:
		return Localization.t("Last minute: %.1f W on average") % watts_minute
	return Localization.t("Last minute: working it out")

## The Power section is always this many lines (the most it has:
## unplugged, with the time left), blank ones at the end, so This Session
## under it stays put.
const POWER_LINES := 5

static func padded(lines: Array, count: int) -> Array:
	var out := lines.duplicate()
	while out.size() < count:
		out.append("")
	return out

static func sections(now: Dictionary) -> Dictionary:
	var temps: Array[String] = []
	# The headset's own heat slowdown first (where it can be read).
	if now.has("slowed_gpu") or now.has("slowed_cpu"):
		var cpu_slow: bool = now.get("slowed_cpu", false)
		var gpu_slow: bool = now.get("slowed_gpu", false)
		temps.append(Localization.t("All systems nominal") if not (cpu_slow or gpu_slow) else Localization.t("Slowed down for heat: %s") % slowed_parts(cpu_slow, gpu_slow))
	var gpu: float = now.get("gpu_c", -1.0)
	if gpu >= 0.0:
		var slows: int = now.get("gpu_slows_c", 0)
		# "Near": the headset can slow the chip from 93 C, and still at 91 C,
		# under the 95 C its sensors list.
		temps.append(Localization.t("Graphics chip: %d °C (slows down near %d °C)") % [roundi(gpu), slows] if slows > 0 else Localization.t("Graphics chip: %d °C") % roundi(gpu))
	# The limits the system sets for the others too (where it acts:
	# "hot" or "critical"; only the graphics chip has a slow-down point).
	if float(now.get("cpu_c", -1.0)) >= 0.0:
		var cpu_limit: int = now.get("cpu_limit_c", 0)
		temps.append(Localization.t("Processor: %d °C (limit %d °C)") % [roundi(now["cpu_c"]), cpu_limit] if cpu_limit > 0 else Localization.t("Processor: %d °C") % roundi(now["cpu_c"]))
	if float(now.get("memory_c", -1.0)) >= 0.0:
		var memory_limit: int = now.get("memory_limit_c", 0)
		temps.append(Localization.t("Memory: %d °C (limit %d °C)") % [roundi(now["memory_c"]), memory_limit] if memory_limit > 0 else Localization.t("Memory: %d °C") % roundi(now["memory_c"]))
	if float(now.get("battery_c", -1.0)) >= 0.0:
		temps.append(Localization.t("Battery: %d °C") % roundi(now["battery_c"]))
	if int(now.get("fan_rpm", -1)) >= 0:
		temps.append(Localization.t("Fan: %d rpm") % now["fan_rpm"])
	if temps.is_empty():
		temps.append(Localization.t("No temperatures can be read"))
	elif float(now.get("gpu_c", -1.0)) >= 0.0 or float(now.get("cpu_c", -1.0)) >= 0.0:
		temps.append(trend_text(now.get("trend", NAN), now.get("trend_state", 2)))

	var power: Array[String] = []
	# on_battery from the panel (FramePowerWatch.on_battery); the
	# status alone when it isn't given.
	var unplugged := bool(now.get("on_battery", String(now.get("status", "")) == "discharging"))
	var rails: Dictionary = now.get("rail_now", {})
	var have_rails := not rails.is_empty() and float(rails.get("total", -1.0)) >= 0.0
	# "Power draw". Unplugged, the battery's figure: the whole draw (the power
	# monitor's main line reads about 3 W less), and what the time left goes by. Plugged
	# in, the battery's figure is the charging, so the power monitor's, said
	# to be the main line only.
	# The minute's line is there from the start ("working it out" until
	# there is a minute's worth), so the lines under it don't move up and down.
	if unplugged and float(now.get("watts", -1.0)) >= 0.0:
		power.append(Localization.t("Power draw: %.1f W") % now["watts"])
		power.append(minute_line(float(now.get("watts_minute", -1.0))))
	elif have_rails:
		power.append(Localization.t("Power draw: %.1f W (plugged in: main power line only)") % rails["total"])
		power.append(minute_line(float(now.get("rail_minute", -1.0))))
	elif not unplugged and int(now.get("percent", -1)) >= 0:
		power.append(Localization.t("Plugged in: power use is shown when unplugged"))
	if have_rails and float(rails.get("cpu", -1.0)) >= 0.0 and float(rails.get("gpu", -1.0)) >= 0.0 and float(rails.get("ai", -1.0)) >= 0.0:
		power.append(Localization.t("Processor %.1f W, graphics chip %.1f W, AI chip %.1f W") % [rails["cpu"], rails["gpu"], rails["ai"]])
	if int(now.get("percent", -1)) >= 0:
		# Plugged in, "discharging" is the charger holding it near full.
		var word := String(now.get("status", ""))
		if word == "discharging" and not unplugged:
			word = "not charging"
		power.append(Localization.t("Battery: %d%%, %s") % [now["percent"], status_word(word)])
	var hours: float = now.get("hours_left", -1.0)
	if hours >= 0.0:
		var total_min := roundi(hours * 60.0)
		power.append(Localization.t("About %d h %d min left at this rate") % [total_min / 60, total_min % 60])
	if power.is_empty():
		power.append(Localization.t("No battery reading"))

	var chips: Array[String] = []
	if int(now.get("clock_max_mhz", 0)) > 0:
		chips.append(Localization.t("Graphics chip speed: %d of %d MHz") % [now.get("clock_mhz", 0), now["clock_max_mhz"]])
	if int(now.get("load_percent", -1)) >= 0:
		chips.append(Localization.t("Processor usage: %d%%") % now["load_percent"])
	if float(now.get("memory_total_gb", 0.0)) > 0.0:
		chips.append(Localization.t("Memory in use: %.1f of %.1f GB") % [now.get("memory_used_gb", 0.0), now["memory_total_gb"]])

	# The session's coolest and hottest for each part on its own line (one pair
	# for whichever sensor is hottest would mix the processor's figures with
	# the graphics chip's).
	# Written as a range with the Temperatures panel's own words, so no new
	# text needs translating.
	var session: Array[String] = []
	var ranges: Dictionary = now.get("ranges", {})
	for part in [["gpu", "Graphics chip: %d °C"], ["cpu", "Processor: %d °C"], ["memory", "Memory: %d °C"], ["battery", "Battery: %d °C"]]:
		if ranges.has(part[0]):
			session.append(Localization.t(part[1]).replace("%d", "%d–%d") % [roundi(ranges[part[0]][0]), roundi(ranges[part[0]][1])])
	if float(now.get("session_watts", -1.0)) >= 0.0:
		session.append(Localization.t("Average power: %.1f W over %d min") % [now["session_watts"], int(now.get("session_minutes", 0))])

	# No note under the panels.
	return {"temps": temps, "power": power, "chips": chips, "session": session}

## "graphics chip", "processor" or "graphics chip and processor".
static func slowed_parts(cpu: bool, gpu: bool) -> String:
	if cpu and gpu:
		return Localization.t("graphics chip and processor")
	return Localization.t("graphics chip") if gpu else Localization.t("processor")

## The heat popup: what helps, by whether the headset's own AI 3D
## model is running (with Meteor or none, and with the color camera, whose
## Camera FPS Limit already holds 90, the frame rate).
static func heat_warning_text(on_headset_3d: bool) -> String:
	if on_headset_3d:
		return Localization.t("The headset is slowing down to cool off.\nLowering the AI 3D quality can help keep things smooth while it cools.")
	return Localization.t("The headset is slowing down to cool off.\nLowering the frame rate can help keep things smooth while it cools.")

## Processor load from two readings of /proc/stat's first line: percent busy.
static func load_percent(before: PackedInt64Array, after: PackedInt64Array) -> int:
	if before.size() < 4 or after.size() != before.size():
		return -1
	var total := 0
	var idle := 0
	for i in after.size():
		var d := after[i] - before[i]
		total += d
		if i == 3 or i == 4: # idle, iowait
			idle += d
	if total <= 0:
		return -1
	return clampi(roundi(100.0 * float(total - idle) / float(total)), 0, 100)

## "cpu  4705 0 1381 ..." -> the numbers.
static func parse_stat_line(line: String) -> PackedInt64Array:
	var out := PackedInt64Array()
	var parts := line.split(" ", false)
	if parts.is_empty() or parts[0] != "cpu":
		return out
	for i in range(1, parts.size()):
		if parts[i].is_valid_int():
			out.append(parts[i].to_int())
	return out

## /proc/meminfo -> [used GB, total GB], or [] when unreadable.
static func memory_gb(meminfo: String) -> Array:
	var total := -1.0
	var available := -1.0
	for line in meminfo.split("\n"):
		var parts := line.split(" ", false)
		if parts.size() < 2:
			continue
		if parts[0] == "MemTotal:":
			total = parts[1].to_float()
		elif parts[0] == "MemAvailable:":
			available = parts[1].to_float()
	if total <= 0.0 or available < 0.0:
		return []
	var gib := 1024.0 * 1024.0
	return [(total - available) / gib, total / gib]

## Hours left: energy in the battery over the power drawn; -1 when it can't be said.
static func hours_left(on_battery: bool, energy_wh: float, watts: float) -> float:
	if not on_battery or energy_wh <= 0.0 or watts < 1.0:
		return -1.0
	return energy_wh / watts
