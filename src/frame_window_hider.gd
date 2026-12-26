class_name FrameWindowHider
extends RefCounted

## Steam Frame: puts Nightfall's windows out of sight while SteamVR shows
## something of its own, and back afterwards.
##
## Dashboard: while SteamVR has the headset's focus, Nightfall's keyboard goes
## away. It can't type then (Nightfall gets no controller input), and beside
## the dashboard it passes for SteamVR's own keyboard.
##
## Room view (the Steam button pressed twice), only with Hide Windows in Room
## View on: the screens, the menu and the keyboard go away as room view comes
## on, so the whole room shows at once.
##
## What was open comes back when that ends; what was closed stays closed.
## Anything opened by hand during room view stays, and is left alone after it.

## The headset's proximity sensor sometimes says "not worn" for an instant,
## which takes the focus away too. SteamVR shows nothing of Nightfall then, so
## only time spent without the focus but still shown counts, and the keyboard
## doesn't come and go with every such blip.
const DASHBOARD_AFTER_S := 0.15

const NOBODY := &""
const DASHBOARD := &"dashboard"
const ROOM := &"room"

var main: Node
## SteamVR's dashboard (or another app) is in front.
var dashboard_up := false
## Room view is on and the windows were hidden for it. Settled as room view
## comes on: switching the setting on during it waits for the next time.
var hidden_for_room := false
var _room_was_on := false
var _away_s := 0.0
## Who put the keyboard away, to bring it back when that one is done.
var _keyboard_by := NOBODY
var _menu_hidden := false
var _screens_hidden := false

func _init(owner: Node) -> void:
	main = owner

func process(delta: float, away: bool, shown: bool, room_view: bool, hide_in_room_view: bool) -> void:
	_follow_room_view(room_view, hide_in_room_view)
	_follow_dashboard(delta, away, shown)

func _follow_dashboard(delta: float, away: bool, shown: bool) -> void:
	if not away:
		_away_s = 0.0
		if dashboard_up:
			dashboard_up = false
			_show_keyboard(DASHBOARD)
		return
	if shown:
		_away_s += delta
	if not dashboard_up and _away_s >= DASHBOARD_AFTER_S:
		dashboard_up = true
	# Every frame: a voice command could open it under the dashboard.
	if dashboard_up:
		_hide_keyboard(DASHBOARD)

func _follow_room_view(on: bool, wanted: bool) -> void:
	# Opened by hand since: yours from here on, also if you close it again.
	if hidden_for_room:
		if main.ui_visible:
			_menu_hidden = false
		if not main.screens_hidden:
			_screens_hidden = false
		if _keyboard_by == ROOM and main.virtual_keyboard and main.virtual_keyboard.visible:
			_keyboard_by = NOBODY
	if on and not _room_was_on and wanted:
		hidden_for_room = true
		main._log("[ROOMVIEW] windows hidden (Hide Windows in Room View)")
		# The menu and keyboard first: they remember their places beside the screen.
		_hide_keyboard(ROOM)
		if main.ui_visible:
			main._toggle_ui()
			_menu_hidden = not main.ui_visible
		if not main.screens_hidden:
			main.set_screens_hidden(true)
			_screens_hidden = true
	elif hidden_for_room and not (on and wanted):
		hidden_for_room = false
		main._log("[ROOMVIEW] windows shown again")
		if _screens_hidden and main.screens_hidden:
			main.set_screens_hidden(false)
		_screens_hidden = false
		if _menu_hidden and not main.ui_visible:
			main._toggle_ui()
		_menu_hidden = false
		_show_keyboard(ROOM)
	_room_was_on = on

func _hide_keyboard(by: StringName) -> void:
	var keyboard = main.virtual_keyboard
	if keyboard == null:
		return
	if keyboard.visible:
		keyboard.toggle()
		_keyboard_by = by
	elif by == ROOM and _keyboard_by == DASHBOARD:
		_keyboard_by = ROOM # stays away until room view ends

func _show_keyboard(by: StringName) -> void:
	if _keyboard_by != by:
		return
	if by == ROOM and dashboard_up:
		_keyboard_by = DASHBOARD # not over the dashboard
		return
	_keyboard_by = NOBODY
	if main.virtual_keyboard and not main.virtual_keyboard.visible:
		main.virtual_keyboard.toggle()
