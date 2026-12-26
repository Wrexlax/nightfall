extends SceneTree

# Steam Frame: a controller SteamVR has lost sight of (under a blanket, say)
# stays on at its last seen spot while it is touched or used, comes back on
# when a finger returns, and goes off when it is left alone.

class FakeHand:
	extends RefCounted
	var down := {}
	var trigger := 0.0
	func is_button_pressed(action: StringName) -> bool:
		return down.get(action, false)
	func get_float(action: StringName) -> float:
		return trigger if action == &"trigger" else 0.0
	func get_vector2(_action: StringName) -> Vector2:
		return Vector2.ZERO

class FakeSettings:
	extends RefCounted
	var cursor_follow := true
	var sleep_when_put_down := false
	var put_down_pointer := 0

class FakeMain:
	extends Node3D
	var right_hand: XRController3D
	var left_hand: XRController3D
	var controller_touch := ControllerTouch.new()
	var tracking_guard: ControllerTrackingGuard
	var _frame_model_managers := {}
	var is_xr_active := true
	var _is_using_hands := false
	var away := false
	var changes: Array = []
	var log_lines: Array[String] = []
	func _log(line: String) -> void:
		log_lines.append(line)
	func pointer_away() -> bool:
		return away
	func on_controller_tracking_changed(side: String, lost: bool) -> void:
		changes.append([side, lost])

const DT := 1.0 / 72.0
const SPOT := Vector3(0.2, 0.7, -0.4)
const HIGH := XRPose.XR_TRACKING_CONFIDENCE_HIGH
const LOW := XRPose.XR_TRACKING_CONFIDENCE_LOW
const NONE := XRPose.XR_TRACKING_CONFIDENCE_NONE

var _tracker: XRPositionalTracker
var main: FakeMain
var guard: ControllerTrackingGuard
var finger: FakeHand
var xi

# One frame, in the app's order: SteamVR's pose (or none) through the engine,
# the guard, then the sensors.
func _frame(confidence: int, xf := Transform3D()) -> void:
	if confidence == NONE:
		_tracker.invalidate_pose(&"aim")
	else:
		_tracker.set_pose(&"aim", xf, Vector3.ZERO, Vector3.ZERO, confidence)
	guard._step(DT, true)
	main.controller_touch.update("right", finger, DT)
	if main.away:
		main.controller_touch.forget_use("right")

func _frames(seconds: float, confidence: int, xf := Transform3D()) -> void:
	for i in int(seconds * 72.0):
		_frame(confidence, xf)

func _on() -> bool:
	return not guard.is_lost("right") and not guard.hide_model("right") and xi._controller_usable("right")

func _off() -> bool:
	return guard.is_lost("right") and guard.hide_model("right") and not guard.holding("right")

func _start(touched: bool) -> void:
	if guard:
		guard.free()
	guard = ControllerTrackingGuard.new()
	guard.setup(main)
	main.tracking_guard = guard
	main.controller_touch = ControllerTouch.new()
	main.log_lines.clear()
	main.changes.clear()
	main.away = false
	finger = FakeHand.new()
	_frames(0.5, HIGH, _seen(0.0))
	finger.down[&"grip_touch"] = true
	_frames(0.5, HIGH, _seen(0.1))
	if not touched:
		finger.down.clear()
		_frames(12.0, HIGH, _seen(0.1))
	assert(guard._hands["right"]["ever"] and _on())
	main.changes.clear()

func _seen(turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), SPOT)

func _no_pose() -> void:
	# In use: on, however long the finger stays (under two minutes).
	_start(true)
	_frames(60.0, NONE)
	assert(_on() and guard.holding("right"), "a finger on it: stays on")
	assert(main.right_hand.transform.origin.is_equal_approx(SPOT), "at its last seen spot")
	assert(main.changes.is_empty())
	# The sensors dropping out for a moment changes nothing.
	finger.down.clear()
	_frames(3.0, NONE)
	assert(_on())
	finger.down[&"trigger_touch"] = true
	_frames(1.0, NONE)
	finger.down.clear()
	_frames(9.5, NONE)
	assert(_on(), "not off before ten seconds")
	_frames(2.0, NONE)
	assert(_off(), "no finger for ten seconds: off")
	assert(main.changes[-1] == ["right", true])
	# Still out of sight, a finger back on it: on at once.
	finger.down[&"face_touch"] = true
	_frames(0.05, NONE)
	assert(_on() and main.changes[-1] == ["right", false], "a finger brings it back, unseen")
	# Resting against a leg: off after two minutes; a press brings it back.
	_frames(118.0, NONE)
	assert(_on())
	_frames(4.0, NONE)
	assert(_off(), "two minutes without a press: off")
	finger.trigger = 1.0
	_frames(0.05, NONE)
	assert(_on(), "a press brings it back")
	finger.trigger = 0.0
	# Seen again.
	_frames(0.5, HIGH, _seen(0.3))
	assert(_on() and not guard.holding("right"))
	assert(main.right_hand.transform.is_equal_approx(_seen(0.3)))

func _left_lying() -> void:
	# Put down and forgotten: as before, hidden at once and off after a second.
	_start(false)
	_frame(NONE)
	assert(guard.hide_model("right") and not guard.is_lost("right"))
	_frames(1.1, NONE)
	assert(_off())
	# Buttons on a controller nobody touches don't wake it (Y to dictate).
	finger.down[&"by_button"] = true
	_frames(0.5, NONE)
	assert(_off())

func _direction() -> void:
	# SteamVR gives only a direction, its place is a guess or nothing: the
	# pointer turns on the last seen spot, and the model is held there.
	_start(true)
	var guess := Vector3(0.9, 1.4, 0.3)
	_frames(1.0, LOW, Transform3D(Basis(Vector3.UP, 0.5), guess))
	assert(_on())
	assert(main.right_hand.transform.is_equal_approx(Transform3D(Basis(Vector3.UP, 0.5), SPOT)))
	assert((main._frame_model_managers["right"].position + guess).is_equal_approx(SPOT), "the model at the last seen spot")
	# Nothing for a while, then a direction again: turns once more.
	_frames(3.0, NONE)
	assert(_on() and main._frame_model_managers["right"].position == Vector3.ZERO)
	_frames(1.0, LOW, Transform3D(Basis(Vector3.UP, 0.9)))
	assert(_on())
	assert(main.right_hand.transform.is_equal_approx(Transform3D(Basis(Vector3.UP, 0.9), SPOT)), "a direction after nothing is used")
	# Left alone: off, though the direction keeps coming. A finger: on again.
	finger.down.clear()
	_frames(11.5, LOW, Transform3D(Basis(Vector3.UP, 0.9)))
	assert(_off(), "left alone with only a direction: off")
	finger.down[&"grip_touch"] = true
	_frames(0.05, LOW, Transform3D(Basis(Vector3.UP, 1.1)))
	assert(_on() and main.right_hand.transform.basis.is_equal_approx(Basis(Vector3.UP, 1.1)))
	_frames(0.5, HIGH, _seen(1.1))
	assert(_on() and main._frame_model_managers["right"].position == Vector3.ZERO)

func _steamvr_in_front() -> void:
	# A sensor stuck on while SteamVR is in front is no hand.
	_start(true)
	main.away = true
	_frames(1.5, NONE)
	assert(_off())
	finger.down.clear()
	main.away = false
	_frames(0.5, NONE)
	assert(_off(), "nobody on it when Nightfall is back")
	finger.down[&"grip_touch"] = true
	_frames(0.05, NONE)
	assert(_on())

func _log_lines() -> void:
	_start(true)
	_frames(3.0, NONE)
	var text := "\n".join(main.log_lines)
	assert(text.count("lost - holding its last tracked position") == 1 and text.contains("at the loss: aim none; in use, so it stays on"), text)
	assert(text.contains("2 s after the loss: aim none; SteamVR's model has turned unknown; in use"), text)
	# Back and forth every frame must not fill the log.
	var before := main.log_lines.size()
	for i in 200:
		_frame(LOW if i % 2 else NONE, _seen(0.1))
	assert(main.log_lines.size() - before < 8, str(main.log_lines.size() - before))

# main.gd: awake while held on, whatever Cursor Follow is set to; but with
# Capacitive Touch a hand off it still puts it to sleep.
func _awake() -> void:
	var app = load("res://main.gd").new()
	app.settings = AppSettings.new()
	app.xr_interaction = load("res://src/xr_interaction.gd").new(app)
	app.tracking_guard = guard
	app._controller_pose_initialized["right"] = true
	app.xr_interaction._last_known_right_pos = main.right_hand.position
	app.xr_interaction._last_known_right_rot = main.right_hand.rotation
	assert(app._hand_inactive_time("right", main.right_hand, 3.99, DT) > 3.99, "seen and still: rests as before")
	_frame(NONE)
	assert(guard.holding("right"))
	assert(app._hand_inactive_time("right", main.right_hand, 3.99, DT) == 0.0, "held on: awake")
	app.free()

var _ran := false

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	main = FakeMain.new()
	main.right_hand = XRController3D.new()
	main.right_hand.tracker = &"right_hand"
	main.right_hand.pose = &"aim"
	main._frame_model_managers["right"] = Node3D.new()
	root.add_child(main)
	main.add_child(main.right_hand)
	main.add_child(main._frame_model_managers["right"])
	_tracker = XRPositionalTracker.new()
	_tracker.type = XRServer.TRACKER_CONTROLLER
	_tracker.name = &"right_hand"
	XRServer.add_tracker(_tracker)
	xi = load("res://src/xr_interaction.gd").new(main)
	_no_pose()
	_left_lying()
	_direction()
	_steamvr_in_front()
	_log_lines()
	_start(true)
	_awake()
	guard.free()
	XRServer.remove_tracker(_tracker)
	main.queue_free()
	print("All frame_hidden_hand tests passed")
	quit()
	return true
