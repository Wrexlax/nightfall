class_name FrameSteamVRView
extends RefCounted
## Steam Frame: the Background "SteamVR" - SteamVR's own surroundings (whatever
## is chosen in SteamVR's settings, the moving Aurora included) behind
## Nightfall's screen, menu and keyboard.
##
## Only an OpenVR app can ask for them, so the helper does it
## (overlay/nightfall-overlay --surroundings): this writes what is wanted into
## logs/surroundings-want, and the helper writes what it did into
## logs/surroundings-state. SteamVR covers Nightfall's own 3D picture with them
## and leaves the layers visible. It also draws its own controllers, so
## Nightfall's are hidden while the surroundings are on (`showing`).

const WANT_FILE := "logs/surroundings-want"
const STATE_FILE := "logs/surroundings-state"
## Wanted this long without the helper answering: say so, once.
const ANSWER_S := 8.0
## No longer wanted this long: Nightfall's controllers come back even if the
## helper never said "off".
const RELEASE_S := 2.0

var folder: String
var log_to := Callable()
## The surroundings are up: SteamVR's controllers show, Nightfall's hide.
var showing := false
## Wanted for a while and not up; true for the one tick() that noticed.
var gave_up := false

var _want := false
var _written := false
var _since := 0.0
var _told := false

func _init(app_folder: String, log_callable := Callable()) -> void:
	folder = app_folder
	log_to = log_callable

## Whether the surroundings can show now. With Passthrough or SteamVR's room
## view on, the room shows instead; a screen drawn in the 3D scene would be
## covered by them.
static func can_show(chosen: bool, passthrough: bool, room_view: bool, screen_in_scene: bool, other_owner: bool) -> bool:
	return chosen and not passthrough and not room_view and not screen_in_scene and not other_owner

## Called several times a second. Returns whether `showing` changed.
func tick(delta: float, want: bool) -> bool:
	gave_up = false
	if want != _want or not _written:
		_want = want
		_since = 0.0
		_told = false
		# Never chosen: no file is written at all.
		if want or _written:
			_write(want)
	else:
		_since += delta
	var up := false
	if _written:
		up = _read_state() == "on" and (_want or _since < RELEASE_S)
		if _want and not up and not _told and _since >= ANSWER_S:
			_told = true
			gave_up = true
			_log("[SURROUNDINGS] asked for %.0f s ago, not up" % _since)
	if up == showing:
		return false
	showing = up
	_log("[SURROUNDINGS] SteamVR's surroundings %s" % ("on, Nightfall's controllers hidden" if up else "off, Nightfall's controllers back"))
	return true

func _write(want: bool) -> void:
	var f := FileAccess.open(folder.path_join(WANT_FILE), FileAccess.WRITE)
	if f == null:
		_log("[SURROUNDINGS] can't write %s (%s)" % [WANT_FILE, error_string(FileAccess.get_open_error())])
	else:
		f.store_line("on" if want else "off")
		f.close()
	_written = true
	_log("[SURROUNDINGS] asked SteamVR's surroundings %s" % ("on" if want else "off"))

func _read_state() -> String:
	var f := FileAccess.open(folder.path_join(STATE_FILE), FileAccess.READ)
	return f.get_as_text().strip_edges() if f else ""

func _log(line: String) -> void:
	if log_to.is_valid():
		log_to.call(line)
