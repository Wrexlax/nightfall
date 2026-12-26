class_name FrameConnectionPanel
extends RefCounted

## Steam Frame: the signal icon beside the Advanced Settings gear and the
## Connection page it opens. What they say is worked out by FrameConnection;
## this reads the figures and draws.
##
## The figures that cost nothing (frames lost, packets per link, the Wi-Fi's
## signal from the system's table) are read once a second. The two that need
## a short program run (the Wi-Fi's band and speed, the adapter's link) are
## read on a worker thread, and only while the menu is open.

## The page is 1352 by 480 px (the menu less its edges): at these sizes its
## fullest state (both links' figures, a stream) must stay under that:
## test_frame_9o measures it.
const TITLE_FONT := 22
const PAGE_FONT := 22
## Four buttons side by side.
const BUTTON_SIZE := Vector2(328, 46)
## Their sides, and the font sizes tried until the longest text fits.
const BUTTON_MARGIN := 8.0
const BUTTON_FONTS := [20, 19, 18, 17, 16, 15, 14, 13]
## A warning waits this long: a change of Stream Connection passes through a second
## or two of "only Wi-Fi is arriving".
const WARN_AFTER_SECONDS := 3
## Frames lost while a stream settles in are not counted.
const SETTLE_SECONDS := 5
## Seconds between the program runs: with the page open, and with only the icon.
## Each reading starts six small programs (env, timeout and iw, twice), and
## Steam registers every one under Nightfall, so they are kept infrequent.
const DETAILS_SECONDS_PAGE := 3.0
const DETAILS_SECONDS_ICON := 20.0
## "Hold to Show Address": held this long, shown this long.
const HOLD_MS := 500
const PRIVATE_SECONDS := 8.0

var ui
var main
var button: Button
var page: VBoxContainer

var _icon: Control
var _bodies := {}          # "pc", "stream", "wifi", "adapter" -> Label
var _carried_label: Label
var _reason := ""
var _stream_seconds := 0
var _wifi_alone_seconds := 0
var _private_label: Label
var _link_btn: Button
var _hold_btn: Button
var _find_btn: Button
var _level_btn: Button

var _shown := {"bars": 0, "tone": FrameConnection.TONE_IDLE}
var _lost := FrameConnection.LostWindow.new()
var _down := FrameConnection.LostWindow.new()   # frames missed while the connection was down
var _late := FrameConnection.LostWindow.new()
var _second_elapsed := 0.0
var _details_elapsed := 99.0
var _details := {}          # the last answer from the worker thread
var _task := -1
var _task_result := {}
var _counts_before := {}
var _carrier := "wifi"
var _hold_since := -1
var _private_left := 0.0
var _network := ""          # the Wi-Fi network's name: shown on request, never logged

func _init(ui_controller, main_node) -> void:
	ui = ui_controller
	main = main_node

func build_button() -> Button:
	button = Button.new()
	button.name = "ConnectionButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(60, 36)
	_icon = Control.new()
	_icon.name = "SignalBars"
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.draw.connect(_draw_icon)
	button.add_child(_icon)
	return button

func build_page() -> VBoxContainer:
	page = VBoxContainer.new()
	page.name = "ConnectionPage"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top = 76
	page.offset_left = 24
	page.offset_right = -24
	page.offset_bottom = -24
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 14)
	page.visible = false
	# PC and Stream side by side; one line across for which link carries the
	# stream; Wi-Fi and the adapter side by side; the buttons; one line of notes.
	page.add_theme_constant_override("separation", 6)
	_bodies.clear()
	# The links on top; PC and Stream under them, so that the PC panel's
	# "Stream Connection" line sits just above the button that changes it; the
	# buttons; then the two lines that run the width of the page.
	page.add_child(_pair("Wi-Fi", "wifi", "Wireless Adapter", "adapter"))
	page.add_child(_pair("PC", "pc", "Stream", "stream"))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(row)
	_link_btn = ui.make_action_btn("Stream Connection")
	_link_btn.name = "ConnectionStreamLink"
	_link_btn.custom_minimum_size = BUTTON_SIZE
	_link_btn.pressed.connect(_cycle_link)
	row.add_child(_link_btn)
	_hold_btn = ui.make_action_btn("Hold to Show Address")
	_hold_btn.name = "ConnectionShowAddress"
	_hold_btn.custom_minimum_size = BUTTON_SIZE
	ui._set_button_tooltip(_hold_btn, "Hold for a moment to show the PC's address and the Wi-Fi network's name for a few seconds.\nKept off the page otherwise, so they are not in a screenshot or a shared view.")
	_hold_btn.button_down.connect(func(): _hold_since = Time.get_ticks_msec())
	_hold_btn.button_up.connect(func(): _hold_since = -1)
	row.add_child(_hold_btn)
	_level_btn = ui.make_action_btn("Switch Nodes")
	_level_btn.name = "ConnectionNodeLevel"
	_level_btn.custom_minimum_size = BUTTON_SIZE
	ui._set_button_tooltip(_level_btn, FrameConnection.node_level_tip(main.settings.node_switch_level))
	_level_btn.pressed.connect(func():
		main.cycle_node_level()
		_refresh_nodes())
	row.add_child(_level_btn)
	_find_btn = ui.make_action_btn("Find Stronger Node")
	_find_btn.name = "ConnectionFindNode"
	_find_btn.custom_minimum_size = BUTTON_SIZE
	ui._set_button_tooltip(_find_btn, "Look for a stronger node of your Wi-Fi network now, and switch if there is one.\nThe picture can freeze for a few seconds.")
	_find_btn.pressed.connect(func():
		main.find_stronger_node()
		_refresh_nodes())
	row.add_child(_find_btn)
	# Their texts are set already translated.
	for b in [_level_btn, _find_btn]:
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Never wider than their place, whatever they read (_fit_buttons).
	for b in [_link_btn, _hold_btn, _level_btn, _find_btn]:
		b.clip_text = true
	_fitted_for = ""
	_carried_label = _label(PAGE_FONT)
	_carried_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_carried_label.clip_text = true
	_carried_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_carried_label)
	_private_label = _label(PAGE_FONT)
	_private_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_private_label.custom_minimum_size = Vector2(0, 36)
	_private_label.add_theme_color_override("font_color", StatusPalette.AMBER)
	page.add_child(_private_label)
	# The buttons last, under the two lines that run the page's width.
	page.move_child(row, page.get_child_count() - 1)
	return page

func _pair(left_title: String, left_key: String, right_title: String, right_key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 28)
	for entry in [[left_title, left_key], [right_title, right_key]]:
		var cell := VBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 2)
		var heading := _label(TITLE_FONT)
		heading.text = entry[0]
		heading.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0, 1.0))
		cell.add_child(heading)
		var body := _label(PAGE_FONT)
		cell.add_child(body)
		_bodies[entry[1]] = body
		row.add_child(cell)
	return row

func _label(font_size: int) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("line_spacing", 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _draw_icon() -> void:
	var color := FrameConnection.tone_color(String(_shown["tone"]))
	var bars := int(_shown["bars"])
	var bar_w := 5.0
	var gap := 3.0
	var full_h := 24.0   # as tall as the other header icons
	var total := FrameConnection.MAX_BARS * bar_w + (FrameConnection.MAX_BARS - 1) * gap
	var origin := Vector2((_icon.size.x - total) * 0.5, (_icon.size.y + full_h) * 0.5)
	for i in FrameConnection.MAX_BARS:
		var h := full_h * float(i + 1) / FrameConnection.MAX_BARS
		var rect := Rect2(origin.x + i * (bar_w + gap), origin.y - h, bar_w, h)
		_icon.draw_rect(rect, color if i < bars else StatusPalette.track(color))

func set_active(active: bool) -> void:
	if page:
		page.visible = active
	if active:
		_details_elapsed = 99.0
		_private_left = 0.0
		refresh()

## Every frame. Cheap unless a second has passed.
func process(delta: float) -> void:
	if button == null:
		return
	if _hold_since >= 0 and Time.get_ticks_msec() - _hold_since >= HOLD_MS:
		_hold_since = -1
		_private_left = PRIVATE_SECONDS
		_refresh_private()
	if _private_left > 0.0:
		_private_left -= delta
		if _private_left <= 0.0:
			_refresh_private()
	_second_elapsed += delta
	if _second_elapsed < 1.0:
		return
	_second_elapsed = 0.0
	_details_elapsed += 1.0
	# Counted whether or not the menu is open, so "the last minute" is one.
	if main.is_streaming and main.stream_backend:
		_stream_seconds += 1
		var total: int = main.stream_backend.get_frames_dropped() + main.stream_backend.get_network_frames_lost()
		if _stream_seconds <= SETTLE_SECONDS:
			_lost.skip(total)
		else:
			_lost.add(total)
		_down.skip(0)
		_late.skip(0)
		for gap in main.frame_gaps.take():
			if gap["lost"]:
				_down.add_over(gap["frames"], gap["seconds"])
			elif _stream_seconds > SETTLE_SECONDS:
				_late.add_over(gap["frames"], gap["seconds"])
		_update_carrier()
		_wifi_alone_seconds = _wifi_alone_seconds + 1 if (_wants_adapter() and _carrier == "wifi") else 0
	else:
		_stream_seconds = 0
		_wifi_alone_seconds = 0
		# The last minute's figures outlast a connection that comes back by itself.
		for window in [_lost, _down, _late]:
			if main.session_lifecycle.is_reconnecting():
				window.skip(0)
			else:
				window.reset()
		_counts_before = {}
		_carrier = "wifi"
	if main.ui_visible:
		_collect_details()
		refresh()

## The stream should have the adapter's link: it passes through Meteor and
## Stream Connection is not "Wi-Fi only".
func _wants_adapter() -> bool:
	return main.is_streaming and main.stream_manager.through_meteor() and main.settings.frame_link_mode != FrameSecondLink.MODE_FIRST_ONLY

func _second_in_use() -> bool:
	return not String(main._second_link_address).is_empty() and main.settings.frame_link_mode != FrameSecondLink.MODE_FIRST_ONLY

func _update_carrier() -> void:
	if not _second_in_use():
		_counts_before = {}
		_carrier = "wifi"
		return
	var counts: Dictionary = main.stream_backend.second_link_stats()
	if not _counts_before.is_empty():
		_carrier = FrameConnection.carrier(true,
			int(counts.get("first_link", 0)) - int(_counts_before.get("first_link", 0)),
			int(counts.get("second_link", 0)) - int(_counts_before.get("second_link", 0)), _carrier)
	_counts_before = counts

## Starts the program runs when they are due and takes in an answer that has come.
func _collect_details() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_details = _task_result
		_network = String(_details.get("network", ""))
	var due := DETAILS_SECONDS_PAGE if (page and page.visible) else DETAILS_SECONDS_ICON
	if _details_elapsed < due:
		return
	_details_elapsed = 0.0
	_task = WorkerThreadPool.add_task(_read_details.bind(_wifi_iface()))

## Every link the system lists as wireless (it has a "wireless" or "phy80211"
## entry under /sys/class/net).
static func wireless_links() -> PackedStringArray:
	var out := PackedStringArray()
	for name in DirAccess.get_directories_at(FrameNetworkWatch.NET_ROOT):
		var folder := FrameNetworkWatch.NET_ROOT.path_join(name)
		if DirAccess.dir_exists_absolute(folder.path_join("wireless")) or DirAccess.dir_exists_absolute(folder.path_join("phy80211")):
			out.append(name)
	return out

func _wifi_iface() -> String:
	var route := {}
	if main.is_streaming:
		route = FrameNetworkWatch.route_for(String(main.stream_manager.stream_host_address), FrameNetworkWatch.file_text(FrameNetworkWatch.ROUTES))
	return FrameConnection.wifi_iface(String(route.get("iface", "")), wireless_links())

static func _iw(arguments: Array) -> String:
	var output := []
	# Steam's library paths confuse system programs; see FrameDisplayRate.
	var code := OS.execute("/usr/bin/env", ["-u", "LD_LIBRARY_PATH", "-u", "LD_PRELOAD", "timeout", "2", "iw"] + arguments, output)
	return str(output[0]) if code == 0 and not output.is_empty() else ""

## On a worker thread.
func _read_details(iface: String) -> void:
	var result := {}
	if not iface.is_empty():
		var text := _iw(["dev", iface, "link"])
		var link := FrameNetworkWatch.link_details(text)
		result["wifi_mhz"] = link["mhz"]
		result["wifi_mbit"] = roundi(link["mbit"])
		result["wifi_link_dbm"] = link["dbm"]
		result["network"] = FrameConnection.network_name(text)
	var dump := _iw(["dev", FrameNetworkWatch.ADAPTER_IFACE, "station", "dump"])
	var station := FrameNetworkWatch.station_details(dump)
	result["adapter_known"] = true
	result["adapter_joined"] = int(station["joined"]) > 0
	result["adapter_quiet_ms"] = station["quiet_ms"]
	result["adapter_dbm"] = station["dbm"]
	result["adapter_mbit"] = roundi(station["rx_mbit"])
	_task_result = result

## The PC's name (the user's for it, else its own), never its address.
static func host_name(main_node) -> String:
	var name := String(main_node._last_hostname)
	if not name.is_empty() or main_node.stream_backend == null:
		return name
	var saved := String(main_node.parse_ip_port(main_node.get_node("%IPInput").text)[0])
	var picked := SavedHosts.pick(main_node.stream_backend.get_hosts(), main_node.current_host_id, saved)
	return SavedHosts.name_only(picked) if not picked.is_empty() else ""

func info() -> Dictionary:
	var out := _details.duplicate()
	var iface := _wifi_iface()
	out["wifi_up"] = not iface.is_empty() and FrameNetworkWatch.file_text(FrameNetworkWatch.NET_ROOT.path_join(iface).path_join("operstate")).strip_edges() == "up"
	# The Frame's system keeps no signal in /proc/net/wireless: `iw`'s figure then.
	var dbm := FrameNetworkWatch.signal_dbm(iface, FrameNetworkWatch.file_text(FrameNetworkWatch.WIRELESS))
	out["wifi_dbm"] = dbm if dbm != 0 else int(out.get("wifi_link_dbm", 0))
	out["streaming"] = main.is_streaming
	out["host"] = host_name(main)
	out["through_meteor"] = main.is_streaming and main.stream_manager.through_meteor()
	out["wants_adapter"] = _wants_adapter()
	out["carrier"] = _carrier
	out["link_mode"] = FrameSecondLink.MODE_LABELS[main.settings.frame_link_mode]
	out["lost_10s"] = _lost.lost_in(10) + _down.lost_in(10)
	out["lost_60s"] = _lost.lost_in(60) + _down.lost_in(60)
	out["late_10s"] = _late.lost_in(10)
	out["late_60s"] = _late.lost_in(60)
	if main.is_streaming and main.stream_backend:
		out["video"] = "%dx%d %d fps %d Mbps" % [main.stream_backend.get_video_width(), main.stream_backend.get_video_height(),
			main.stream_manager.effective_stream_fps(), int(main.stream_manager.bitrate / 1000.0)]
		out["delay_ms"] = main.stream_backend.get_network_latency_ms()
	return out

func refresh() -> void:
	var now := info()
	# Amber only once Wi-Fi has been carrying alone for a few seconds.
	var for_icon := now.duplicate()
	if _wifi_alone_seconds < WARN_AFTER_SECONDS:
		for_icon["wants_adapter"] = false
	var shown := FrameConnection.icon(for_icon)
	if shown != _shown:
		_shown = shown
		_icon.queue_redraw()
	if page == null or not page.visible:
		return
	var panels := FrameConnection.sections(now)
	for key in _bodies:
		_bodies[key].text = "\n".join(panels[key])
	_carried_label.text = panels["carried"]
	_reason = FrameConnection.icon_reason(for_icon, shown)
	var mode: int = main.settings.frame_link_mode
	_link_btn.text = Localization.t("Stream Connection: %s") % Localization.t(FrameSecondLink.MODE_LABELS[mode])
	ui._set_button_tooltip(_link_btn, FrameSecondLink.tip(mode, main.is_streaming, now["through_meteor"]))
	_refresh_nodes()
	_refresh_private()

var _fitted_for := ""
## One font size for the four buttons: the largest at which the longest text
## any of them can show fits, so nothing moves or changes size as they are pressed.
func _fit_buttons() -> void:
	if _fitted_for == Localization.t("Find Stronger Node"):
		return
	_fitted_for = Localization.t("Find Stronger Node")
	var texts := PackedStringArray([Localization.t("Hold to Show Address")])
	for label in FrameSecondLink.MODE_LABELS:
		texts.append(Localization.t("Stream Connection: %s") % label)
	for level in FrameConnection.NODE_LEVELS.size():
		texts.append(FrameConnection.node_level_text(level))
	for words in ["Find Stronger Node", "Looking for nodes...", "Switching nodes...", "Switched to a stronger node", "No stronger node found", "Couldn't switch nodes"]:
		texts.append(Localization.t(words))
	var font := _find_btn.get_theme_font("font")
	var size: int = BUTTON_FONTS[-1]
	for candidate in BUTTON_FONTS:
		var widest := 0.0
		for text in texts:
			widest = maxf(widest, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, candidate).x)
		if widest <= BUTTON_SIZE.x - 2.0 * BUTTON_MARGIN:
			size = candidate
			break
	for b in [_link_btn, _hold_btn, _level_btn, _find_btn]:
		b.add_theme_font_size_override("font_size", size)

func _refresh_nodes() -> void:
	if _find_btn == null:
		return
	_fit_buttons()
	_level_btn.text = FrameConnection.node_level_text(main.settings.node_switch_level)
	var tip := FrameConnection.node_level_tip(main.settings.node_switch_level)
	if _level_btn.get_meta(UIController.TOOLTIP_META, "") != tip:
		ui._set_button_tooltip(_level_btn, tip)
	_find_btn.text = main.node_search_text()
	# It needs a stream: the check it uses runs with one.
	_find_btn.disabled = not main.is_streaming

func _refresh_private() -> void:
	if _private_label == null:
		return
	# The notes line: why the icon shows what it shows, or for a few seconds
	# after the hold, the address and the network's name.
	var private := _private_left > 0.0
	_private_label.text = FrameConnection.private_line(_address(), _network) if private else _reason
	_private_label.add_theme_color_override("font_color", StatusPalette.AMBER if private else Color(1, 1, 1, 0.6))

## The PC's address with its port, as the server list shows it; "" with no stream.
func _address() -> String:
	if not main.is_streaming:
		return ""
	var address := String(main.stream_manager.stream_host_address)
	if main.stream_backend:
		var picked := SavedHosts.pick(main.stream_backend.get_hosts(), main.current_host_id, address)
		if not picked.is_empty():
			return SavedHosts.shown_address(picked)
	return address

func _cycle_link() -> void:
	main.settings_controller.cycle_link_mode()
	refresh()
