class_name FramePerfLog
extends RefCounted
## Steam Frame: [PERF] every 5 seconds, for performance tests, beside
## [STATS] and [FRAME-COST] (once a second) and the room-view helper's
## [COMPOSITOR] lines (SteamVR's frame record). It adds what those don't
## carry: the processor's clocks (against their top, to show throttling),
## the headset battery and its draw, the stream's own figures for the last
## 5 seconds, the display rate in use and what is being drawn. A handful of
## small system files every 5 s, read on the main thread (each is a few
## bytes), so it costs nothing a frame.

var power_root := "/sys/class/power_supply"
var cpufreq_root := "/sys/devices/system/cpu/cpufreq"
var _battery := ""
var _policies: PackedStringArray = []
var _set_up := false
var _rails: Array = []

static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	# /sys files claim a length (4096) they don't have, so reading "all of it"
	# came back empty on the Frame (clocks and battery "unreadable").
	# One line is all there is, as FrameSystemStats reads them.
	var s := f.get_line().strip_edges()
	f.close()
	return s

func _setup() -> void:
	_set_up = true
	for name in DirAccess.get_directories_at(power_root) + DirAccess.get_files_at(power_root):
		if _read("%s/%s/type" % [power_root, name]) == "Battery" and _read("%s/%s/scope" % [power_root, name]) != "Device":
			_battery = "%s/%s" % [power_root, name]
			break
	for name in DirAccess.get_directories_at(cpufreq_root):
		if name.begins_with("policy"):
			_policies.append("%s/%s" % [cpufreq_root, name])
	_policies.sort()
	# The power monitor's rails (as the Headset page): the whole headset's
	# draw, also while plugged in, when the battery's figure is the charging.
	if power_root == "/sys/class/power_supply":
		_rails = FramePowerWatch.find_rails()

## "processor clocks 1.8/2.4/2.9 of 2.0/2.8/3.2 GHz"
func cpu_clocks() -> String:
	var now: Array[String] = []
	var top: Array[String] = []
	for p in _policies:
		var cur := _read(p + "/scaling_cur_freq")
		var mx := _read(p + "/cpuinfo_max_freq")
		if cur.is_valid_int() and mx.is_valid_int():
			now.append("%.1f" % (cur.to_float() / 1.0e6))
			top.append("%.1f" % (mx.to_float() / 1.0e6))
	if now.is_empty():
		return "processor clocks unreadable"
	return "processor clocks %s of %s GHz" % ["/".join(now), "/".join(top)]

## "battery 74%, discharging, drawing 9.8 W"
func battery() -> String:
	if _battery == "":
		return "battery unreadable"
	var parts: Array[String] = []
	var cap := _read(_battery + "/capacity")
	parts.append("battery %s%%" % cap if cap.is_valid_int() else "battery ?%")
	var status := _read(_battery + "/status")
	if status != "":
		parts.append(status.to_lower())
	var watts := -1.0
	var p := _read(_battery + "/power_now")
	if p.is_valid_int():
		watts = absf(p.to_float()) / 1.0e6
	else:
		var i := _read(_battery + "/current_now")
		var v := _read(_battery + "/voltage_now")
		if i.is_valid_int() and v.is_valid_int():
			watts = absf(i.to_float() * v.to_float()) / 1.0e12
	if watts >= 0.0:
		parts.append("battery %.1f W" % watts)
	if not _rails.is_empty():
		var r: Dictionary = FramePowerWatch.read_rails(_rails)
		var bits: Array[String] = []
		for k in ["total", "cpu", "gpu", "ai"]:
			if float(r.get(k, -1.0)) >= 0.0:
				bits.append("%s %.1f" % [k, float(r[k])])
		if not bits.is_empty():
			parts.append("power monitor %s W" % " / ".join(bits))
	return ", ".join(parts)

## The stream's figures from the native client's counters for the window
## (they are taken, so not with the stats overlay on: it takes them itself).
static func stream(stats: Dictionary, bitrate_kbps: int) -> String:
	if stats.is_empty():
		return "stream: no figures"
	var s := maxf(float(stats.get("elapsed_us", 0)) / 1.0e6, 0.001)
	var total := int(stats.get("total_frames", 0))
	var received := int(stats.get("received_frames", 0))
	var parts: Array[String] = [
		"stream %.0f fps sent, %.0f received, %.0f shown" % [total / s, received / s, int(stats.get("rendered_frames", 0)) / s],
		"%.2f%% lost on the network" % (100.0 * int(stats.get("network_lost_frames", 0)) / maxi(total, 1)),
		"decode %.2f ms" % (float(stats.get("decode_time_us", 0)) / 1000.0 / maxi(received, 1)),
		"decoder queue drops %d" % int(stats.get("decoder_queue_drops", 0)),
		"latency %d ms (variance %d)" % [int(stats.get("network_latency_ms", 0)), int(stats.get("network_variance_ms", 0))],
		"bitrate set %d Mbit/s" % roundi(bitrate_kbps / 1000.0),
	]
	for k in stats:
		if String(k).contains("byte"):
			parts.append("%s %.1f Mbit/s" % [k, float(stats[k]) * 8.0 / 1.0e6 / s])
	return ", ".join(parts)

func line(stream_part: String, display_hz: float, scene: String) -> String:
	if not _set_up:
		_setup()
	return "[PERF] %s | display %.0f Hz | %s | %s | %s | %s" % [
		Time.get_time_string_from_system(), display_hz, cpu_clocks(), battery(), stream_part, scene]
