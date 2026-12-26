class_name LayerCensus
extends Node
## SteamVR limits how many layer pictures (swapchains) an app may hold ("Failed
## to get swapchain [XR_ERROR_LIMIT_REACHED]", then the keyboard or a
## controller's cursor missing). A layer holds its picture
## from the first time it is shown, and (Patch 0005) keeps it while hidden,
## until it leaves the scene tree or loses its viewport. This logs, whenever it
## changes, how many layers hold a picture and which, so a log shows the count
## at the moment SteamVR starts refusing.
##
## Layers that are often hidden for long give up their picture after
## FREE_AFTER_S hidden (their viewport is taken off and kept here), and get it
## back the frame they are shown again (drawn at once). The menu and keyboard
## keep theirs (opened often; making a picture anew costs SteamVR a moment).
const FREE_AFTER_S := 10.0
## Nightfall counts on 13 at most. A layer that can do without one (a grab bar: it has a copy
## in the 3D scene) takes a picture only while SPARE stay free, kept for what
## can't (a screen being added, a notice). Short of that, hidden layers give
## up their pictures after SHORT_FREE_AFTER_S instead of FREE_AFTER_S.
const LIMIT := 13
const SPARE := 1
const SHORT_FREE_AFTER_S := 1.0
const FREEABLE := ["CompMarkerLeftLayer", "CompMarkerRightLayer", "NoticeLayer", "LeftCompCursorLayer", "CompLaserLeftLayer", "CompScreenControlsQuad"]

## SteamVR's limit is not a fixed number of pictures (it seems to follow how
## big the pictures are: 12 to 14 have been held). So the refusal itself is
## watched for: the engine's "Failed to get swapchain [XR_ERROR_LIMIT_REACHED]"
## reaches RefusalLogger (Godot 4.5's Logger), and the count of pictures held
## at that moment becomes the limit counted on (effective_limit). The engine
## asks again every frame for a picture it was refused, so once a layer that
## can do without one gives its picture up, the refused one gets it. The limit
## goes back to LIMIT once the other layers hold RELEARN_BELOW fewer pictures
## than they did at the refusal.
const RELEARN_BELOW := 2
var effective_limit := LIMIT
var refusals := 0
var _limit_learned_at := -1
var _refusal_logger: RefusalLogger = null
var _seen_refusals := 0

class RefusalLogger extends Logger:
	var count := 0
	func _log_message(message: String, _error: bool) -> void:
		if message.contains("XR_ERROR_LIMIT_REACHED"):
			count += 1
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if code.contains("XR_ERROR_LIMIT_REACHED") or rationale.contains("XR_ERROR_LIMIT_REACHED"):
			count += 1

func _enter_tree() -> void:
	if _refusal_logger == null:
		_refusal_logger = RefusalLogger.new()
		OS.add_logger(_refusal_logger)

func _exit_tree() -> void:
	if _refusal_logger != null:
		OS.remove_logger(_refusal_logger)
		_refusal_logger = null

## A layer that took pictures just before a refusal was most likely the one
## refused: it lowers the limit to what was held before it took them.
func lower_limit(to: int) -> void:
	effective_limit = clampi(mini(effective_limit, to), 4, LIMIT)
	_limit_learned_at = held_count_without_controllers()

## Held pictures, the controllers' own left out (they come and go with room).
func held_count_without_controllers() -> int:
	_refresh_held()
	var n := 0
	for name in _held.values():
		if not String(name).begins_with("ControllerLayer"):
			n += 1
	return n

## Once a frame: a refusal since the last frame sets the limit counted on.
## A refusal while the screens are being rebuilt (a stream restart) can come
## with fewer held than SteamVR takes at other times, so after a quiet spell
## the census counts on LIMIT again: the controllers try their
## pair, and if SteamVR refuses they give way at once as before, and the
## next try waits twice as long (up to PROBE_MAX_S).
const PROBE_AFTER_S := 20.0
const PROBE_MAX_S := 320.0
var _probe_wait := PROBE_AFTER_S
var _quiet_s := 0.0
var _probing := false

func _watch_refusals(delta: float = 0.0) -> void:
	if _refusal_logger == null:
		return
	if notice_trying and _notice_layer.layer_viewport != null and _test_refuses():
		_test_refusals += 1
	var c := _refusal_logger.count + _test_refusals
	if c != _seen_refusals and notice_trying and _notice_refused(c):
		return
	if c == _seen_refusals and effective_limit < LIMIT:
		_quiet_s += delta
		if _quiet_s >= _probe_wait:
			_quiet_s = 0.0
			_probing = true
			effective_limit = LIMIT
			_limit_learned_at = -1
			if log_to.is_valid():
				log_to.call("[LAYERS] no refusal for %d s: counting on %d again" % [int(_probe_wait), LIMIT])
			return
	elif c == _seen_refusals and _probing:
		_quiet_s += delta
		if _quiet_s >= PROBE_AFTER_S:
			# The try held: the next lowering starts from the short wait.
			_probing = false
			_probe_wait = PROBE_AFTER_S
	if c != _seen_refusals:
		_quiet_s = 0.0
		if _probing:
			_probing = false
			_probe_wait = minf(_probe_wait * 2.0, PROBE_MAX_S)
		# Each picture refused this frame is one held layer without its
		# picture (the engine asks again for it every frame), so the limit is
		# what is held less those.
		var refused_now := c - _seen_refusals
		_seen_refusals = c
		refusals += 1
		var held := held_count()
		effective_limit = clampi(mini(effective_limit, held - refused_now), 4, LIMIT)
		_limit_learned_at = held_count_without_controllers()
		if log_to.is_valid():
			var watch = root.get("_session_watch") if root else null
			var where := "" if watch == null else (" (Nightfall in focus)" if watch.focused else " (SteamVR's dashboard over Nightfall)")
			log_to.call("[LAYERS] SteamVR refused a layer picture with %d held%s: counting on %d from now" % [held, where, effective_limit])
	elif effective_limit < LIMIT and _limit_learned_at >= 0 \
			and held_count_without_controllers() <= _limit_learned_at - RELEARN_BELOW:
		effective_limit = LIMIT
		_limit_learned_at = -1
		if log_to.is_valid():
			log_to.call("[LAYERS] fewer pictures held than at the last refusal: counting on %d again" % LIMIT)

var log_to := Callable()
var root: Node
var _held := {}
var _last := ""
var _wait := 0.0
var _hidden_at := {}
var _freed: Array = []
var _refreshed_frame := -1

## Notices. A notice needs a layer picture just when it comes up, whatever else
## is shown. Short of one, the main screen's grab bar goes to its copy in the
## 3D scene until the notice has gone; with no grab bar layer up, a hidden
## layer gives its picture up; after that the controllers give way (as for any
## refusal, see ControllerLayers). If SteamVR still refuses, the notice is
## drawn without a layer (CompositionLayerManager).
const BAR := "CompScreenControls"
## SteamVR may go on refusing for a few frames after a picture was given up.
const NOTICE_GRACE_MS := 100
## A notice is up and SteamVR hasn't taken it yet for certain.
var notice_trying := false
## Counts up for every frame with a refusal while notice_trying.
var notice_refusals := 0
## The grab bar gave its picture to a notice (out), and may take it back (back).
var bar_out := false
var bar_back := false
var _notice_grace_until := 0
var _notice_places := 0
var _notice_layer: OpenXRCompositionLayer = null
var _notice_told := false
## For testing on the headset: the file user://notice-test.txt, read when
## Nightfall starts, holds 1, 2 or 3. Notices then count as refused until one
## layer has given its picture up (1), until the controllers have too (2), or
## always (3). Without the file nothing changes.
var test_step := 0
var _test_refusals := 0

func _ready() -> void:
	if FileAccess.file_exists("user://notice-test.txt"):
		test_step = clampi(FileAccess.get_file_as_string("user://notice-test.txt").strip_edges().to_int(), 0, 3)
		if log_to.is_valid():
			log_to.call("[NOTICE] test file found: notices count as refused, step %d" % test_step)

func _test_refuses() -> bool:
	match test_step:
		1: return _notice_places == 0
		2: return _notice_places == 0 or held_count() > held_count_without_controllers()
		3: return true
	return false

## Called just before a notice's layer is shown.
func notice_starts(layer: OpenXRCompositionLayer) -> void:
	notice_trying = true
	_notice_layer = layer
	_notice_places = 0
	_notice_told = false
	_notice_grace_until = 0
	_refreshed_frame = -1
	_refresh_held()
	if not _held.has(layer.get_instance_id()) and _held.size() >= effective_limit:
		var held := _held.size()
		var gave := _place_for_notice()
		if not gave.is_empty():
			_notice_grace_until = Time.get_ticks_msec() + NOTICE_GRACE_MS
		if log_to.is_valid():
			log_to.call("[NOTICE] a notice with %d of %d layer pictures held: %s" % [held, effective_limit, "nothing to give up first" if gave.is_empty() else gave + " gave its picture up"])

## SteamVR has taken the notice, or it is drawn without a layer from now on.
func notice_settled() -> void:
	notice_trying = false

## The notice has gone. The grab bar gets its place back at once.
func notice_ends(layer: OpenXRCompositionLayer) -> void:
	notice_trying = false
	if bar_out:
		bar_out = false
		bar_back = true
		give_picture_up(layer)

## Takes a layer's picture away until it is shown again.
func give_picture_up(layer: OpenXRCompositionLayer) -> void:
	if layer.layer_viewport != null:
		_free_picture(layer)
		_refreshed_frame = -1

## A refusal while a notice comes up; true when it is dealt with here.
func _notice_refused(c: int) -> bool:
	notice_refusals += 1
	var now := Time.get_ticks_msec()
	if now >= _notice_grace_until:
		_refreshed_frame = -1 # the notice's own layer counts too
		var held := held_count()
		var gave := _place_for_notice()
		if gave.is_empty():
			if _notice_told:
				_seen_refusals = c
				return true
			_notice_told = true # once: the controllers give way
			return false
		_quiet_s = 0.0
		effective_limit = clampi(mini(effective_limit, held - 1), 4, LIMIT)
		_limit_learned_at = held_count_without_controllers()
		_notice_grace_until = now + NOTICE_GRACE_MS
		if log_to.is_valid():
			log_to.call("[NOTICE] SteamVR refused a layer picture with %d held while a notice came up: %s gave its picture up" % [held, gave])
	_seen_refusals = c
	return true

func _place_for_notice() -> String:
	for id in _held:
		var l := instance_from_id(id) as OpenXRCompositionLayer
		if l != null and String(l.name).begins_with(BAR):
			give_picture_up(l)
			bar_out = true
			_notice_places += 1
			return "the grab bar"
	if free_hidden_for_room(1, "a notice") > 0:
		_notice_places += 1
		return "a hidden layer"
	return ""

## Whether `layer` may take (or keep) a layer picture without using up the
## spare ones: it holds one already, or there is room for one more.
func has_room_for(layer: OpenXRCompositionLayer) -> bool:
	_refresh_held()
	if String(layer.name).begins_with(BAR):
		if bar_out:
			return false
		if bar_back:
			# Back to the place it had: the spare one counts too, this once.
			bar_back = not _held.has(layer.get_instance_id())
			return _held.size() < effective_limit or not bar_back
	return _held.has(layer.get_instance_id()) or _held.size() < effective_limit - SPARE

## Layers that give their pictures up when hidden and something else
## (the controllers) is waiting for room: the often-hidden ones, and the menu
## and keyboard, which otherwise keep theirs while closed (Patch 0005; opened
## often). Shown again, each gets its picture back at once (see _process).
const ROOM_GIVERS := ["CompUILayer", "CompKBLayer"]

## Frees the pictures of up to `wanted` hidden layers that can give theirs up;
## how many were freed.
func free_hidden_for_room(wanted: int, for_what := "the controllers") -> int:
	if root == null or wanted <= 0:
		return 0
	var freed := 0
	for n in root.find_children("*", "OpenXRCompositionLayer", true, false):
		if freed >= wanted:
			break
		var l := n as OpenXRCompositionLayer
		var name := String(l.name)
		if l.is_visible_in_tree() or l.layer_viewport == null or not (freeable(name) or name in ROOM_GIVERS):
			continue
		if not _held.has(l.get_instance_id()):
			continue
		_free_picture(l)
		freed += 1
	if freed > 0:
		_refreshed_frame = -1
		if log_to.is_valid():
			log_to.call("[LAYERS] %d hidden layer%s gave %s picture up for %s" % [freed, "" if freed == 1 else "s", "its" if freed == 1 else "their", for_what])
	return freed

func _free_picture(l: OpenXRCompositionLayer) -> void:
	l.set_meta("nf_freed_viewport", l.layer_viewport)
	# Taking the viewport off a hidden layer keeps its picture (Patch 0005
	# suspends it); hiding it again with no viewport is what frees it.
	l.set_layer_viewport(null)
	l.visible = true
	l.visible = false
	_held.erase(l.get_instance_id())
	_hidden_at.erase(l.get_instance_id())
	if not (l in _freed):
		_freed.append(l)

## How many layer pictures are held now (for ControllerLayers).
func held_count() -> int:
	_refresh_held()
	return _held.size()

static func room_left(held: int) -> bool:
	return held < LIMIT - SPARE

## Which layers hold a picture now: shown with a viewport, or shown before and
## kept (Patch 0005) while hidden; none without a viewport. Once a frame at most.
func _refresh_held() -> void:
	var f := Engine.get_process_frames()
	if f == _refreshed_frame or root == null:
		return
	_refreshed_frame = f
	var seen := {}
	for n in root.find_children("*", "OpenXRCompositionLayer", true, false):
		var l := n as OpenXRCompositionLayer
		var id := l.get_instance_id()
		seen[id] = true
		if l.is_visible_in_tree() and l.layer_viewport != null:
			_held[id] = String(l.name)
		elif l.layer_viewport == null:
			_held.erase(id)
	for id in _held.keys():
		if not seen.has(id):
			_held.erase(id)

static func freeable(layer_name: String) -> bool:
	for f in FREEABLE:
		if layer_name.begins_with(f):
			return true
	return false

func _process(delta: float) -> void:
	_watch_refusals(delta)
	# Every frame: a freed layer shown again gets its picture back at once.
	for i in range(_freed.size() - 1, -1, -1):
		var l = _freed[i]
		if not is_instance_valid(l):
			_freed.remove_at(i)
			continue
		if l.visible and l.layer_viewport == null:
			var vp: SubViewport = l.get_meta("nf_freed_viewport")
			l.remove_meta("nf_freed_viewport")
			_freed.remove_at(i)
			if is_instance_valid(vp):
				l.set_layer_viewport(vp)
				vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_wait -= delta
	if _wait > 0.0 or root == null:
		return
	_wait = 1.0
	var now := Time.get_ticks_msec() / 1000.0
	_refresh_held()
	var free_after := FREE_AFTER_S if _held.size() < effective_limit - SPARE else SHORT_FREE_AFTER_S
	var showing: Array = []
	var seen := {}
	for n in root.find_children("*", "OpenXRCompositionLayer", true, false):
		var l := n as OpenXRCompositionLayer
		var id := l.get_instance_id()
		seen[id] = true
		if freeable(String(l.name)) and l.layer_viewport != null:
			if l.is_visible_in_tree():
				_hidden_at.erase(id)
			elif not _hidden_at.has(id):
				_hidden_at[id] = now
			elif now - float(_hidden_at[id]) >= free_after:
				_hidden_at.erase(id)
				l.set_meta("nf_freed_viewport", l.layer_viewport)
				# Taking the viewport off a hidden layer keeps its picture
				# (Patch 0005 suspends it); hiding it again with no viewport
				# is what frees it (the engine clears a layer hidden then).
				l.set_layer_viewport(null)
				l.visible = true
				l.visible = false
				_freed.append(l)
		if l.is_visible_in_tree() and l.layer_viewport != null:
			_held[id] = String(l.name)
			showing.append(String(l.name))
		elif l.layer_viewport == null:
			_held.erase(id)
	for id in _held.keys():
		if not seen.has(id):
			_held.erase(id)
	for id in _hidden_at.keys():
		if not seen.has(id):
			_hidden_at.erase(id)
	var names: Array = _held.values()
	names.sort()
	var line := "%d holding pictures, %d showing: %s" % [names.size(), showing.size(), ", ".join(names)]
	if line != _last:
		_last = line
		if log_to.is_valid():
			log_to.call("[LAYERS] " + line)
