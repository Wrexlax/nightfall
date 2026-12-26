extends SceneTree

## Cursor Follow: Capacitive Touch: the PC's cursor goes on following a
## controller no finger is on (XRInteraction.follow_asleep()), in the app's own
## main.gd, a frame at a time: where it moves, when it stops, and that nothing
## but positions is ever sent.

class Backend extends StreamBackend:
	var moves: Array[Vector2i] = []
	var buttons := 0
	func send_mouse_position_event(x: int, y: int, _ref_x: int, _ref_y: int):
		moves.append(Vector2i(x, y))
	func send_mouse_button_event(_action, _button):
		buttons += 1
	func set_cursor_visible(_host: int, _visible: bool, done: Callable):
		done.call({"status": "success"})

class Touch extends ControllerTouch:
	var finger := false
	func update(_side: String, _hand: Object, _delta: float) -> void: pass
	func put_down(_side: String) -> bool: return not finger
	func forget_use(_side: String) -> void: pass

class Guard extends ControllerTrackingGuard:
	var lost := false
	func is_lost(_side: String) -> bool: return lost
	func holding(_side: String) -> bool: return false

class Screen extends VRScreen:
	func _ready() -> void: pass # no scene round it

const DT := 1.0 / 72.0

var app
var hand := XRController3D.new()
var screen := Screen.new()
var backend := Backend.new(null)
var touch := Touch.new()
var idle := 0.0
var there := false

## `seconds` of frames; `step`: how far the controller moves in each, sideways.
func _frames(seconds: float, step := 0.0) -> int:
	var before := backend.moves.size()
	for i in int(seconds * 72.0):
		hand.position.x += step if i % 40 < 20 else -step # to and fro, as in a lap
		idle = app._hand_inactive_time("right", hand, idle, DT)
		# What _update_cursor_layer() does with it, once a frame.
		there = app.pointer_put_down_hidden() and app.xr_interaction.follow_asleep(screen, screen.global_transform * Vector3(hand.position.x, 0.1, 0.0))
	return backend.moves.size() - before

var _ran := false

func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	app = load("res://main.gd").new()
	app.settings = AppSettings.new()
	var st: AppSettings = app.settings
	st.cursor_mode = AppSettings.CURSOR_MODE_POINTER
	st.cursor_follow = true
	st.sleep_when_put_down = true
	st.put_down_pointer = AppSettings.PUT_DOWN_DIMMED
	st.frame_hide_pc_cursor = true
	app.device_is_steam_frame = true
	app.is_xr_active = true
	app.session_lifecycle.media_active = true
	app.stream_backend = backend
	app.controller_touch = touch
	app.xr_interaction = load("res://src/xr_interaction.gd").new(app)
	app.settings_controller = SettingsController.new(app)
	app.settings_controller._cursor_hidden_by = "request"
	app.screen_sources = ScreenSources.new(app, "Linux")
	app.layout = ScreenLayout.new()
	app.layout.frame_size = Vector2i(1920, 1080)
	screen.main = app
	screen.curvature = 0
	screen.monitor = ScreenLayout.MonitorSpec.new()
	screen.monitor.frame_rect = Rect2i(0, 0, 1920, 1080)
	root.add_child(screen)
	root.add_child(hand)
	var xi = app.xr_interaction
	var mouse: Callable = app.settings_controller.pc_mouse_moves
	_frames(0.1, 0.004)
	assert(_frames(1.0, 0.004) > 20 and there, "it follows a controller that moves with no finger on it")
	assert(Rect2i(0, 0, 1920, 1080).has_point(backend.moves[-1]))

	# In a lap, the controller moving, and the PC's own mouse in use: the
	# headset sends nothing at all, and starts again only once the mouse stops.
	mouse.call(true)
	assert(_frames(10.0, 0.004) == 0 and not there, "the mouse has the cursor to itself")
	mouse.call(false)
	assert(_frames(1.0, 0.004) > 20 and there, "the mouse has stopped: it follows again")

	# Lying still: it stops by itself, and starts again when it is moved.
	_frames(4.2)
	assert(_frames(3.0) == 0 and app._asleep_still["right"] >= 4.0)
	xi._last_follow_pt = Vector2i(5, 5) # the PC's cursor is somewhere else by now
	assert(_frames(0.5) == 0 and not there, "left alone there, and the shape is not taken from it")
	assert(_frames(1.0, 0.004) > 20 and there)

	# Not with PC Cursor, Off, a held button or grab, a pad, or out of sight.
	st.cursor_mode = AppSettings.CURSOR_MODE_HIDDEN
	assert(_frames(1.0, 0.004) == 0, "PC Cursor lets go")
	st.cursor_mode = 0 # Circle
	assert(_frames(1.0, 0.004) > 20, "Circle follows too")
	st.cursor_follow = false
	assert(not xi.follow_asleep(screen, Vector3(0.7, 0.3, 0.0)))
	st.cursor_follow = true
	app.was_clicking = true
	assert(_frames(1.0, 0.004) == 0, "never a drag")
	app.was_clicking = false
	app.grabbed_corner_idx = 1
	assert(_frames(1.0, 0.004) == 0)
	app.grabbed_corner_idx = -1
	var guard := Guard.new()
	app.tracking_guard = guard
	guard.lost = true
	assert(_frames(1.0, 0.004) == 0, "out of the headset's sight")
	guard.lost = false
	assert(_frames(1.0, 0.004) > 20)
	xi.park_host_cursor()
	backend.moves.clear()
	assert(not xi.follow_asleep(screen, screen.global_transform * Vector3(hand.position.x, 0.1, 0.0)) and backend.moves.is_empty(), "parked: until it moves away")

	# Stay Active: the pointer works on while the controller moves, longer than
	# it takes to rest; the PC's cursor follows, but not against the mouse.
	st.put_down_pointer = AppSettings.PUT_DOWN_STAYS
	_frames(6.0, 0.004)
	assert(idle < 1.0, "a moving controller doesn't go to rest")
	assert(xi.is_cursor_following())
	mouse.call(true)
	assert(not xi.is_cursor_following())
	mouse.call(false)
	st.cursor_mode = AppSettings.CURSOR_MODE_HIDDEN
	assert(not xi.is_cursor_following())
	touch.finger = true
	_frames(0.1)
	assert(xi.is_cursor_following(), "a finger is back")

	assert(backend.buttons == 0 and app.grabbed_node == null, "no button is ever pressed")
	# Both ways it is drawn (Dim, Hide) go through the one place that sends.
	var code := FileAccess.get_file_as_string("res://main.gd")
	assert(code.count("xr_interaction.follow_asleep(") == 2)
	guard.free()
	app.free()
	print("All follow asleep tests passed")
	quit()
	return true
