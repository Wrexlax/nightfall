extends SceneTree

# The scan hold after a lost stream: let go when the headset's Wi-Fi is gone
# or reconnecting was given up, kept through short drops, and taken again when
# the stream is back.

class Holds extends StreamBackend:
	func _init() -> void: super(null)
	var calls := []
	func set_scan_guard_hold(hold: bool) -> void: calls.append(hold)

func _seconds(main, wifi: String, n: int) -> void:
	for i in n:
		main._scan_hold_step(wifi)

func _init() -> void:
	var main = load("res://main.gd").new()
	var backend := Holds.new()
	main.stream_backend = backend
	main.settings.node_switch_level = 0
	var life: SessionLifecycle = main.session_lifecycle

	# Before the first stream there is no hold to let go of.
	life.show_server_selection()
	_seconds(main, "down", 5)
	assert(backend.calls.is_empty(), str(backend.calls))

	# A stream runs: nothing, also when Wi-Fi is gone (the adapter may carry it).
	life.stream_started()
	_seconds(main, "up", 5)
	_seconds(main, "down", 5)
	assert(backend.calls.is_empty(), str(backend.calls))

	# Lost with Wi-Fi still there: held while it reconnects.
	_seconds(main, "up", 1)
	life.stream_terminated(true, -1)
	_seconds(main, "up", 20)
	_seconds(main, "down", 1)
	_seconds(main, "up", 5)
	assert(backend.calls.is_empty(), "one second without Wi-Fi is a change of node")
	# Wi-Fi gone for 2 s: let go once.
	_seconds(main, "dormant", 2)
	assert(backend.calls == [false], str(backend.calls))
	_seconds(main, "down", 30)
	assert(backend.calls == [false])
	# Back: held again, once.
	life.stream_started()
	_seconds(main, "up", 5)
	assert(backend.calls == [false, true], str(backend.calls))

	# Back with a weak signal: the weak-signal check has let it go, so it stays.
	backend.calls.clear()
	life.stream_terminated(true, -1)
	_seconds(main, "down", 3)
	life.stream_started()
	main._guard_let_go = true
	_seconds(main, "up", 3)
	assert(backend.calls == [false], str(backend.calls))
	main._guard_let_go = false

	# Given up with Wi-Fi there: let go, no stream is left to protect.
	backend.calls.clear()
	life.stream_terminated(true, -1)
	_seconds(main, "up", 1)
	life.fail()
	_seconds(main, "up", 3)
	assert(backend.calls == [false], str(backend.calls))
	# Connecting again by hand: never let go while a stream is starting.
	life.begin_connect()
	_seconds(main, "down", 5)
	assert(backend.calls == [false], str(backend.calls))
	# It starts: the library took the hold itself, so nothing is asked for.
	life.stream_started()
	_seconds(main, "up", 3)
	assert(backend.calls == [false], str(backend.calls))

	# Given up after Wi-Fi was gone: it was let go already.
	backend.calls.clear()
	life.stream_terminated(true, -1)
	_seconds(main, "down", 3)
	life.fail()
	_seconds(main, "down", 3)
	assert(backend.calls == [false], str(backend.calls))

	# No such device (not a Steam Frame): the word is empty and nothing is lost.
	backend.calls.clear()
	life.stream_started()
	_seconds(main, "", 2)
	life.stream_terminated(true, -1)
	_seconds(main, "", 10)
	assert(backend.calls.is_empty())
	main.free()
	print("All scan hold tests passed")
	quit()
