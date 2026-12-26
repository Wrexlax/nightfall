class_name PcCursorWatch
extends Node

## Steam Frame: keeps one question open to this stream's Meteor about
## the PC's cursor (MeteorClient.cursor_shape), so the VR cursor can take its
## shape (PcCursorShapes). Meteor answers when the cursor changes, or after
## a few seconds if it doesn't, and is asked again at once.
##
## Only asked while it means something: a stream through a Meteor that tells
## ("cursor-shape", this port's Meteor on Windows), Cursor Type: Pointer, the PC's
## cursor following the pointer (else the PC's cursor is somewhere else, and
## its shape is about that place), and Nightfall being shown: not
## while the headset is off or something else is in front for more than
## HIDDEN_MSEC (the brief blinks of a few ms don't count).

const POINTER_MODE := 1
const CHECK_SECONDS := 1.0
const HIDDEN_MSEC := 2000

var main: Node
## The shape the VR cursor shows on a stream screen (PcCursorShapes.ARROW
## when not asking; PcCursorShapes.OTHER for a cursor Meteor can't tell).
var shape := PcCursorShapes.ARROW
## The last name Meteor gave, which the next question says it has seen.
var _heard := PcCursorShapes.ARROW
var _asking := false
var _failures := 0
var _check_wait := 0.0

func setup(owner: Node) -> void:
	main = owner
	name = "PcCursorWatch"
	owner.add_child(self)

## Whether the pointer holds one of the PC's mouse buttons.
func _held() -> bool:
	return bool(main.was_clicking) or bool(main.was_right_clicking)

func _process(delta: float) -> void:
	if _heard == PcCursorShapes.OTHER and shape != PcCursorShapes.OTHER and not _held():
		_show(PcCursorShapes.OTHER) # let go: a kept shape ends
	_check_wait -= delta
	if _check_wait > 0.0:
		return
	_check_wait = CHECK_SECONDS
	if not _asking and wanted():
		_ask()
	elif not wanted():
		_show(PcCursorShapes.ARROW)

static func wanted_for(streaming: bool, meteor_tells: bool, cursor_mode: int, following: bool, hidden_msec: int = 0) -> bool:
	return streaming and meteor_tells and cursor_mode == POINTER_MODE and following and hidden_msec < HIDDEN_MSEC

func wanted() -> bool:
	var session = main.get("_session_watch")
	return wanted_for(bool(main.is_streaming),
		main.stream_manager != null and main.stream_manager.meteor_tells_cursor_shape(),
		int(main.settings.cursor_mode),
		main.xr_interaction != null and main.xr_interaction.is_cursor_following(),
		session.hidden_for_msec() if session != null else 0)

var _changes := 0

func _ask() -> void:
	_asking = true
	_changes = 0
	main._log("[CURSOR] asking Meteor which cursor the PC shows, for the VR cursor's shape")
	while is_inside_tree() and wanted():
		var answer: String = await main.stream_manager.meteor_cursor_shape(_heard)
		if not is_inside_tree():
			return
		if answer.is_empty():
			# No answer (Meteor closed or restarting, the network
			# gone): the plain arrow rather than the last shape heard.
			_heard = PcCursorShapes.ARROW
			_show(PcCursorShapes.ARROW)
			_failures += 1
			if _failures == 3:
				main._log("[CURSOR] Meteor hasn't said what the PC's cursor is three times running; asking less often")
			await get_tree().create_timer(minf(2.0 * _failures, 10.0)).timeout
			continue
		if _failures >= 3:
			main._log("[CURSOR] Meteor answers again")
		_failures = 0
		_heard = answer
		_show(PcCursorShapes.after(shape, answer, _held()) if wanted() else PcCursorShapes.ARROW)
	_asking = false
	_heard = PcCursorShapes.ARROW
	_show(PcCursorShapes.ARROW)
	main._log("[CURSOR] stopped asking (the shape changed %d times)" % _changes)

func _show(wanted_shape: String) -> void:
	if wanted_shape == shape:
		return
	shape = wanted_shape # the cursor's picture is redrawn every frame it shows
	_changes += 1
