class_name FrameConnection
extends RefCounted

## Steam Frame: the Connection page and the signal icon that opens it.
##
## The icon sits beside the Advanced Settings gear. Its bars say how well the
## stream is getting through on whichever link is carrying it, not how strong
## the Wi-Fi is: with Multi-Link the Wi-Fi can be weak while the adapter
## carries everything, and bars that fell then would report a problem nobody
## has. The page says which PC the stream is from, whether it passes through
## Nightfall Frame Meteor, which link carries it, and each link's own figures.
##
## The PC's address and the Wi-Fi network's name are on the page only after
## its "Hold to Show Address" button has been held, and only for a few
## seconds. Neither is logged.
##
## This file is the part that can be tested without a headset: what the bars
## show and what the page says, from figures handed to it. FrameConnectionPanel
## reads the figures and draws.

const TONE_IDLE := "idle"   # no stream: the Wi-Fi's own signal, dimmed
const TONE_OK := "ok"
const TONE_WARN := "warn"   # a link the stream should have is missing
const TONE_BAD := "bad"     # frames are being lost badly, or no link at all

const MAX_BARS := 4
## Frames lost in the last ten seconds that take the bars down to 3, 2 and 1.
## (Set above the few frames a minute a Wi-Fi-only stream loses as a matter of
## course, so such a stream doesn't sit at two bars or one red one beside a
## strong signal.)
const LOST_FOR_THREE := 2
const LOST_FOR_TWO := 8
const LOST_FOR_ONE := 25

## "Switch Nodes" (AppSettings.node_switch_level): at this signal or weaker
## the weak-signal check in main.gd looks for a stronger node. It stops once
## the signal is NODE_HOLD_ABOVE better than that.
## "No Wide Scans" is a signal no link ever has: scans stay held for the whole stream.
## "Default" never switches either, and never holds scans. New choices go at
## the end: the setting is saved as the place in this list.
const NODE_OFF_DBM := -200
const NODE_LEVELS := [-67, -60, -55, NODE_OFF_DBM, NODE_OFF_DBM]
const NODE_LABELS := ["When Very Weak", "When Weak", "When Fair", "No Wide Scans", "Default"]
const NODE_STEAMOS := 4
const NODE_HOLD_ABOVE := 7

## The button's tooltip follows its setting: SteamOS changes nodes by itself
## whatever is picked here, which matters most for No Wide Scans. It comes
## back translated, with the signal in it.
static func node_level_tip(level: int) -> String:
	if level == NODE_STEAMOS:
		return Localization.t("SteamOS decides when to look for other Wi-Fi nodes and when to switch.")
	if NODE_LEVELS[level] == NODE_OFF_DBM:
		return Localization.t("Holds back wide scans during a stream, because they can freeze the picture.\nNightfall won't switch nodes. SteamOS still can, but it may take longer.")
	return Localization.t("Experimental: looks for a stronger node at %s or weaker, with a narrow scan first.\nOnly if that finds nothing better does it allow a wide scan, which can freeze the picture.") % ("%d dBm" % NODE_LEVELS[level])

static func node_level_text(level: int) -> String:
	return Localization.t("Switch Nodes: %s") % Localization.t(NODE_LABELS[level])

## Bars for a signal in dBm: 0 when there is no figure. Set for
## VR streaming, from the link speeds a Frame had in one home:
## about 865 Mbit/s at -50 or better, 430 to -55, 290 to -60, 215 to -65, 100
## to -70. NVIDIA asks 200 Mbit/s of real bandwidth for XR streaming, 100 at
## least (CloudXR, Network Setup), and a link carries about half its speed.
static func signal_bars(dbm: int) -> int:
	if dbm >= 0:
		return 0
	if dbm >= -50:
		return 4
	if dbm >= -55:
		return 3
	if dbm >= -60:
		return 2
	return 1

static func signal_word(dbm: int) -> String:
	match signal_bars(dbm):
		4: return Localization.t("strong")
		3: return Localization.t("good")
		2: return Localization.t("fair")
		1: return Localization.t("weak")
	return ""

## Which link carries the stream, from the packets that came over each in the
## last second: "both", "adapter", "wifi", or `before` when neither did.
## Without a second link in use everything is on Wi-Fi.
static func carrier(second_in_use: bool, wifi_packets: int, adapter_packets: int, before: String) -> String:
	if not second_in_use:
		return "wifi"
	if wifi_packets > 0 and adapter_packets > 0:
		return "both"
	if adapter_packets > 0:
		return "adapter"
	if wifi_packets > 0:
		return "wifi"
	return before

## What the icon shows: { "bars": 0..4, "tone" }.
## `info`: streaming, wifi_up, wifi_dbm, adapter_joined, adapter_dbm, carrier
## (see carrier()), lost_10s (frames lost in the last ten seconds), wants_adapter
## (Stream Connection is not "Wi-Fi only" and the stream passes through Meteor).
static func icon(info: Dictionary) -> Dictionary:
	var wifi_bars := signal_bars(int(info.get("wifi_dbm", 0)))
	var adapter_bars := signal_bars(int(info.get("adapter_dbm", 0)))
	if not bool(info.get("streaming", false)):
		if not bool(info.get("wifi_up", false)):
			return {"bars": 0, "tone": TONE_IDLE}
		return {"bars": wifi_bars if wifi_bars > 0 else MAX_BARS, "tone": TONE_IDLE}
	# A link with no signal figure is taken as fine: the frames decide.
	if wifi_bars == 0:
		wifi_bars = MAX_BARS
	if adapter_bars == 0:
		adapter_bars = MAX_BARS
	var bars := wifi_bars
	match String(info.get("carrier", "wifi")):
		"both": bars = maxi(wifi_bars, adapter_bars)
		"adapter": bars = adapter_bars
	var lost := int(info.get("lost_10s", 0))
	if lost >= LOST_FOR_ONE:
		bars = mini(bars, 1)
	elif lost >= LOST_FOR_TWO:
		bars = mini(bars, 2)
	elif lost >= LOST_FOR_THREE:
		bars = mini(bars, 3)
	var tone := TONE_OK
	if lost >= LOST_FOR_ONE:
		tone = TONE_BAD
	elif bool(info.get("wants_adapter", false)) and String(info.get("carrier", "wifi")) == "wifi":
		tone = TONE_WARN
	return {"bars": bars, "tone": tone}

static func tone_color(tone: String) -> Color:
	match tone:
		TONE_WARN: return StatusPalette.AMBER
		TONE_BAD: return StatusPalette.RED
		TONE_IDLE: return StatusPalette.NO_READING
	return StatusPalette.WHITE

static func _signal_text(dbm: int) -> String:
	return "%d dBm (%s)" % [dbm, signal_word(dbm)] if dbm < 0 else Localization.t("not reported")

## What a link is doing, after "Connected": said for each link so that
## "connected" is never read as "in use". Kept short: each is one line of
## half the page's width.
static func wifi_use(info: Dictionary) -> String:
	if not bool(info.get("wifi_up", false)):
		return Localization.t("Not connected")
	if not bool(info.get("streaming", false)):
		return Localization.t("Connected")
	if String(info.get("carrier", "wifi")) == "adapter":
		return Localization.t("Connected, on standby")
	return Localization.t("Connected, carrying the stream")

## The system goes on listing the PC's adapter for half a minute after it has
## gone (unplugged, or out of range), with a growing "not heard for". Past
## this long it is not called connected.
const ADAPTER_SILENT_MS := 5000
static func adapter_silent(info: Dictionary) -> bool:
	return bool(info.get("adapter_joined", false)) and int(info.get("adapter_quiet_ms", 0)) >= ADAPTER_SILENT_MS

static func adapter_use(info: Dictionary) -> String:
	if not bool(info.get("adapter_known", false)):
		return Localization.t("No figures yet")
	if not bool(info.get("adapter_joined", false)):
		return Localization.t("The PC's adapter is not connected to the headset")
	if adapter_silent(info):
		return Localization.t("Not heard from for %d s (unplugged or out of range?)") % (int(info.get("adapter_quiet_ms", 0)) / 1000)
	if not bool(info.get("streaming", false)):
		return Localization.t("Connected")
	if not bool(info.get("through_meteor", false)):
		return Localization.t("Connected, not used (this stream isn't through Meteor)")
	if not bool(info.get("wants_adapter", false)):
		return Localization.t("Connected, not used (Stream Connection is Wi-Fi only)")
	match String(info.get("carrier", "wifi")):
		"both", "adapter": return Localization.t("Connected, carrying the stream")
	return Localization.t("Connected, but nothing is arriving over it")

## One line across the page.
static func carrier_text(info: Dictionary) -> String:
	if not bool(info.get("streaming", false)):
		return ""
	if not bool(info.get("through_meteor", false)):
		return Localization.t("Carried by: Wi-Fi (the adapter's link needs Nightfall Frame Meteor on the PC)")
	match String(info.get("carrier", "wifi")):
		"both": return Localization.t("Carried by: Wi-Fi and the adapter together (each packet goes over both; the first copy to arrive is used)")
		"adapter": return Localization.t("Carried by: the wireless adapter (Wi-Fi takes over if it falters)")
	if bool(info.get("wants_adapter", false)):
		if bool(info.get("adapter_known", false)) and (not bool(info.get("adapter_joined", false)) or adapter_silent(info)):
			return Localization.t("Carried by: Wi-Fi alone (the PC's adapter is not connected)")
		return Localization.t("Carried by: Wi-Fi alone (nothing is arriving over the adapter)")
	return Localization.t("Carried by: Wi-Fi (Stream Connection is set to Wi-Fi only)")

## Why the icon shows what it shows, for the page: the bars are about the
## stream, so they can be low beside a strong signal.
static func icon_reason(info: Dictionary, shown: Dictionary) -> String:
	var bars := int(shown.get("bars", 0))
	var text := Localization.t("Signal icon: %d of %d bars") % [bars, MAX_BARS]
	if not bool(info.get("streaming", false)):
		return text + Localization.t(" (no stream: the Wi-Fi's own signal)")
	var lost := int(info.get("lost_10s", 0))
	if lost >= LOST_FOR_THREE:
		return text + Localization.t(", because %d frames were lost in the last 10 seconds") % lost
	if String(shown.get("tone", "")) == TONE_WARN:
		return text + Localization.t(", amber because only Wi-Fi is carrying the stream")
	if bars < MAX_BARS:
		return text + Localization.t(", from the signal of the link carrying the stream")
	return text + Localization.t(" (no frames lost in the last 10 seconds)") if lost == 0 else text

static func _speed(mbit: int) -> String:
	return "%d Mbit/s" % mbit if mbit > 0 else Localization.t("not reported")

## What the page shows: { "pc", "stream", "wifi", "adapter" } (lines each)
## and "carried" (one line, "" with no stream). More in `info` than icon()
## uses: host (the PC's name), through_meteor, link_mode (Stream Connection's
## name), video ("1920x1080 90 fps 80 Mbps"), delay_ms (-1: unknown),
## lost_60s, late_10s, late_60s, wifi_mhz, wifi_mbit, adapter_known, adapter_mbit.
static func sections(info: Dictionary) -> Dictionary:
	var streaming := bool(info.get("streaming", false))
	var host := String(info.get("host", ""))
	var pc := PackedStringArray()
	if streaming:
		pc.append(host if not host.is_empty() else Localization.t("Name not known"))
		pc.append(Localization.t("Through Nightfall Frame Meteor: %s") % Localization.t("yes" if bool(info.get("through_meteor", false)) else "no"))
	else:
		pc.append(Localization.t("Not streaming"))
		pc.append(Localization.t("Last PC: %s") % host if not host.is_empty() else Localization.t("No PC used yet"))
	pc.append(Localization.t("Stream Connection: %s") % String(info.get("link_mode", "")))
	var stream := PackedStringArray()
	if streaming:
		stream.append(String(info.get("video", "")))
		var delay := int(info.get("delay_ms", -1))
		stream.append(Localization.t("Network delay: %s") % ("%d ms" % delay if delay >= 0 else Localization.t("not known")))
		stream.append(Localization.t("Frames lost: %d in the last 10 s, %d in the last minute") % [int(info.get("lost_10s", 0)), int(info.get("lost_60s", 0))])
		stream.append(Localization.t("Frames late: %d in the last 10 s, %d in the last minute") % [int(info.get("late_10s", 0)), int(info.get("late_60s", 0))])
	else:
		stream.append(Localization.t("No stream is running"))
	var wifi := PackedStringArray([wifi_use(info)])
	if bool(info.get("wifi_up", false)):
		var mhz := int(info.get("wifi_mhz", 0))
		wifi.append(Localization.t("Band: %s") % (FrameNetworkWatch.band(mhz) if mhz > 0 else Localization.t("not reported")))
		wifi.append(Localization.t("Signal: %s") % _signal_text(int(info.get("wifi_dbm", 0))))
		wifi.append(Localization.t("Speed: %s") % _speed(int(info.get("wifi_mbit", 0))))
	var adapter := PackedStringArray([adapter_use(info)])
	# Not while it is silent: the system keeps its last signal and
	# speed then, which read as current. As for Wi-Fi when not connected.
	if bool(info.get("adapter_joined", false)) and not adapter_silent(info):
		adapter.append(Localization.t("Signal: %s") % _signal_text(int(info.get("adapter_dbm", 0))))
		adapter.append(Localization.t("Speed: %s") % _speed(int(info.get("adapter_mbit", 0))))
	return {"pc": pc, "stream": stream, "carried": carrier_text(info), "wifi": wifi, "adapter": adapter}

## The line shown for a few seconds after "Hold to Show Address" is held.
static func private_line(address: String, network: String) -> String:
	var parts := PackedStringArray()
	parts.append(Localization.t("PC address: %s") % (address if not address.is_empty() else Localization.t("none (not streaming)")))
	parts.append(Localization.t("Wi-Fi network: %s") % (network if not network.is_empty() else Localization.t("not known")))
	return "  •  ".join(parts)

## The network's name from what `iw dev <iface> link` printed; "" when it
## isn't joined to one. For private_line() only.
static func network_name(iw_text: String) -> String:
	for raw in iw_text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("SSID:"):
			return line.trim_prefix("SSID:").strip_edges()
	return ""

## The Wi-Fi's link name. `route_iface`: the link the stream's PC is reached
## over ("" with no stream); `wireless`: every link the system lists as
## wireless. The route's, when it is a wireless link other than the
## adapter's; else the first wireless link that isn't the adapter's.
## (/proc/net/wireless can't be used: the Frame's system leaves it empty.)
static func wifi_iface(route_iface: String, wireless: PackedStringArray) -> String:
	if route_iface != FrameNetworkWatch.ADAPTER_IFACE and wireless.has(route_iface):
		return route_iface
	for name in wireless:
		if name != FrameNetworkWatch.ADAPTER_IFACE:
			return name
	return ""

## A rolling count: frames lost in each of the last `size` seconds.
class LostWindow:
	var _seconds: Array[int] = []
	var _last_total := -1
	var size := 60

	## Once a second, with the stream's running total of lost frames.
	func add(total: int) -> void:
		var lost := 0 if _last_total < 0 else maxi(total - _last_total, 0)
		_last_total = total
		_seconds.append(lost)
		if _seconds.size() > size:
			_seconds.pop_front()

	func reset() -> void:
		_seconds.clear()
		_last_total = -1

	## A second in which nothing is counted (the stream is settling in, or
	## the connection is down). `total`: where counting goes on from.
	func skip(total: int) -> void:
		_last_total = total
		_seconds.append(0)
		if _seconds.size() > size:
			_seconds.pop_front()

	## `count` frames that belong to the last `seconds` seconds. What lies
	## before the window's start is left out.
	func add_over(count: int, seconds: float) -> void:
		var over := maxi(ceili(seconds), 1)
		var given := 0
		for i in over:
			var upto := roundi(float(count) * float(i + 1) / over)
			var at := _seconds.size() - 1 - i
			if at >= 0:
				_seconds[at] += upto - given
			given = upto

	func lost_in(seconds: int) -> int:
		var total := 0
		for value in _seconds.slice(maxi(_seconds.size() - seconds, 0)):
			total += value
		return total

## Pauses in the stream's picture, as frames: main.gd tells it of every new
## picture, the page takes what has come once a second. How many frames a
## pause stands for is its length over the usual time between two pictures
## just before it, so it is an estimate, and a stream that is slow by nature
## (a still desktop) has no late frames.
class GapCount:
	## As long as main.gd's [STALL] lines: five frames at 60 fps.
	const PAUSE_MS := 80
	const KEEP := 30
	const NEED := 10
	var _between: Array[int] = []
	var _last_ms := -1
	var _tick_ms := -1
	var _lost_then := 0
	var _was_down := false
	var _found: Array[Dictionary] = []

	## Every frame of the app while streaming. `lost`: the stream's own total.
	func tick(now: int, new_picture: bool, lost: int) -> void:
		# The app itself stood still: not the stream's doing.
		if _tick_ms >= 0 and _last_ms >= 0 and now - _tick_ms >= PAUSE_MS:
			_last_ms += now - _tick_ms
		_tick_ms = now
		if not new_picture:
			return
		if _last_ms >= 0:
			var held := now - _last_ms
			if held < PAUSE_MS and not _was_down:
				_between.append(held)
				if _between.size() > KEEP:
					_between.pop_front()
			elif _between.size() >= NEED:
				var sorted := _between.duplicate()
				sorted.sort()
				var frames := roundi(float(held) / maxi(sorted[sorted.size() / 2], 1)) - 1
				# Those the stream itself counted as lost are not late as well.
				if not _was_down:
					frames -= maxi(lost - _lost_then, 0)
				if frames > 0:
					_found.append({"lost": _was_down, "frames": frames, "seconds": held / 1000.0})
		_was_down = false
		_last_ms = now
		_lost_then = lost

	## `back`: the stream came back by itself after its connection was lost.
	func stream_started(back: bool) -> void:
		_tick_ms = -1
		if back:
			_was_down = true
		elif not _was_down:
			_last_ms = -1
			_between.clear()

	func take() -> Array[Dictionary]:
		var out := _found
		_found = []
		return out
