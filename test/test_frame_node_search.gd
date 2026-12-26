extends SceneTree

# "Find Stronger Node" and "Switch Nodes" on the Connection page.
# main.gd's weak-signal check, second by second with made-up readings: when
# scans are let go and held again, and how long it waits after a scan that
# found nothing better.

class Holds extends StreamBackend:
	func _init() -> void: super(null)
	var calls := []
	func set_scan_guard_hold(hold: bool) -> void: calls.append(hold)
	var wanted := []
	func set_scan_guard_wanted(w: bool) -> void: wanted.append(w)

class Power extends SettingsController:
	func _init(owner) -> void: super(owner)
	var switched := 0
	func toggle_wifi_power() -> void: switched += 1

const ONE_NODE := "*:02\\:00\\:00\\:00\\:00\\:01:Home:5240 MHz:45\n"

const HEARD := "BSS 02:00:00:00:00:01(on wlan0) -- associated\n\tfreq: 5240.0\n\tsignal: -69.00 dBm\n\tlast seen: 3 ms ago\n\tSSID: Home\nBSS 02:00:00:00:00:0a(on wlan0)\n\tfreq: 5240.0\n\tsignal: %d.00 dBm\n\tlast seen: %d ms ago\n\tSSID: Home\nBSS 02:00:00:00:00:0b(on wlan0)\n\tfreq: 5240.0\n\tsignal: -20.00 dBm\n\tlast seen: 3 ms ago\n\tSSID: Other\n"

func _clear_job(main) -> void:
	if not main._guard_job.is_empty():
		WorkerThreadPool.wait_for_task_completion(main._guard_job["task"])
		main._guard_job = {}

func _heard(main, text: String) -> void:
	_clear_job(main)
	main._guard_job_done({"kind": "heard", "into": {"code": 0, "text": text, "ms": 5}, "extra": {}}, "wlan0")

func _listed(main, text: String, code := 0) -> void:
	main._guard_list_wait = 0
	main._guard_job_done({"kind": "list", "into": {"code": code, "text": text, "ms": 5}, "extra": {}}, "wlan0")

func _seconds(main, dbm: int, n: int) -> void:
	main._network_watch.signal_now_dbm = dbm
	for i in n:
		main._guard_step("wlan0", dbm, "00:00:00")

func _init() -> void:
	var main = load("res://main.gd").new()
	var backend := Holds.new()
	main.stream_backend = backend
	main.settings.node_switch_level = 0
	main.session_lifecycle.media_active = true

	# When Very Weak (-67): -63 is left alone. When Weak (-60): it is not.
	_seconds(main, -63, 30)
	assert(backend.calls.is_empty() and main._guard_list_wait == 0, "When Very Weak leaves -63 dBm alone")
	main.settings.node_switch_level = 1
	_seconds(main, -63, 2)
	assert(backend.calls.is_empty() and main._guard_look == "narrow" and main._guard_job.get("kind") == "heard" and main._guard_list_wait == 0, "When Weak looks at -63 dBm, no scan asked for")
	# Nothing better is heard for 20 s, or a minute when other nodes are heard:
	# all channels, once, then blocked again.
	for i in 90:
		if main._guard_job.get("kind", "") == "heard":
			_heard(main, HEARD % [-65, 900])
		if main._guard_list_wait > 0:
			assert(i in range(59, 72), str(i))
			break
		_seconds(main, -63, 1)
	assert(backend.calls == [false] and main._guard_look == "full" and main._guard_list_wait > 0)
	_listed(main, ONE_NODE)
	assert(backend.calls == [false, true] and not main._guard_let_go)

	# The button goes from strong to weak, then Default, No Wide Scans and round again.
	var order := []
	for i in 5:
		order.append(FrameConnection.NODE_LABELS[main.settings.node_switch_level])
		main.settings.node_switch_level = posmod(main.settings.node_switch_level - 1, 5)
	assert(order == ["When Weak", "When Very Weak", "Default", "No Wide Scans", "When Fair"] and FileAccess.get_file_as_string("res://main.gd").contains("posmod(settings.node_switch_level - 1"))
	# One node only: a look on the channel every 10 s, all channels less and less often.
	var waits := []
	var narrow := 0
	var since := 0
	for i in 1200:
		_seconds(main, -63, 1)
		since += 1
		if main._guard_list_wait > 0:
			waits.append(since)
			since = 0
			_listed(main, ONE_NODE)
		elif not main._guard_job.is_empty():
			narrow += 1
			_heard(main, HEARD % [-65, 900])
	assert(waits.size() == 5 and waits[0] in range(60, 73) and waits[1] in range(180, 193) and waits[2] in range(300, 313), str(waits))
	assert(narrow in range(105, 121), str(narrow))
	assert(backend.calls.size() == 2 + 2 * waits.size() and backend.calls.back() == true, "scans are free only for the full ones")
	# 6 dB weaker than at the last full scan: looks at once, then all channels.
	_seconds(main, -69, 1)
	assert(main._guard_job.get("kind") == "heard", "a clear drop looks again at once")
	var free: int = backend.calls.count(false)
	# Clearly stronger, but heard too long ago: not taken.
	assert(FrameNetworkWatch.stronger_heard(FrameNetworkWatch.heard_nodes(HEARD % [-40, 20000]), 8).is_empty())
	assert(FrameNetworkWatch.stronger_heard(FrameNetworkWatch.heard_nodes(HEARD % [-62, 900]), 8).is_empty(), "7 dB isn't enough")
	assert(FrameNetworkWatch.heard_nodes(HEARD % [-40, 900]).size() == 2, "another network's node is left out")
	# Stronger and fresh, but moved a moment ago: waits, and no full scan for it.
	main._guard_moved_at = Time.get_ticks_msec()
	_heard(main, HEARD % [-40, 900])
	assert(main._guard_list_wait == 0)
	_seconds(main, -69, 9)
	assert(backend.calls.count(false) == free and main._guard_job.is_empty())
	main._guard_moved_at = -100000
	# After that: NetworkManager is asked, scans still blocked, and moves there,
	# also when its own figure for that node is old.
	_seconds(main, -69, 2)
	_heard(main, HEARD % [-40, 900])
	assert(main._guard_list_wait > 0 and backend.calls.count(false) == free)
	_listed(main, ONE_NODE + " :02\\:00\\:00\\:00\\:00\\:0A:Home:5240 MHz:30\n")
	assert(main._guard_job.get("kind") == "move" and backend.calls.count(false) == free, "the move, with scans blocked")
	_clear_job(main)
	main._guard_job_done({"kind": "move", "into": {"code": 0, "text": "", "ms": 700}, "extra": {"ssid": "Home"}}, "wlan0")
	assert(main._guard_report_in > 0)
	main._guard_report_holds.append(300)
	main._guard_report()
	assert(main._guard_report_holds.is_empty())
	# A switch that failed: scans are free, and blocked again after the next look.
	backend.calls.clear()
	main._guard_job_done({"kind": "move", "into": {"code": 4, "text": "", "ms": 700}, "extra": {"ssid": "Home"}}, "wlan0")
	assert(backend.calls == [false] and main._guard_let_go)
	_seconds(main, -69, 12)
	_listed(main, ONE_NODE)
	assert(backend.calls.back() == true and not main._guard_let_go, str(backend.calls))
	main._guard_found_nothing = 0
	_clear_job(main)
	free = backend.calls.count(false)
	# Not on NetworkManager's list: all channels next.
	main._guard_moved_at = -100000
	_seconds(main, -69, 12)
	_heard(main, HEARD % [-40, 900])
	_listed(main, ONE_NODE)
	_seconds(main, -69, 1)
	assert(main._guard_look == "full" and backend.calls.count(false) == free + 1)
	_listed(main, ONE_NODE)
	# Strong again (7 dB over the pick) for 5 s: no more looking.
	main._guard_list_wait = 0
	_seconds(main, -54, 10)
	assert(main._guard_weak)
	_seconds(main, -53, 5)
	assert(not main._guard_weak and not main._guard_let_go and backend.calls.back() == true and main._guard_found_nothing == 0)

	# The button, at a strong signal: let go, scan, nothing found, held again.
	backend.calls.clear()
	assert(main.node_search_text() == "Find Stronger Node")
	main.find_stronger_node()
	assert(main.node_search_text() == "Looking for nodes...")
	_seconds(main, -40, 1)
	assert(backend.calls == [false] and main._guard_list_wait > 0)
	_seconds(main, -40, 20)
	assert(backend.calls == [false], "nothing else happens while it looks")
	main.find_stronger_node()
	assert(main._node_search == "scan", "a second press does nothing")
	_listed(main, ONE_NODE)
	assert(backend.calls == [false, true] and main.node_search_text() == "No stronger node found")
	main._node_search_done_at -= 7000
	assert(main.node_search_text() == "Find Stronger Node")

	# A move that worked, one that failed, and a list that failed.
	for case in [[0, "Switched to a stronger node"], [4, "Couldn't switch nodes"]]:
		backend.calls.clear()
		main.find_stronger_node()
		_seconds(main, -40, 1)
		main._node_search = "move"
		main._guard_list_wait = 0
		main._guard_job_done({"kind": "move", "into": {"code": case[0], "text": "", "ms": 700}, "extra": {"ssid": "Home"}}, "wlan0")
		assert(main.node_search_text() == case[1] and backend.calls == [false, true], main.node_search_text())
	main.find_stronger_node()
	_seconds(main, -40, 1)
	_listed(main, "", 127)
	assert(main.node_search_text() == "Couldn't switch nodes")

	# Wi-Fi power saving came back on by itself: off again only if it was
	# meant to be off, and the label is the real state.
	var power := Power.new(main)
	for case in [[true, "on", 1, "On"], [true, "off", 0, "Off"], [false, "on", 0, "On"], [false, "off", 0, "Off"]]:
		power.switched = 0
		power._wifi_power_want_off = case[0]
		power._wifi_power_read("test", "Power save: " + case[1])
		assert(power.switched == case[2] and power.wifi_power_label() == case[3], str(case))
	power._wifi_power_read("test", "")
	assert(power.switched == 0 and power.wifi_power_label() == "Off", "unreadable changes nothing")

	# With the signal weak anyway, scans are blocked again after the button too.
	backend.calls.clear()
	main._guard_look = ""
	_seconds(main, -70, 3)
	assert(main._guard_weak and backend.calls.is_empty())
	_clear_job(main)
	main.find_stronger_node()
	_seconds(main, -70, 1)
	_listed(main, ONE_NODE)
	assert(backend.calls == [false, true], str(backend.calls))
	# No Wide Scans: scans stay blocked, and a weak signal changes nothing.
	assert(FrameConnection.node_level_text(3) == "Switch Nodes: No Wide Scans" and FrameConnection.node_level_text(0) == "Switch Nodes: When Very Weak")
	assert(FrameConnection.node_level_tip(3).contains("Nightfall won't switch nodes. SteamOS still can"))
	for case in [[0, "-67 dBm"], [1, "-60 dBm"], [2, "-55 dBm"]]:
		assert(FrameConnection.node_level_tip(case[0]).contains("at %s or weaker, with a narrow scan first" % case[1]))
	assert(FrameConnection.node_level_tip(4).begins_with("SteamOS decides") and FrameConnection.node_level_text(4) == "Switch Nodes: Default")
	var level: int = main.settings.node_switch_level
	main.settings.node_switch_level = 3
	backend.calls.clear()
	main._guard_list_wait = 0
	_seconds(main, -80, 60)
	assert(not main._guard_let_go and not main._guard_weak and backend.calls.is_empty() and main._guard_list_wait == 0, str(backend.calls))
	# The button still scans, and scans are held again after it.
	main.find_stronger_node()
	_seconds(main, -80, 1)
	assert(main._guard_list_wait > 0)
	_listed(main, ONE_NODE)
	assert(backend.calls == [false, true] and main.node_search_text() == "No stronger node found", str(backend.calls))
	# Default, chosen with scans let go: nothing is held or looked for by itself,
	# weak or strong; the button still scans, and holds nothing after it.
	backend.calls.clear()
	main._guard_let_go = true
	main._guard_list_wait = 0
	main.settings.node_switch_level = 4
	assert(main.scans_left_alone())
	_seconds(main, -80, 60)
	_seconds(main, -40, 60)
	assert(backend.calls.is_empty() and main._guard_list_wait == 0, str(backend.calls))
	main._guard_let_go = false
	_seconds(main, -80, 60)
	assert(backend.calls.is_empty())
	main.find_stronger_node()
	_seconds(main, -80, 1)
	_listed(main, ONE_NODE)
	assert(backend.calls == [false] and main.node_search_text() == "No stronger node found", str(backend.calls))
	# Nor is it taken when a lost stream comes back.
	main._hold_state = "lent"
	main._scan_hold_step("up")
	assert(backend.calls == [false])
	# The figures for one choice: seconds, seconds held, picture freezes.
	main._scan_seconds = 0
	for i in 10:
		main._scan_summary_step("0" if i < 4 else "1")
	main._scan_holds.append(600)
	assert(main._scan_seconds == 10 and main._scan_held_seconds == 6)
	main._log_scan_summary("test")
	assert(main._scan_seconds == 0 and main._scan_holds.is_empty())
	main.settings.node_switch_level = level
	# The stream ends: the button is back to its name and does nothing.
	main.find_stronger_node()
	main.session_lifecycle.media_active = false
	assert(main.node_search_text() == "Find Stronger Node")
	main.find_stronger_node()
	assert(not main.node_search_running())
	main.free()
	print("All node search tests passed")
	quit()
