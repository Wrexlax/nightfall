class_name ControllerTouch
extends RefCounted

## Steam Frame: is a hand on this controller?
##
## The Frame controllers have capacitive touch sensors on the grip, trigger,
## thumbstick and face buttons (Steamworks, "Steam Frame input"; bound in
## openxr_action_map.tres). A controller lying in a lap or on a desk moves
## with whatever it rests on, so movement alone can't tell it from one being
## held: its pointer wanders over the screen and drags the PC's mouse along.
## With no finger on any sensor for PUT_DOWN_AFTER seconds, it counts as put
## down (Control > Cursor Follow: Capacitive Touch; main._hand_inactive_time()).
##
## Which sensors: all of them (trigger, grip, thumbstick, and "face_touch":
## A B X Y, Menu, the bumper; on the left the D-pad, View, the bumper). With
## only trigger, thumbstick and grip the pointer is slow to come back on
## pick-up and drops out in the hand, because the grip sensor needs a firm
## squeeze and a relaxed thumb rests by the buttons. The A sensor flickers
## ten times a second with a thumb near it; PUT_DOWN_AFTER rides over that.
## No sensor fires with the controller lying on a desk or in a lap.
##
## Nothing is trusted until that controller has reported a touch at least
## once, so gloves, a runtime without these sensors or a refused binding
## leave things exactly as they were. A pulled trigger or grip, or a pushed
## thumbstick, counts as a hand whatever the sensors say.
##
## Each sensor (and the trigger, grip and thumbstick) counts only once it has
## been seen off: one that reads on from the start and never lets go is not a
## finger, and would keep the controller from ever counting as put down. What
## stays on for a minute or more is noted for the log (take_notes()).
##
## The other buttons do not: they go on working on a sleeping controller
## without waking its pointer: holding Y to dictate with the controller lying
## in a lap would otherwise wake the pointer, which would then move the PC's
## cursor for as long as the button was held.

const TOUCH_ACTIONS: Array[StringName] = [&"grip_touch", &"trigger_touch", &"primary_touch", &"face_touch"]
const PUT_DOWN_AFTER := 0.6
## A sensor on this long without a break is noted for the log, and again
## after each further NOTE_AGAIN_AFTER.
const NOTE_AFTER := 60.0
const NOTE_AGAIN_AFTER := 300.0
## A controller out of the headset's sight (ControllerTrackingGuard) stays on
## while it is in use: no longer than this without a finger on it (the sensors
## drop out for a second or so in a hand that is holding still)...
const IN_USE_UNTOUCHED := 10.0
## ...and no longer than this without a press or a new touch, so one left
## resting against a leg doesn't stay on for good.
const IN_USE_IDLE := 120.0

var _seen := {}       # side -> true once that controller has reported a touch
var _untouched := {}  # side -> seconds since anything touched or pressed it
var _trusted := {}    # "side:signal" -> true once that signal has been seen off
var _on_for := {}     # "side:signal" -> seconds it has been on without a break
var _note_at := {}    # "side:signal" -> the next length of time to note it at
var _notes: Array[String] = []
var _since_hand := {} # side -> seconds since a finger or a press, for in_use()
var _since_use := {}  # side -> seconds since a press or a new touch, for in_use()

## Call once a frame for each controller.
func update(side: String, hand: Object, delta: float) -> void:
	if hand == null:
		return
	var touching := false
	var pressing := false
	var signals := _signals(hand)
	for name in signals:
		var key: String = side + ":" + name
		if not signals[name]:
			_trusted[key] = true
			_on_for[key] = 0.0
			_note_at[key] = NOTE_AFTER
			continue
		_on_for[key] = float(_on_for.get(key, 0.0)) + delta
		if _on_for[key] >= float(_note_at.get(key, NOTE_AFTER)):
			_note_at[key] = float(_note_at.get(key, NOTE_AFTER)) + NOTE_AGAIN_AFTER
			_notes.append("%s controller: %s on for %d s without a break%s" % [side, name, roundi(_on_for[key]),
				"" if _trusted.get(key, false) else " (on from the start and never seen off: not counted as a hand)"])
		if not _trusted.get(key, false):
			continue
		if name.ends_with("_touch"):
			touching = true
		else:
			pressing = true
	if touching:
		_seen[side] = true
		_untouched[side] = 0.0
	elif pressing:
		_untouched[side] = 0.0
	else:
		_untouched[side] = float(_untouched.get(side, 0.0)) + delta
	_note_use(side, hand, touching, pressing, delta)

func _note_use(side: String, hand: Object, touching: bool, pressing: bool, delta: float) -> void:
	var before: float = _since_hand.get(side, INF)
	_since_use[side] = float(_since_use.get(side, INF)) + delta
	if not touching and not pressing:
		_since_hand[side] = before + delta
		return
	_since_hand[side] = 0.0
	# A and B, X and Y keep a controller in use going, but don't put it back
	# in use by themselves (see the class's note on the face buttons).
	if pressing or before >= PUT_DOWN_AFTER or hand.is_button_pressed(&"ax_button") or hand.is_button_pressed(&"by_button"):
		_since_use[side] = 0.0

## Someone is using this controller: a finger on it within IN_USE_UNTOUCHED
## seconds, and a press or a new touch within IN_USE_IDLE.
func in_use(side: String) -> bool:
	return float(_since_hand.get(side, INF)) < IN_USE_UNTOUCHED and float(_since_use.get(side, INF)) < IN_USE_IDLE

## While SteamVR or another app has the focus the sensors keep their last
## reading, so they say nothing about a hand.
func forget_use(side: String) -> void:
	_since_hand[side] = INF
	_since_use[side] = INF

## The sensors work on this controller and no hand has been on it for a moment.
func put_down(side: String) -> bool:
	return _seen.get(side, false) and float(_untouched.get(side, 0.0)) >= PUT_DOWN_AFTER

## Whether this controller's sensors have been seen working.
func known(side: String) -> bool:
	return _seen.get(side, false)

## Lines for the log since the last call (see NOTE_AFTER).
func take_notes() -> Array[String]:
	var out := _notes
	_notes = []
	return out

## Everything that can mean a hand, by name: the touch sensors, and the
## trigger, grip and thumbstick being worked (through cloth, say).
static func _signals(hand: Object) -> Dictionary:
	var out := {}
	for action in TOUCH_ACTIONS:
		out[String(action)] = hand.is_button_pressed(action)
	out["trigger pulled"] = hand.get_float(&"trigger") > 0.1
	out["grip squeezed"] = hand.get_float(&"grip") > 0.1
	var stick: Vector2 = hand.get_vector2(&"primary")
	out["thumbstick pushed"] = absf(stick.x) > 0.1 or absf(stick.y) > 0.1
	return out
