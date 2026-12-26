class_name FrameNetworkWatch
extends RefCounted

## Steam Frame: what the headset's own network link looks like, for the log.
##
## Why: a stream can end because nothing passes between the headset and the
## PC for minutes while both are running. Nightfall's log and the PC's can
## show that it happened but not where: the headset's Wi-Fi, the access point,
## or the PC's side. These lines answer that, from what the headset's system
## already keeps:
##
## - is the Wi-Fi link up, and how strong is the signal;
## - how many packets arrive and leave each second. A home network always
##   carries a trickle of announcements, so "nothing arriving" means the
##   headset's own link is dead, and "a trickle arriving, the PC silent" means
##   the fault is past the headset;
## - did the PC (or the router, when the PC is reached through it) answer when
##   the headset last looked for it;
## - which band the Wi-Fi is on and whether the headset has moved to another
##   access point since the stream began.
##
## Nothing here names a network or shows an address: not the PC's, not the
## router's, not an access point's. Addresses are read to pick the right lines
## out of the system's tables and go no further.
##
## Two more things:
##
## - while a stream's picture has stopped, a line every second. A roam of the
##   Wi-Fi from one access point to another can leave several seconds of
##   nothing; a line a minute could not say whether the Wi-Fi was dead until
##   then or had been back for a while with the old stream failing to pick
##   up; a line a second can.
## - the wireless adapter's own link. The headset is the access point there
##   and the PC's adapter the device that joins, so the headset has the
##   figures: signal, speed, packets retried and given up on. (The adapter's
##   address is in the same answer and is not kept.)

const NET_ROOT := "/sys/class/net"
const ROUTES := "/proc/net/route"
const NEIGHBOURS := "/proc/net/arp"
const WIRELESS := "/proc/net/wireless"

## A line this often while a stream runs and all is well.
const QUIET_SECONDS := 60.0
## And this often from the moment a stream is lost until one runs again.
const TROUBLE_SECONDS := 5.0
## The access point is asked about (a short program run) this often in trouble.
const LINK_DETAILS_SECONDS := 30.0
## Trouble that lasts longer than this is a headset left alone.
const TROUBLE_MAX_SECONDS := 900.0
## The picture counts as stopped in a second with no more frames than this
## (a stream is 72 to 144 a second; a frame or two can straggle in).
const STALLED_FRAMES := 2
## A stopped picture gets a line a second for this long, then is left alone
## until it has moved again: a PC showing a still screen may send nothing.
const STALL_MAX_LINES := 40
## The wireless adapter's link on the headset (its own access point).
const ADAPTER_IFACE := "wlanap"

## "192.168.1.20" -> a number; -1 for anything that isn't four numbers.
static func ip_number(text: String) -> int:
	var parts := text.strip_edges().split(".")
	if parts.size() != 4:
		return -1
	var number := 0
	for part in parts:
		if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return -1
		number = number * 256 + int(part)
	return number

## The route table writes addresses as hex with the bytes back to front.
static func _table_number(hex: String) -> int:
	if hex.length() != 8 or not hex.is_valid_hex_number():
		return -1
	var value := hex.hex_to_int()
	return ((value & 0xff) << 24) | ((value & 0xff00) << 8) | ((value >> 8) & 0xff00) | ((value >> 24) & 0xff)

static func _address_text(number: int) -> String:
	return "%d.%d.%d.%d" % [(number >> 24) & 0xff, (number >> 16) & 0xff, (number >> 8) & 0xff, number & 0xff]

static func _bits(mask: int) -> int:
	var count := 0
	for bit in 32:
		if mask & (1 << bit):
			count += 1
	return count

## How the system would reach `ip`, from the text of /proc/net/route:
## { "iface": "wlan0", "next": the address it will look for on that link }.
## `next` is `ip` itself when the PC is on the same network, the router's
## when it is not. Empty when there is no route (or `ip` isn't an address).
static func route_for(ip: String, routes_text: String) -> Dictionary:
	var wanted := ip_number(ip)
	if wanted < 0:
		return {}
	var best := {}
	var best_bits := -1
	var best_metric := 0
	for line in routes_text.split("\n").slice(1):
		var cells := line.split("\t", false)
		if cells.size() < 8:
			continue
		var destination := _table_number(cells[1].strip_edges())
		var gateway := _table_number(cells[2].strip_edges())
		var mask := _table_number(cells[7].strip_edges())
		if destination < 0 or gateway < 0 or mask < 0 or (wanted & mask) != destination:
			continue
		var bits := _bits(mask)
		var metric := int(cells[6])
		if bits > best_bits or (bits == best_bits and metric < best_metric):
			best_bits = bits
			best_metric = metric
			best = {"iface": cells[0].strip_edges(), "next": ip if gateway == 0 else _address_text(gateway), "through_router": gateway != 0}
	return best

## Whether `ip` answered when the system last looked for it on the link, from
## the text of /proc/net/arp: "answered", "no answer" or "not looked for".
static func neighbour_state(ip: String, neighbours_text: String) -> String:
	for line in neighbours_text.split("\n").slice(1):
		var cells := line.split(" ", false)
		if cells.size() >= 3 and cells[0] == ip:
			return "answered" if (cells[2].hex_to_int() & 0x2) != 0 else "no answer"
	return "not looked for"

## The nodes (access points) of the network the headset is on, from
## `nmcli -t -f IN-USE,BSSID,SSID,FREQ,SIGNAL device wifi list`: an Array of
## { "in_use", "bssid", "ssid", "mhz", "signal" } (signal on NetworkManager's
## 0-100 scale), only rows with the in-use row's network name; [] when no row
## is in use. Addresses and names are kept only to ask for a move; the log
## never shows them (describe_nodes()).
static func wifi_nodes(nmcli_text: String) -> Array:
	var rows := []
	var in_use_ssid := ""
	var found := false
	for raw in nmcli_text.split("\n", false):
		var cells := _terse_cells(raw.strip_edges(false, true))
		if cells.size() < 5:
			continue
		var row := {"in_use": cells[0].strip_edges() == "*", "bssid": cells[1], "ssid": cells[2],
			"mhz": cells[3].strip_edges().split(" ", false)[0].to_int() if not cells[3].strip_edges().is_empty() else 0,
			"signal": cells[4].strip_edges().to_int()}
		rows.append(row)
		if row["in_use"] and not found:
			found = true
			in_use_ssid = row["ssid"]
	if not found or in_use_ssid.is_empty():
		return []
	var nodes := []
	for row in rows:
		if row["ssid"] == in_use_ssid:
			nodes.append(row)
	return nodes

## nmcli's terse fields: split on ":", with "\:" and "\\" for those characters.
static func _terse_cells(line: String) -> PackedStringArray:
	var cells := PackedStringArray()
	var cell := ""
	var i := 0
	while i < line.length():
		var ch := line[i]
		if ch == "\\" and i + 1 < line.length():
			cell += line[i + 1]
			i += 2
			continue
		if ch == ":":
			cells.append(cell)
			cell = ""
		else:
			cell += ch
		i += 1
	cells.append(cell)
	return cells

## The node to move to: the strongest other node in the same band as the one
## in use, if it is at least `margin` stronger (NetworkManager's scale); {}
## otherwise.
static func stronger_node(nodes: Array, margin: int) -> Dictionary:
	var current := {}
	for node in nodes:
		if node["in_use"]:
			current = node
	if current.is_empty():
		return {}
	var best := {}
	for node in nodes:
		if node["in_use"] or node["bssid"] == current["bssid"]:
			continue
		if (int(node["mhz"]) >= 5000) != (int(current["mhz"]) >= 5000):
			continue
		if best.is_empty() or int(node["signal"]) > int(best["signal"]):
			best = node
	if best.is_empty() or int(best["signal"]) < int(current["signal"]) + margin:
		return {}
	return best

## The nodes of the network in use that the system hears by itself, from
## `iw dev <iface> scan dump` (asks for no scan): an Array of { "in_use",
## "bssid", "mhz", "dbm", "age_ms" }; [] when the node in use isn't there.
static func heard_nodes(iw_text: String) -> Array:
	var rows := []
	var ssid := ""
	for block in ("\n" + iw_text).split("\nBSS ", false):
		var row := {"in_use": block.get_slice("\n", 0).contains("associated"), "bssid": block.left(17).to_lower(), "ssid": "", "mhz": 0, "dbm": 0, "age_ms": -1}
		for raw in block.split("\n").slice(1):
			var line := raw.strip_edges()
			if line.begins_with("freq:"):
				row["mhz"] = int(line.trim_prefix("freq:").strip_edges().to_float())
			elif line.begins_with("signal:"):
				row["dbm"] = roundi(line.trim_prefix("signal:").strip_edges().to_float())
			elif line.begins_with("last seen:") and line.contains("ms ago"):
				row["age_ms"] = line.trim_prefix("last seen:").strip_edges().to_int()
			elif raw.begins_with("\tSSID: ") and row["ssid"] == "":
				row["ssid"] = raw.trim_prefix("\tSSID: ")
		rows.append(row)
		if row["in_use"]:
			ssid = row["ssid"]
	return [] if ssid.is_empty() else rows.filter(func(r): return r["ssid"] == ssid)

## The strongest other node in the same band, heard in the last 15 s and at
## least `margin_db` stronger than the one in use; {} otherwise.
const HEARD_FRESH_MS := 15000
static func stronger_heard(nodes: Array, margin_db: int) -> Dictionary:
	var here := {}
	for node in nodes:
		if node["in_use"]:
			here = node
	var best := {}
	for node in nodes:
		if here.is_empty() or node["in_use"] or node["dbm"] == 0 or not (node["age_ms"] >= 0 and node["age_ms"] <= HEARD_FRESH_MS):
			continue
		if (node["mhz"] >= 5000) == (here["mhz"] >= 5000) and node["dbm"] >= here["dbm"] + margin_db and (best.is_empty() or node["dbm"] > best["dbm"]):
			best = node
	return best

static func describe_heard(nodes: Array, pick: Dictionary, margin_db: int) -> String:
	var parts := PackedStringArray()
	for node in nodes:
		parts.append("%s%d dBm at %d MHz %.1f s ago" % ["this one " if node["in_use"] else "", node["dbm"], node["mhz"], node["age_ms"] / 1000.0])
	var verdict := "none of the others is %d dB stronger" % margin_db
	if nodes.size() < 2:
		verdict = "no other node"
	elif not pick.is_empty():
		verdict = "%d dBm is clearly stronger" % pick["dbm"]
	return "nodes heard without a scan: %s; %s" % ["none" if parts.is_empty() else ", ".join(parts), verdict]

## Seconds until the next automatic scan, after this many in a row that found
## no better node: a scan can hold the picture for seconds, and in a home with
## one router there is nothing to find.
const RESCAN_WAITS := [20, 60, 180, 300]
static func rescan_wait(found_nothing: int) -> int:
	return RESCAN_WAITS[clampi(found_nothing, 0, RESCAN_WAITS.size() - 1)]

## The log line for wifi_nodes(), without addresses or the network's name.
static func describe_nodes(nodes: Array) -> String:
	if nodes.is_empty():
		return "scan results: no node of the network in use is listed"
	var here := ""
	var others := PackedStringArray()
	for node in nodes:
		var text := "%d at %d MHz" % [int(node["signal"]), int(node["mhz"])]
		if node["in_use"] and here.is_empty():
			here = text
		else:
			others.append(text)
	return "scan found %d node%s of this network (signal on NetworkManager's 0-100 scale): this one %s; %s" % [
		nodes.size(), "" if nodes.size() == 1 else "s", here,
		"no other" if others.is_empty() else "other%s %s" % ["" if others.size() == 1 else "s", ", ".join(others)]]

## Signal strength in dBm for `iface` from the text of /proc/net/wireless;
## 0 when the system doesn't keep that file or the link isn't listed.
static func signal_dbm(iface: String, wireless_text: String) -> int:
	for line in wireless_text.split("\n"):
		var cells := line.strip_edges().split(" ", false)
		if cells.size() >= 4 and cells[0] == iface + ":":
			return int(cells[3].trim_suffix("."))
	return 0

## What `iw dev <iface> link` printed, without the access point's address or
## the network's name: { "connected", "mhz", "dbm", "mbit", "point" }. `point`
## is kept only to notice a move to another access point; it is never logged.
static func link_details(iw_text: String) -> Dictionary:
	var details := {"connected": false, "mhz": 0, "dbm": 0, "mbit": 0.0, "point": ""}
	for raw in iw_text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("Connected to "):
			details["connected"] = true
			details["point"] = line.split(" ", false)[2]
		elif line.begins_with("freq:"):
			details["mhz"] = int(line.trim_prefix("freq:").strip_edges())
		elif line.begins_with("signal:"):
			details["dbm"] = int(line.trim_prefix("signal:").strip_edges())
		elif line.begins_with("tx bitrate:"):
			details["mbit"] = float(line.trim_prefix("tx bitrate:").strip_edges())
	return details

## What `iw dev wlanap station dump` printed, without the adapter's address:
## { "joined": how many devices, and for the first of them "dbm", "tx_mbit",
## "rx_mbit" (the headset sending and receiving), "retries" and "failed"
## (packets sent again, and given up on, since it joined), "quiet_ms" (how
## long since it was last heard) }.
static func station_details(iw_text: String) -> Dictionary:
	var details := {"joined": 0, "dbm": 0, "tx_mbit": 0.0, "rx_mbit": 0.0, "retries": 0, "failed": 0, "quiet_ms": 0}
	# The Frame's driver prints "signal: 0 dBm" always and the real figure
	# under "avg ack signal" / "last ack signal": how strongly the headset
	# hears the PC's adapter answer.
	var ack_avg := 0
	var ack_last := 0
	for raw in iw_text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("Station "):
			details["joined"] += 1
			continue
		if details["joined"] != 1:
			continue
		var cut := line.find(":")
		if cut < 0:
			continue
		# The first word after the colon: "-47 [-49, -51] dBm" is -47.
		var words := line.substr(cut + 1).strip_edges().split(" ", false)
		if words.is_empty():
			continue
		var value := words[0]
		match line.left(cut):
			"signal":
				details["dbm"] = int(value)
			"tx bitrate":
				details["tx_mbit"] = float(value)
			"rx bitrate":
				details["rx_mbit"] = float(value)
			"tx retries":
				details["retries"] = int(value)
			"tx failed":
				details["failed"] = int(value)
			"inactive time":
				details["quiet_ms"] = int(value)
			"avg ack signal":
				ack_avg = int(value)
			"last ack signal":
				ack_last = int(value)
	if details["dbm"] == 0:
		details["dbm"] = ack_avg if ack_avg != 0 else ack_last
	return details

## What the system printed, for the log, once: every address taken out, the
## first device's lines only, on one line. The first headset logs read
## "signal 0 dBm" and no retried packets where the adapter was plainly
## working, so either the driver gives no such figures or words them
## otherwise; this shows which.
static func station_dump_for_log(iw_text: String) -> String:
	var address := RegEx.new()
	address.compile("([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}")
	var kept := PackedStringArray()
	var stations := 0
	for raw in iw_text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("Station "):
			stations += 1
		if line.is_empty() or stations != 1:
			continue
		kept.append(address.sub(line, "(address)", true).replace("\t", " "))
		if kept.size() >= 40:
			break
	return " | ".join(kept)

## The adapter's link as a sentence. `before` is the reading before this one
## (empty for the first), for the packets retried and given up on since.
static func describe_stations(now: Dictionary, before: Dictionary) -> String:
	if int(now.get("joined", 0)) == 0:
		return "adapter link: nothing has joined (the PC's adapter is not connected to the headset)"
	var text := "adapter link: signal %s, sending at %d Mbit/s, receiving at %d" % [
		"%d dBm" % now["dbm"] if now["dbm"] != 0 else "not reported", roundi(now["tx_mbit"]), roundi(now["rx_mbit"])]
	# Only from a driver that counts them: the Frame's prints 0 for both, always,
	# and "0 packets sent again" would read as a clean link.
	if int(before.get("joined", 0)) > 0 and now["retries"] >= before["retries"] and now["failed"] >= before["failed"] \
			and now["retries"] + now["failed"] > 0:
		text += "; since the last look %d packets sent again, %d given up on" % [
			now["retries"] - before["retries"], now["failed"] - before["failed"]]
	if now["quiet_ms"] >= 1000:
		text += "; not heard for %.1f s" % (now["quiet_ms"] / 1000.0)
	if int(now["joined"]) > 1:
		text += " (%d devices joined; figures for the first)" % int(now["joined"])
	return text

static func band(mhz: int) -> String:
	if mhz >= 5925:
		return "6 GHz"
	if mhz >= 4900:
		return "5 GHz"
	if mhz >= 2400:
		return "2.4 GHz"
	return "unknown band"

## One reading as a sentence. `before` is the reading `seconds` earlier (empty
## for the first), from which the packets a second are worked out.
static func describe(now: Dictionary, before: Dictionary, seconds: float) -> String:
	if now.is_empty():
		return "no route to the PC: the headset has no network that leads to it"
	var text := "%s: %s" % [now["iface"], "connected" if now["up"] else "not connected"]
	if now["dbm"] != 0:
		text += ", signal %d dBm" % now["dbm"]
	if not before.is_empty() and before.get("iface", "") == now["iface"] and seconds > 0.0:
		text += "; %d packets a second arriving, %d leaving" % [
			roundi(maxf(now["rx"] - before["rx"], 0.0) / seconds), roundi(maxf(now["tx"] - before["tx"], 0.0) / seconds)]
	text += "; the %s: %s" % ["router (the PC is reached through it)" if now["through_router"] else "PC", now["neighbour"]]
	return text

static func describe_link(details: Dictionary, point_at_start: String) -> String:
	if not details["connected"]:
		return "access point: none (the Wi-Fi is not joined to a network)"
	var text := "access point: %s band (%d MHz), signal %d dBm, sending at %d Mbit/s" % [
		band(details["mhz"]), details["mhz"], details["dbm"], roundi(details["mbit"])]
	if not point_at_start.is_empty():
		text += "; " + ("the same one as when the stream began" if details["point"] == point_at_start else "NOT the one the stream began on")
	return text

# --- the part that reads the headset -------------------------------------

var _before := {}
var _since_line := 0.0
var _since_details := 0.0
var _trouble_for := -1.0
var _point_at_start := ""
var _details_unavailable := false
var _watching := false
# The adapter's link: the reading before, and whether the question can be asked.
var _stations_before := {}
var _stations_unavailable := false
# What the system prints, kept from the first answer that names a device
# until it has been logged (once in a run of the app).
var _stations_raw := ""
var _stations_raw_logged := false
# A stopped picture: for how many seconds now, and whether its lines ran out.
var _stalled_for := 0

## The text of one of the system's small tables. Read in pieces until the
## end: the files under /proc report a length of zero, so asking for "the
## whole file" returns nothing.
static func file_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var bytes := PackedByteArray()
	while bytes.size() < 1048576:
		var piece := file.get_buffer(16384)
		if piece.is_empty():
			break
		bytes.append_array(piece)
	return bytes.get_string_from_utf8()

func _read(host: String) -> Dictionary:
	var route := route_for(host, file_text(ROUTES))
	if route.is_empty():
		return {}
	var folder := NET_ROOT.path_join(route["iface"])
	route["up"] = file_text(folder.path_join("operstate")).strip_edges() == "up"
	route["rx"] = float(file_text(folder.path_join("statistics/rx_packets")))
	route["tx"] = float(file_text(folder.path_join("statistics/tx_packets")))
	route["dbm"] = signal_dbm(route["iface"], file_text(WIRELESS))
	route["neighbour"] = neighbour_state(route["next"], file_text(NEIGHBOURS))
	return route

## `iw` runs on a worker thread: starting a program from a large process
## takes time, and on the main thread it would hold a frame for tens of
## milliseconds. Its answers come back a moment later,
## as lines of their own (take_finished()), each with the lead it was asked
## with.
static func _run_iw(arguments: Array, into: Dictionary) -> void:
	var output := []
	# Steam's library paths confuse system programs; see FrameDisplayRate.
	var code := OS.execute("/usr/bin/env", ["-u", "LD_LIBRARY_PATH", "-u", "LD_PRELOAD", "timeout", "2", "iw"] + arguments, output)
	into["code"] = code
	into["text"] = str(output[0]) if not output.is_empty() else ""

var _asks: Array = []

## The stream's Wi-Fi signal in dBm for the weak-signal check, from
## `iw dev <iface> link` (on the Frame /proc/net/wireless has no
## reading). 0 until an answer with a signal has come back, and while
## not connected. `signal_answers` counts the answers, signal or not.
var signal_now_dbm := 0
var signal_answers := 0

## Asks `iw` for the signal on a worker thread; the answer lands in
## signal_now_dbm a moment later (through take_finished()).
func ask_signal(iface: String) -> void:
	if iface.is_empty():
		return
	_ask("signal", ["dev", iface, "link"], "")

func _signal_from(code: int, text: String) -> void:
	signal_answers += 1
	var details := link_details(text) if code == 0 else {}
	signal_now_dbm = int(details.get("dbm", 0)) if bool(details.get("connected", false)) else 0

## Asks `iw` on a worker thread; `kind` is "link", "link-start", "adapter" or
## "signal".
## One ask of a kind at a time: a second while one is out is dropped.
func _ask(kind: String, arguments: Array, lead: String) -> void:
	for a in _asks:
		if a["kind"] == kind:
			return
	var into := {}
	var task := WorkerThreadPool.add_task(_run_iw.bind(arguments, into))
	_asks.append({"kind": kind, "task": task, "into": into, "lead": lead})

## Every frame: the lines from `iw` answers that have come back.
func take_finished() -> PackedStringArray:
	var lines := PackedStringArray()
	var still: Array = []
	for a in _asks:
		if not WorkerThreadPool.is_task_completed(a["task"]):
			still.append(a)
			continue
		WorkerThreadPool.wait_for_task_completion(a["task"])
		var into: Dictionary = a["into"]
		var text := ""
		if a["kind"] == "adapter":
			text = _adapter_text(int(into.get("code", -1)), str(into.get("text", "")))
			if not text.is_empty():
				lines.append(a["lead"] + text)
			var raw := take_adapter_raw()
			if not raw.is_empty():
				lines.append(raw)
		elif a["kind"] == "signal":
			_signal_from(int(into.get("code", -1)), str(into.get("text", "")))
		else:
			text = _link_text(int(into.get("code", -1)), str(into.get("text", "")), a["kind"] == "link-start")
			if not text.is_empty():
				lines.append(a["lead"] + text)
	_asks = still
	return lines

func _link_line(iface: String, starting: bool, lead: String = "") -> void:
	if _details_unavailable or iface.is_empty():
		return
	_ask("link-start" if starting else "link", ["dev", iface, "link"], lead)

func _link_text(code: int, text: String, starting: bool) -> String:
	if _details_unavailable:
		return ""
	if code != 0 or text.is_empty():
		_details_unavailable = true
		return "access point details not available on this system (the 'iw' program did not run)"
	var details := link_details(text)
	if starting:
		_point_at_start = details["point"]
	return describe_link(details, "" if starting else _point_at_start)

## Asks `iw` for the adapter's link, like _link_line().
func adapter_line(lead: String = "") -> void:
	if _stations_unavailable:
		return
	_ask("adapter", ["dev", ADAPTER_IFACE, "station", "dump"], lead)

func _adapter_text(code: int, text: String) -> String:
	if _stations_unavailable:
		return ""
	if code != 0 or text.is_empty():
		_stations_unavailable = true
		return "adapter link: figures not available on this system ('iw dev %s station dump' did not run)" % ADAPTER_IFACE
	var details := station_details(text)
	var described := describe_stations(details, _stations_before)
	_stations_before = details
	if not _stations_raw_logged and int(details["joined"]) > 0:
		_stations_raw_logged = true
		_stations_raw = station_dump_for_log(text)
	return described

## The line that shows what the system prints for the adapter's link; "" once
## it has been given out (or before there is one).
func take_adapter_raw() -> String:
	var raw := _stations_raw
	_stations_raw = ""
	return "" if raw.is_empty() else "adapter link, as the system prints it (addresses removed): " + raw

## Once a second while a stream runs, with the video frames shown in that
## second: the lines for a picture that has stopped (and one when it moves
## again), none otherwise.
func video_second(frames: int, host: String) -> PackedStringArray:
	if not _watching:
		return PackedStringArray()
	if frames > STALLED_FRAMES:
		if _stalled_for == 0:
			return PackedStringArray()
		var back := _lines(host, "picture moving again after %d s; " % _stalled_for)
		_stalled_for = 0
		return back
	_stalled_for += 1
	if _stalled_for > STALL_MAX_LINES:
		return PackedStringArray()
	var lines := _lines(host, "picture stopped for %d s; " % _stalled_for)
	_link_line(_before.get("iface", ""), false, "picture stopped for %d s: " % _stalled_for)
	adapter_line("picture stopped for %d s: " % _stalled_for)
	if _stalled_for == STALL_MAX_LINES:
		lines.append("picture still stopped; no more of these lines until it has moved")
	return lines

## A stream has just started to `host`: one line now, then quietly.
func stream_started(host: String) -> PackedStringArray:
	_trouble_for = -1.0
	_watching = ip_number(host) >= 0
	if not _watching:
		return PackedStringArray(["not watched: the PC is not reached by a plain four-number address"])
	_since_line = 0.0
	_before = _read(host)
	var lines := PackedStringArray(["stream started; " + describe(_before, {}, 0.0)])
	_link_line(_before.get("iface", ""), true)
	_stalled_for = 0
	_stations_before = {}
	adapter_line()
	return lines

## A stream has just ended without being asked to.
func stream_lost(host: String) -> PackedStringArray:
	if not _watching:
		return PackedStringArray()
	_trouble_for = 0.0
	_since_details = 0.0
	var lines := _lines(host, "stream lost; ")
	_link_line(_before.get("iface", ""), false)
	return lines

func _lines(host: String, lead: String) -> PackedStringArray:
	var now := _read(host)
	var text := lead + describe(now, _before, _since_line)
	_before = now
	_since_line = 0.0
	return PackedStringArray([text])

## Every frame; returns the lines to log (mostly none).
func tick(delta: float, streaming: bool, host: String) -> PackedStringArray:
	if not _watching:
		return PackedStringArray()
	_since_line += delta
	var in_trouble := _trouble_for >= 0.0
	if in_trouble:
		_trouble_for += delta
		_since_details += delta
		if _trouble_for > TROUBLE_MAX_SECONDS:
			_trouble_for = -1.0
			return PackedStringArray()
	elif not streaming:
		return PackedStringArray()
	if _since_line < (TROUBLE_SECONDS if in_trouble else QUIET_SECONDS):
		return PackedStringArray()
	var lines := _lines(host, "")
	if not in_trouble:
		# The quiet minute's line: the adapter's link with it (a moment later).
		adapter_line()
	if in_trouble and _since_details >= LINK_DETAILS_SECONDS:
		_since_details = 0.0
		_link_line(_before.get("iface", ""), false)
	return lines
