class_name PcMouseWatch
extends Node

## Steam Frame: with Hide PC Cursor on, shows the PC's cursor while someone
## moves the PC's own mouse, and hides it again a few seconds after they stop.
##
## Keeps one question open to this stream's Meteor (MeteorClient.mouse_moves),
## which answers when that changes, or after a few seconds. Meteor tells the
## mouse from the headset's own pointer; one that can't ("mouse-moves" isn't in
## its answer) is never asked, and Hide PC Cursor works as without this. Only
## on a host that is told plainly to show or hide: the shortcut's state can't
## be read, so it isn't pressed back and forth.

const CHECK_SECONDS := 1.0

var main: Node
var _moving := false
var _asking := false
var _check_wait := 0.0

func setup(owner: Node) -> void:
	main = owner
	name = "PcMouseWatch"
	owner.add_child(self)

func _process(delta: float) -> void:
	_check_wait -= delta
	if _check_wait > 0.0 or _asking:
		return
	_check_wait = CHECK_SECONDS
	if wanted():
		_ask()

static func wanted_for(streaming: bool, meteor_tells: bool, hidden_plainly: bool, hidden_msec: int = 0) -> bool:
	return streaming and meteor_tells and hidden_plainly and hidden_msec < PcCursorWatch.HIDDEN_MSEC

func wanted() -> bool:
	var session = main.get("_session_watch")
	return wanted_for(bool(main.is_streaming),
		main.stream_manager != null and main.stream_manager.meteor_tells_mouse(),
		main.settings_controller != null and main.settings_controller.pc_cursor_hidden_plainly(),
		session.hidden_for_msec() if session != null else 0)

func _ask() -> void:
	_asking = true
	_moving = false
	var failures := 0
	while is_inside_tree() and wanted():
		var answer: int = await main.stream_manager.meteor_mouse_moves(_moving)
		if not is_inside_tree():
			return
		_moving = answer == 1
		# No answer counts as no movement: the choice, Hide, is back in force.
		main.settings_controller.pc_mouse_moves(_moving)
		if answer < 0:
			failures += 1
			await get_tree().create_timer(minf(2.0 * failures, 10.0)).timeout
		else:
			failures = 0
	if is_inside_tree():
		main.settings_controller.pc_mouse_moves(false)
	_asking = false
