extends SceneTree

# Wi-Fi brought back by itself after it was lost, with made-up answers from
# NetworkManager: when it is asked, how often, and when it is left alone.

const ID := "0a1b2c3d-0000-4000-8000-00000000abcd"

class Fake extends FrameWifiReturn:
	var state := 100
	var reason := 0
	var try_code := 4
	var id := ID
	var asked := []
	func _start(kind: String, arguments: Array) -> void:
		var text := "GENERAL.STATE:%d (words)\nGENERAL.REASON:%d (words)\nGENERAL.CON-UUID:%s\n" % [state, reason, id if state == 100 else ""]
		if kind == "try":
			asked.append([_down_for, " ".join(arguments)])
		_job = {"kind": kind, "into": {"code": 0 if kind == "look" else try_code, "text": text}}
	func _job_finished() -> bool: return true

func _seconds(w: Fake, wifi: String, n: int, hold_off := false, streaming := true) -> void:
	for i in n:
		w.step(wifi, streaming and wifi == "up", hold_off)

func _lost(state: int, reason: int, n: int, hold_off := false) -> Fake:
	var w := Fake.new()
	_seconds(w, "up", 3)
	w.state = state
	w.reason = reason
	_seconds(w, "down", n, hold_off)
	return w

func _init() -> void:
	assert(FrameWifiReturn.parse("GENERAL.STATE:60 (connecting (need authentication))\nGENERAL.REASON:8 (802.1X supplicant disconnected)\nGENERAL.CON-UUID:%s\n" % ID) == {"state": 60, "reason": 8, "saved": ID})
	assert(FrameWifiReturn.parse("Error: NetworkManager is not running.\n").is_empty())

	# The walk's case: waiting for a password. Three tries, then it stops for good.
	var w := _lost(60, 8, 600)
	assert(w.asked.size() == 3 and w.gave_up, str(w.asked))
	assert(w.asked[0][0] >= 3 and w.asked[0][0] <= 5 and w.asked[1][0] >= 15 and w.asked[1][0] <= 17 and w.asked[2][0] >= 45 and w.asked[2][0] <= 47, str(w.asked))
	assert(w.asked[0][1].ends_with("connection up uuid %s ifname wlan0" % ID))
	assert(not "\n".join(w.lines).contains(ID), "the saved network stays out of the log")
	# Back, and lost again: a fresh count.
	w.state = 100
	_seconds(w, "up", 3)
	assert(not w.gave_up)
	w.state = 60
	_seconds(w, "down", 60)
	assert(w.asked.size() == 6)
	# The first try works: no more of them.
	w = _lost(60, 8, 5)
	w.try_code = 0
	w.state = 100
	_seconds(w, "up", 60)
	assert(w.asked.size() == 1 and not w.gave_up and "\n".join(w.lines).contains("Wi-Fi is back"), str(w.asked))
	# No password question: SteamOS gets 20 s with nothing under way.
	for state in [30, 120]:
		assert(_lost(state, 0, 20).asked.is_empty())
		w = _lost(state, 7, 600)
		assert(w.asked.size() == 3 and w.asked[0][0] >= 23 and w.asked[0][0] <= 30 and w.gave_up, str(w.asked))
	# It starts connecting in between: the 20 s begin again.
	w = _lost(30, 0, 15)
	w.state = 50
	_seconds(w, "down", 10)
	w.state = 30
	_seconds(w, "down", 18)
	assert(w.asked.is_empty(), str(w.asked))
	# No stream ran on this network: SteamOS's business.
	w = Fake.new()
	_seconds(w, "up", 30, false, false)
	w.state = 60
	_seconds(w, "down", 300)
	assert(w.asked.is_empty())
	# Somebody chose another network after the stream: nothing for that one,
	# nor back to the first.
	w = Fake.new()
	_seconds(w, "up", 5)
	w.state = 50
	_seconds(w, "down", 5)
	w.state = 100
	w.id = ID.replace("0a1b", "ffff")
	_seconds(w, "up", 5, false, false)
	w.state = 60
	_seconds(w, "down", 300)
	assert(w.asked.is_empty())
	# By hand, or Wi-Fi switched off: left alone, and not asked again.
	assert(_lost(30, 39, 300).asked.is_empty())
	assert(_lost(20, 0, 300).asked.is_empty())
	# SteamOS or a person is connecting already; Nightfall is changing nodes.
	assert(_lost(50, 0, 300).asked.is_empty())
	assert(_lost(30, 0, 300, true).asked.is_empty())
	# A short gap at a change of node.
	assert(_lost(30, 0, 2).asked.is_empty())
	# Started without Wi-Fi: which network is unknown, so nothing.
	w = Fake.new()
	w.state = 30
	_seconds(w, "down", 300)
	assert(w.asked.is_empty())
	print("All Wi-Fi return tests passed")
	quit()
