class_name ButtonBindings
extends RefCounted
## Steam Frame controller buttons -> keys / mouse / app actions (pointer mode).
## The Frame controllers have buttons a Quest controller lacks (right X and Y,
## the left d-pad and View); they are bound through the
## /interaction_profiles/valve/frame_controller_valve profile in
## openxr_action_map.tres and only exist on the Frame. Choices are saved in
## user://button_bindings.cfg and changed on the Control tab ("Buttons" rows).

const SAVE_PATH := "user://button_bindings.cfg"
## Named button setups the user saved (one section per profile).
const PROFILES_PATH := "user://button_profiles.cfg"
const PROFILE_NAME_MAX := 20

# id -> [label, keys (Godot keycodes, modifiers first), special, category]
# special: "" = send the keys; otherwise a mouse or app action (see _apply).
const ACTIONS := {
	"none": ["None", [], "", ""],
	# Keys
	"enter": ["Enter", [KEY_ENTER], "", "keys"],
	"escape": ["Escape", [KEY_ESCAPE], "", "keys"],
	"tab": ["Tab", [KEY_TAB], "", "keys"],
	"space": ["Space", [KEY_SPACE], "", "keys"],
	"backspace": ["Backspace", [KEY_BACKSPACE], "", "keys"],
	"delete": ["Delete", [KEY_DELETE], "", "keys"],
	"up": ["Arrow Up", [KEY_UP], "", "keys"],
	"down": ["Arrow Down", [KEY_DOWN], "", "keys"],
	"left": ["Arrow Left", [KEY_LEFT], "", "keys"],
	"right": ["Arrow Right", [KEY_RIGHT], "", "keys"],
	"home": ["Home", [KEY_HOME], "", "keys"],
	"end": ["End", [KEY_END], "", "keys"],
	"pageup": ["Page Up", [KEY_PAGEUP], "", "keys"],
	"pagedown": ["Page Down", [KEY_PAGEDOWN], "", "keys"],
	"shift": ["Shift (hold)", [KEY_SHIFT], "", "keys"],
	"ctrl": ["Ctrl (hold)", [KEY_CTRL], "", "keys"],
	"alt": ["Alt (hold)", [KEY_ALT], "", "keys"],
	# Function keys
	"f1": ["F1", [KEY_F1], "", "fkeys"], "f2": ["F2", [KEY_F2], "", "fkeys"],
	"f3": ["F3", [KEY_F3], "", "fkeys"], "f4": ["F4", [KEY_F4], "", "fkeys"],
	"f5": ["F5", [KEY_F5], "", "fkeys"], "f6": ["F6", [KEY_F6], "", "fkeys"],
	"f7": ["F7", [KEY_F7], "", "fkeys"], "f8": ["F8", [KEY_F8], "", "fkeys"],
	"f9": ["F9", [KEY_F9], "", "fkeys"], "f10": ["F10", [KEY_F10], "", "fkeys"],
	"f11": ["F11 (Fullscreen)", [KEY_F11], "", "fkeys"], "f12": ["F12", [KEY_F12], "", "fkeys"],
	# Windows
	"win": ["Windows Key", [KEY_META], "", "windows"],
	"win_d": ["Show Desktop", [KEY_META, KEY_D], "", "windows"],
	"win_tab": ["Task View", [KEY_META, KEY_TAB], "", "windows"],
	"alt_tab": ["Alt+Tab", [KEY_ALT, KEY_TAB], "", "windows"],
	"win_shift_left": ["Window to Left Monitor", [KEY_META, KEY_SHIFT, KEY_LEFT], "", "windows"],
	"win_shift_right": ["Window to Right Monitor", [KEY_META, KEY_SHIFT, KEY_RIGHT], "", "windows"],
	"win_up": ["Maximize Window", [KEY_META, KEY_UP], "", "windows"],
	"alt_f4": ["Close Window", [KEY_ALT, KEY_F4], "", "windows"],
	"win_shift_s": ["Screenshot (Snip)", [KEY_META, KEY_SHIFT, KEY_S], "", "windows"],
	"win_e": ["File Explorer", [KEY_META, KEY_E], "", "windows"],
	"ctrl_shift_esc": ["Task Manager", [KEY_CTRL, KEY_SHIFT, KEY_ESCAPE], "", "windows"],
	"win_l": ["Lock PC", [KEY_META, KEY_L], "", "windows"],
	# More Windows shortcuts to choose from.
	"win_v": ["Clipboard History", [KEY_META, KEY_V], "", "windows"],
	"win_period": ["Emoji Panel", [KEY_META, KEY_PERIOD], "", "windows"],
	"win_r": ["Run", [KEY_META, KEY_R], "", "windows"],
	"win_i": ["Windows Settings", [KEY_META, KEY_I], "", "windows"],
	"win_m": ["Minimize All", [KEY_META, KEY_M], "", "windows"],
	"win_down": ["Minimize Window", [KEY_META, KEY_DOWN], "", "windows"],
	"win_left": ["Snap Window Left", [KEY_META, KEY_LEFT], "", "windows"],
	"win_right": ["Snap Window Right", [KEY_META, KEY_RIGHT], "", "windows"],
	"win_ctrl_right": ["Next Virtual Desktop", [KEY_META, KEY_CTRL, KEY_RIGHT], "", "windows"],
	"win_ctrl_left": ["Previous Virtual Desktop", [KEY_META, KEY_CTRL, KEY_LEFT], "", "windows"],
	"win_plus": ["Magnifier Zoom In", [KEY_META, KEY_EQUAL], "", "windows"],
	"win_minus": ["Magnifier Zoom Out", [KEY_META, KEY_MINUS], "", "windows"],
	# Editing
	"ctrl_c": ["Copy", [KEY_CTRL, KEY_C], "", "editing"],
	"ctrl_v": ["Paste", [KEY_CTRL, KEY_V], "", "editing"],
	"ctrl_x": ["Cut", [KEY_CTRL, KEY_X], "", "editing"],
	"ctrl_z": ["Undo", [KEY_CTRL, KEY_Z], "", "editing"],
	"ctrl_y": ["Redo", [KEY_CTRL, KEY_Y], "", "editing"],
	"ctrl_a": ["Select All", [KEY_CTRL, KEY_A], "", "editing"],
	"ctrl_s": ["Save", [KEY_CTRL, KEY_S], "", "editing"],
	"ctrl_f": ["Find", [KEY_CTRL, KEY_F], "", "editing"],
	"ctrl_t": ["New Tab", [KEY_CTRL, KEY_T], "", "editing"],
	"ctrl_w": ["Close Tab", [KEY_CTRL, KEY_W], "", "editing"],
	"ctrl_shift_t": ["Reopen Closed Tab", [KEY_CTRL, KEY_SHIFT, KEY_T], "", "editing"],
	"alt_left": ["Back", [KEY_ALT, KEY_LEFT], "", "editing"],
	"alt_right": ["Forward", [KEY_ALT, KEY_RIGHT], "", "editing"],
	# Media
	# The PC's media keys go through Meteor, as on the keyboard's Media panel:
	# sent down the stream, Windows gets them as letters.
	"play_pause": ["Play/Pause", [], "pc_media", "media"],
	"next_track": ["Next Track", [], "pc_media", "media"],
	"prev_track": ["Previous Track", [], "pc_media", "media"],
	"media_stop": ["Stop", [], "pc_media", "media"],
	"pc_vol_down": ["PC Volume Down", [], "pc_media", "media"],
	"pc_vol_up": ["PC Volume Up", [], "pc_media", "media"],
	"pc_mute": ["PC Mute", [], "pc_media", "media"],
	"vol_up": ["Volume Up (Headset)", [], "vol_up", "media"],
	"vol_down": ["Volume Down (Headset)", [], "vol_down", "media"],
	"mute": ["Mute (Headset)", [], "mute", "media"],
	# Mouse
	"lclick": ["Left Click", [], "lclick", "mouse"],
	"rclick": ["Right Click", [], "rclick", "mouse"],
	"mclick": ["Middle Click", [], "mclick", "mouse"],
	"dclick": ["Double Click", [], "dclick", "mouse"],
	"scroll_up": ["Scroll Up", [], "scroll_up", "mouse"],
	"scroll_down": ["Scroll Down", [], "scroll_down", "mouse"],
	# Nightfall
	"keyboard": ["Show Keyboard", [], "keyboard", "nightfall"],
	"menu": ["Nightfall Menu", [], "menu", "nightfall"],
	"sbs": ["SBS 3D On/Off", [], "sbs", "nightfall"],
	"ai3d": ["AI 3D On/Off", [], "ai3d", "nightfall"],
	"depthview": ["Depth View On/Off", [], "depthview", "nightfall"],
	"follow": ["Cursor Follow On/Off", [], "follow", "nightfall"],
	"ray": ["Pointer Ray On/Off", [], "ray", "nightfall"],
	"voice": ["Voice Typing (hold)", [], "voice", "nightfall"],
	"recenter": ["Recenter View", [], "recenter", "nightfall"],
	"headlock": ["Head Lock On/Off", [], "headlock", "nightfall"],
	"dictation": ["Windows Dictation (Win+H)", [], "dictation", "windows"],
	"hidecursor": ["Cursor Off Screen", [], "hidecursor", "mouse"],
	"hidepccursor": ["Hide PC Cursor On/Off", [], "hidepccursor", "nightfall"],
	# More of the menu's switches on a button.
	"passthrough": ["Passthrough On/Off", [], "passthrough", "nightfall"],
	"microphone": ["Microphone On/Off", [], "microphone", "nightfall"],
	"streamlink": ["Stream Connection (next choice)", [], "streamlink", "nightfall"],
	"stats": ["Stats On/Off", [], "stats", "nightfall"],
	"reconnect": ["Reconnect Stream", [], "reconnect", "nightfall"],
	"connection": ["Connection Page", [], "connection", "nightfall"],
	# Hide every screen to see the room through passthrough, and back.
	"hidescreens": ["Hide Screens On/Off", [], "hidescreens", "nightfall"],
}
# Keyboard+Mouse (game) mode: which key each control presses. Ids match
# ControllerMapper's; values are Godot keycodes. [label, default]
const GAME_CONTROLS := {
	"left_up": ["Left Stick Up", KEY_W],
	"left_down": ["Left Stick Down", KEY_S],
	"left_left": ["Left Stick Left", KEY_A],
	"left_right": ["Left Stick Right", KEY_D],
	"left_trigger": ["Left Trigger", KEY_SHIFT],
	"left_grip": ["Left Grip", KEY_CTRL],
	"dpad_up": ["D-pad Up", KEY_1],
	"dpad_right": ["D-pad Right", KEY_2],
	"dpad_down": ["D-pad Down", KEY_3],
	"dpad_left": ["D-pad Left", KEY_4],
	"left_menu": ["View", KEY_ESCAPE],
	"right_a": ["A", KEY_SPACE],
	"right_b": ["B", KEY_R],
	"left_x": ["X", KEY_E],
	"left_y": ["Y", KEY_F],
	"right_menu": ["Menu", KEY_TAB],
	"left_stick_click": ["Left Stick Click", KEY_C],
	"right_stick_click": ["Right Stick Click", KEY_V],
}
const GAME_CONTROL_ORDER := ["left_up", "left_down", "left_left", "left_right", "left_trigger", "left_grip",
	"dpad_up", "dpad_right", "dpad_down", "dpad_left", "left_menu",
	"right_a", "right_b", "left_x", "left_y", "right_menu", "left_stick_click", "right_stick_click"]
var game_keys: Dictionary = {}  # id -> keycode

func game_key(id: String, fallback: int) -> int:
	return int(game_keys.get(id, GAME_CONTROLS[id][1] if GAME_CONTROLS.has(id) else fallback))

func game_key_label(id: String) -> String:
	var k := game_key(id, 0)
	return "None" if k == 0 else key_label(k)

const ARROWS := {KEY_LEFT: "←", KEY_UP: "↑", KEY_DOWN: "↓", KEY_RIGHT: "→"}

## A key's name on the Buttons tab ("Windows" for the Windows key, which
## Godot calls Meta).
## Other languages get the key picker's arrows: "Up" alone is also the word for a
## connection that is up.
static func key_label(code: int) -> String:
	if ARROWS.has(code) and Localization.current() != Localization.DEFAULT_LANGUAGE:
		return ARROWS[code]
	return "Windows" if code == KEY_META else OS.get_keycode_string(code)

func set_game_key(id: String, keycode: int) -> void:
	if not GAME_CONTROLS.has(id):
		return
	game_keys[id] = keycode
	save()
	main._log("[GAMEKEYS] %s -> %s" % [GAME_CONTROLS[id][0], game_key_label(id)])

func reset_game_keys() -> void:
	game_keys.clear()
	for id in GAME_CONTROLS:
		game_keys[id] = GAME_CONTROLS[id][1]
	save()

# Gamepad mode, Custom layout: which Xbox button each Frame button presses.
# [label, default Xbox button flag]
# Not real button bits: the analog triggers (LT/RT) as choices in the Custom
# layout. A trigger mapped to LT/RT keeps its analog pull; a button mapped to
# LT/RT pulls it fully.
const PAD_LT := 0x10000
const PAD_RT := 0x20000
const PAD_CONTROLS := {
	"a": ["A", 0x1000], "b": ["B", 0x2000], "x": ["X", 0x4000], "y": ["Y", 0x8000],
	"dpad_up": ["D-pad Up", 0x0001], "dpad_down": ["D-pad Down", 0x0002],
	"dpad_left": ["D-pad Left", 0x0004], "dpad_right": ["D-pad Right", 0x0008],
	"view": ["View", 0x0020], "menu": ["Menu", 0x0010],
	"lgrip": ["Left Grip", 0x0100], "rgrip": ["Right Grip", 0x0200],
	"lbumper": ["Left Bumper", 0x0100], "rbumper": ["Right Bumper", 0x0200],
	"lstick": ["Left Stick Click", 0x0040], "rstick": ["Right Stick Click", 0x0080],
	"ltrigger": ["Left Trigger", PAD_LT], "rtrigger": ["Right Trigger", PAD_RT],
}
const PAD_CONTROL_ORDER := ["a", "b", "x", "y", "dpad_up", "dpad_down", "dpad_left", "dpad_right",
	"view", "menu", "ltrigger", "rtrigger", "lbumper", "rbumper", "lgrip", "rgrip", "lstick", "rstick"]
const PAD_BUTTONS := [["A", 0x1000], ["B", 0x2000], ["X", 0x4000], ["Y", 0x8000],
	["LT", PAD_LT], ["RT", PAD_RT], ["LB", 0x0100], ["RB", 0x0200], ["Back", 0x0020], ["Start", 0x0010],
	["L3", 0x0040], ["R3", 0x0080], ["D-pad Up", 0x0001], ["D-pad Down", 0x0002],
	["D-pad Left", 0x0004], ["D-pad Right", 0x0008], ["None", 0]]
var pad_map: Dictionary = {}  # id -> Xbox flag
## A button of the Custom gamepad layout can press a key on the PC's
## keyboard instead of a gamepad button (F8 for a game's or Steam's
## microphone, the Windows key...). id -> keycode; such a button's pad_map
## entry is 0, so it presses no gamepad button.
var pad_keys: Dictionary = {}

func pad_flag(id: String) -> int:
	return int(pad_map.get(id, PAD_CONTROLS[id][1]))

func pad_key(id: String) -> int:
	return int(pad_keys.get(id, 0))

func pad_label(id: String) -> String:
	if pad_key(id) != 0:
		return Localization.t("Key: %s") % key_label(pad_key(id))
	var f := pad_flag(id)
	for pb in PAD_BUTTONS:
		if pb[1] == f:
			return pb[0]
	return "None"

func set_pad_button(id: String, flag: int) -> void:
	if not PAD_CONTROLS.has(id):
		return
	pad_map[id] = flag
	pad_keys.erase(id)
	save()
	main._log("[PADMAP] %s -> %s" % [PAD_CONTROLS[id][0], pad_label(id)])

## The button presses this key instead (0: a gamepad button again, None).
func set_pad_key(id: String, keycode: int) -> void:
	if not PAD_CONTROLS.has(id):
		return
	pad_map[id] = 0
	if keycode == 0:
		pad_keys.erase(id)
	else:
		pad_keys[id] = keycode
	save()
	# Named the way the key watch names keys: never a letter or a number.
	main._log("[PADMAP] %s -> %s" % [PAD_CONTROLS[id][0],
		"None" if keycode == 0 else "the key " + InputHandler.key_log_name(keycode)])

func reset_pad_map() -> void:
	pad_map.clear()
	pad_keys.clear()
	for id in PAD_CONTROLS:
		pad_map[id] = PAD_CONTROLS[id][1]
	save()

## The Buttons tab lays these sections out four to a row, a row per kind
## of action. An action missing here goes after them (and a test fails).
const PC_MEDIA_TIP := "Pressed on the PC by Nightfall Frame Meteor.\nWithout Meteor these keys do nothing."

## What a job does, where its name doesn't say it all.
const JOB_TIPS := {
	"dclick": "Double-clicks with one press.",
	"win_shift_left": "Moves the window to the monitor on its left.",
	"win_shift_right": "Moves the window to the monitor on its right.",
	"keyboard": "Shows or hides Nightfall's keyboard.",
	"menu": "Opens or closes this menu.",
	"voice": "Hold it and talk; let go and your words are typed.",
	"dictation": "Opens Windows' own dictation.",
	"recenter": "Brings the screen, menu and keyboard in front of you.",
	"hidecursor": "Moves the PC's cursor out of the way, to the screen's right edge.",
	"hidepccursor": "Leaves the PC's own cursor out of the stream, or puts it back.",
	"follow": "Whether the PC's cursor follows your pointer without clicking.",
	"streamlink": "Goes to the next choice: Multi-Link, Wi-Fi only, Adapter first.",
	"hidescreens": "Hides every screen, or shows them again. The stream keeps running.",
	"vol_up": "Makes the stream louder. The PC's own volume stays.",
	"vol_down": "Makes the stream quieter. The PC's own volume stays.",
	"mute": "Mutes the stream in the headset only.",
	"depthview": "Shows the depth map AI 3D uses.",
}

## The Buttons tab's tooltip for an action.
static func action_tip(id: String) -> String:
	var macro := CustomMacros.of_action(id)
	if not macro.is_empty():
		return Localization.t("Use this. It presses %s.") % CustomMacros.combo_label(macro["keys"])
	return PC_MEDIA_TIP if PC_MEDIA_KEYS.has(id) else JOB_TIPS.get(id, "Use this.")

## Any key of the key picker (as the Custom gamepad layout and Game
## Keys have) as a button's job: "key:<keycode>", beside the named jobs.
const KEY_ACTION_PREFIX := "key:"

static func key_action(code: int) -> String:
	return KEY_ACTION_PREFIX + str(code)

static func key_of(action_id: String) -> int:
	if not action_id.begins_with(KEY_ACTION_PREFIX):
		return 0
	var tail := action_id.substr(KEY_ACTION_PREFIX.length())
	return int(tail) if tail.is_valid_int() and int(tail) > 0 else 0

## A job's [label, keys, special, category]: a named one from ACTIONS, or a
## picked key (labelled by its name, "Windows" for the Windows key).
static func action_entry(action_id: String) -> Array:
	var code := key_of(action_id)
	if code != 0:
		return [key_label(code), [code], "", "keys"]
	var macro := CustomMacros.of_action(action_id)
	if not macro.is_empty():
		return [macro["name"], macro["keys"], "", "macros"]
	return ACTIONS.get(action_id, ACTIONS["none"])

static func is_action(action_id: String) -> bool:
	return ACTIONS.has(action_id) or key_of(action_id) != 0 or not CustomMacros.of_action(action_id).is_empty()

## A job for the log: a picked key named the way the key watch names keys
## (never a letter or a number).
static func action_log_name(action_id: String) -> String:
	var code := key_of(action_id)
	if code != 0:
		return "the key " + InputHandler.key_log_name(code)
	if action_id.begins_with(CustomMacros.ACTION_PREFIX):
		return "a custom shortcut"
	return action_entry(action_id)[0]

const PC_MEDIA_KEYS := {
	"play_pause": "play-pause", "next_track": "next", "prev_track": "previous", "media_stop": "stop",
	"pc_vol_down": "volume-down", "pc_vol_up": "volume-up", "pc_mute": "mute",
}

const CATEGORY_ROWS := {
	"media": [
		["prev_track", "play_pause", "next_track", "media_stop"],
		["pc_vol_down", "pc_mute", "pc_vol_up"],
		["vol_down", "mute", "vol_up"],
	],
	"windows": [
		["win", "win_tab", "alt_tab", "win_d"],
		["win_up", "win_down", "win_m", "alt_f4"],
		["win_left", "win_right", "win_shift_left", "win_shift_right"],
		["win_ctrl_left", "win_ctrl_right"],
		["win_e", "win_r", "win_i", "ctrl_shift_esc"],
		["win_v", "win_period", "win_shift_s", "dictation"],
		["win_plus", "win_minus", "win_l"],
	],
	"editing": [
		["ctrl_c", "ctrl_x", "ctrl_v", "ctrl_a"],
		["ctrl_z", "ctrl_y", "ctrl_s", "ctrl_f"],
		["ctrl_t", "ctrl_w", "ctrl_shift_t"],
		["alt_left", "alt_right"],
	],
	"nightfall": [
		["menu", "keyboard", "voice", "microphone"],
		["recenter", "headlock", "passthrough", "stats"],
		["sbs", "ai3d", "depthview"],
		["ray", "follow", "hidepccursor"],
		["streamlink", "reconnect", "connection"],
	],
}

## The rows of action ids for a section of the Buttons tab.
static func category_rows(category: String, per_row: int = 4) -> Array:
	var rows: Array = []
	var placed := {}
	for row in CATEGORY_ROWS.get(category, []):
		rows.append(row.duplicate())
		for id in row:
			placed[id] = true
	var rest: Array = []
	for id in ACTIONS:
		if placed.has(id):
			continue
		if ACTIONS[id][3] == category or (category == "all" and ACTIONS[id][3] != "" and not ACTIONS[id][3] in PICKER_CATEGORIES):
			rest.append(id)
	if category in ["macros", "all"]:
		if not rest.is_empty():
			rows.append_array(_in_rows(rest, per_row))
		rest = CustomMacros.actions()
	rows.append_array(_in_rows(rest, per_row))
	return rows

static func _in_rows(ids: Array, per_row: int) -> Array:
	var rows: Array = []
	for i in range(0, ids.size(), per_row):
		rows.append(ids.slice(i, i + per_row))
	return rows

## Keys and F Keys aren't listed on the Buttons tab: every one of them is in
## Keyboard Key... (the key picker). Their jobs stay, so a button an older
## build set to one keeps it.
const PICKER_CATEGORIES := ["keys", "fkeys"]
const CATEGORIES := [["windows", "Windows"],
	["editing", "Editing"], ["media", "Media"], ["mouse", "Mouse"], ["nightfall", "Nightfall"],
	["macros", "Custom Shortcuts"]]
# Kept for the old cycling buttons.
var ORDER: Array = ACTIONS.keys()

# control id -> [menu label, hand ("left"/"right"), OpenXR action, default]
# Triggers stay left click (never rebindable), so the pointer can't be locked
# out. The grips are Chord (the start) or right click, chosen per
# controller (grip_modes); the bumpers are the right click. The defaults reproduce Nightfall's own
# behaviour (A keyboard, B menu, right stick click SBS).
const CONTROLS := {
	"a": ["A", "right", "ax_button", "dclick"],
	"b": ["B", "right", "by_button", "win_tab"], # Task View (every open window, to point at)
	"x": ["X", "right", "frame_x", "keyboard"],
	"y": ["Y", "right", "frame_y", "voice"],
	"menu_btn": ["Menu", "right", "menu_button", "menu"],
	"rstick": ["Stick Click", "right", "primary_click", "ctrl"], # hold it and push the stick: Ctrl+scroll zooms
	"rbumper": ["Bumper", "right", "bumper", "rclick"],
	"dpad_up": ["D-pad Up", "left", "dpad_up", "up"],
	"dpad_down": ["D-pad Down", "left", "dpad_down", "down"],
	"dpad_left": ["D-pad Left", "left", "dpad_left", "left"],
	"dpad_right": ["D-pad Right", "left", "dpad_right", "right"],
	"view": ["View", "left", "view_button", "menu"],
	"lstick": ["Stick Click", "left", "primary_click", "ctrl"], # as the right one
	"lbumper": ["Bumper", "left", "bumper", "rclick"],
}
## No button starts with nothing on it: an empty button on a first look
## reads as a broken one. Saved layouts are not touched; Profiles > Default
## and Reset Buttons give these.
const CONTROL_ORDER := ["a", "b", "x", "y", "menu_btn", "rstick", "rbumper",
	"dpad_up", "dpad_down", "dpad_left", "dpad_right", "view", "lstick", "lbumper"]

const MOD_BITS := {KEY_SHIFT: 0x01, KEY_CTRL: 0x02, KEY_ALT: 0x04, KEY_META: 0x08}

## Chord. A controller's grip, set to Chord (the start), makes that
## controller's other buttons do their chorded job while it is held: a second
## set of jobs on the same buttons (Steam Input calls pressing buttons
## together a chord). The bumper is the right click. A chorded job that was
## never set is the button's own job, so nothing changes until one is set.
## The grip can be set back to Right Click, which turns Chord off for that
## controller. The trigger can have a chorded job too (on a stream screen);
## without one it stays the left click.
const CHORD := "chord"
const GRIP_RIGHT_CLICK := "rclick"
const GRIP_LABELS := {"chord": "Chord", "rclick": "Right Click"}
const DEFAULT_GRIP := CHORD
## The triggers, for their chorded jobs only (not rebindable on their own).
const TRIGGER_CONTROLS := {"rtrigger": ["Trigger", "right", "lclick"], "ltrigger": ["Trigger", "left", "lclick"]}
var grip_modes := {"right": DEFAULT_GRIP, "left": DEFAULT_GRIP}
var chord_bindings := {}  # control id (CONTROLS or TRIGGER_CONTROLS) -> action id
var _down_action := {}    # control id -> the job its press did (released the same way)

var main: Node
# Custom Buttons (Buttons tab). Off: every button does its Default job (the
# layout in CONTROLS) and your own layout is kept for when it's back on.
var enabled := true
var enabled_button: Button
var bindings := {}        # control id -> action id
var buttons := {}         # control id -> menu Button
var _down := {}           # control id -> true while held
var _logged_profile := ""

func _init(main_node: Node) -> void:
	main = main_node
	for c in CONTROLS:
		bindings[c] = CONTROLS[c][3]
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		enabled = cfg.get_value("buttons", "enabled", true)
		current_profile = cfg.get_value("buttons", "_profile", "")
		for c in CONTROLS:
			var a: String = cfg.get_value("buttons", c, bindings[c])
			if is_action(a):
				bindings[c] = a
		# One-time move of Y from Nightfall Menu (a copy of the Menu button)
		# to Voice Typing, the new default.
		if not cfg.get_value("buttons", "_voice_default_v1", false):
			if bindings.get("y", "") == "menu":
				bindings["y"] = "voice"
		_read_chord(cfg, "chord")
		_starters_done = cfg.get_value("buttons", "_starter_profiles_v1", false)
		for id in GAME_CONTROLS:
			game_keys[id] = int(cfg.get_value("game_keys", id, GAME_CONTROLS[id][1]))
		for id in PAD_CONTROLS:
			pad_map[id] = int(cfg.get_value("pad_map", id, PAD_CONTROLS[id][1]))
			var key := int(cfg.get_value("pad_keys", id, 0))
			if key != 0:
				pad_keys[id] = key
	# No profile loaded yet and the buttons are still Nightfall's own: that is
	# the Default profile, so the Profiles button says so, not "None".
	if current_profile == "" and is_default_layout():
		current_profile = DEFAULT_PROFILE

## Whether every button, chord, game key and gamepad choice is still the
## default (as load_default_profile leaves them).
func is_default_layout() -> bool:
	for c in CONTROLS:
		if bindings.get(c, "") != CONTROLS[c][3]:
			return false
	for hand in grip_modes:
		if grip_modes[hand] != DEFAULT_GRIP:
			return false
	if not chord_bindings.is_empty() or not pad_keys.is_empty():
		return false
	for id in GAME_CONTROLS:
		if int(game_keys.get(id, GAME_CONTROLS[id][1])) != GAME_CONTROLS[id][1]:
			return false
	for id in PAD_CONTROLS:
		if int(pad_map.get(id, PAD_CONTROLS[id][1])) != PAD_CONTROLS[id][1]:
			return false
	return true

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("buttons", "enabled", enabled)
	cfg.set_value("buttons", "_profile", current_profile)
	cfg.set_value("buttons", "_voice_default_v1", true)
	cfg.set_value("buttons", "_starter_profiles_v1", _starters_done)
	for c in bindings:
		cfg.set_value("buttons", c, bindings[c])
	for id in game_keys:
		cfg.set_value("game_keys", id, game_keys[id])
	for id in pad_map:
		cfg.set_value("pad_map", id, pad_map[id])
	for id in pad_keys:
		cfg.set_value("pad_keys", id, pad_keys[id])
	_write_chord(cfg, "chord")
	cfg.save(SAVE_PATH)

# --- Chord ----------------------------------------------------------

func _read_chord(cfg: ConfigFile, section: String, prefix: String = "") -> void:
	for hand in ["right", "left"]:
		var g: String = cfg.get_value(section, prefix + "grip_" + hand, DEFAULT_GRIP)
		grip_modes[hand] = g if GRIP_LABELS.has(g) else DEFAULT_GRIP
	chord_bindings.clear()
	for c in chord_controls():
		var a: String = cfg.get_value(section, prefix + "chord_" + c, "")
		if a != "" and is_action(a):
			chord_bindings[c] = a

func _write_chord(cfg: ConfigFile, section: String, prefix: String = "") -> void:
	for hand in grip_modes:
		cfg.set_value(section, prefix + "grip_" + hand, grip_modes[hand])
	for c in chord_bindings:
		cfg.set_value(section, prefix + "chord_" + c, chord_bindings[c])

## Every control that can have a chorded job: the buttons and the triggers.
static func chord_controls() -> Array:
	return CONTROLS.keys() + TRIGGER_CONTROLS.keys()

static func control_hand(control: String) -> String:
	if TRIGGER_CONTROLS.has(control):
		return TRIGGER_CONTROLS[control][1]
	return CONTROLS[control][1] if CONTROLS.has(control) else ""

static func control_name(control: String) -> String:
	if TRIGGER_CONTROLS.has(control):
		return TRIGGER_CONTROLS[control][0]
	return CONTROLS[control][0] if CONTROLS.has(control) else control

static func trigger_control(hand: String) -> String:
	return "ltrigger" if hand == "left" else "rtrigger"

## What a controller's grip is: Chord or Right Click (the start, Chord, while
## Custom Buttons is off).
func grip_mode(hand: String) -> String:
	return String(grip_modes.get(hand, DEFAULT_GRIP)) if enabled else DEFAULT_GRIP

func grip_is_chord(hand: String) -> bool:
	return grip_mode(hand) == CHORD

func set_grip_mode(hand: String, mode: String) -> void:
	if not GRIP_LABELS.has(mode) or not grip_modes.has(hand):
		return
	_release_all()
	grip_modes[hand] = mode
	save()
	main._log("[BUTTONS] %s grip -> %s" % [hand, GRIP_LABELS[mode]])

## Whether that controller's chord is held now: its grip is Chord and
## squeezed, outside the controller mapping modes.
func chord_held(hand: String) -> bool:
	if not grip_is_chord(hand):
		return false
	if main.controller_mapper and main.controller_mapper.is_active():
		return false
	var node = main.left_hand if hand == "left" else main.right_hand
	if node == null:
		return false
	return node.is_button_pressed("grip_click") or node.get_float("grip") > 0.6

## A control's job with the chord held: its chorded job, or its own job when
## none was set (a trigger's own job is the left click).
func chord_action(control: String) -> String:
	if enabled and chord_bindings.has(control):
		return chord_bindings[control]
	if TRIGGER_CONTROLS.has(control):
		return TRIGGER_CONTROLS[control][2]
	return active_action(control)

func chord_is_set(control: String) -> bool:
	return chord_bindings.has(control)

func chord_label(control: String) -> String:
	return action_entry(chord_action(control))[0]

## Set a chorded job. The control's own job (or the trigger's left click)
## clears it, so it follows the own job again.
func set_chord_binding(control: String, action_id: String) -> void:
	if not (CONTROLS.has(control) or TRIGGER_CONTROLS.has(control)) or not is_action(action_id):
		return
	_release_all()
	var own: String = TRIGGER_CONTROLS[control][2] if TRIGGER_CONTROLS.has(control) else bindings[control]
	if action_id == own:
		chord_bindings.erase(control)
	else:
		chord_bindings[control] = action_id
	save()
	main._log("[BUTTONS] %s %s with Chord -> %s" % [control_hand(control), control_name(control), action_log_name(chord_action(control))])

func clear_chord_binding(control: String) -> void:
	_release_all()
	chord_bindings.erase(control)
	save()
	main._log("[BUTTONS] %s %s with Chord -> as without (%s)" % [control_hand(control), control_name(control), action_log_name(chord_action(control))])

## The trigger's chorded job, pressed and let go by XRInteraction (the
## trigger is not one of the buttons this script reads).
func chord_trigger_press(action_id: String, hand: String) -> void:
	_apply(action_id, true)
	main._log("[BUTTONS] %s Trigger pressed with Chord -> %s" % [hand, action_log_name(action_id)])

func chord_trigger_release(action_id: String) -> void:
	_apply(action_id, false)

## A custom macro is about to change: let go of what the buttons hold, while
## its keys are still known.
func macro_changing() -> void:
	_release_all()

## Whether any controller button does this job now, chorded or not.
func uses(action_id: String) -> bool:
	return bindings.values().has(action_id) or chord_bindings.values().has(action_id)

## It is about to be deleted: a button that did it goes back to its Default
## job, and one that did it with the chord held to its own job. (Saved
## profiles do the same when they are loaded.)
func macro_deleting(action_id: String) -> void:
	_release_all()
	var changed := false
	for c in bindings:
		if bindings[c] == action_id:
			bindings[c] = CONTROLS[c][3]
			changed = true
	for c in chord_bindings.keys():
		if chord_bindings[c] == action_id:
			chord_bindings.erase(c)
			changed = true
	if changed:
		save()

func toggle_enabled() -> void:
	_release_all()  # before the buttons change jobs
	enabled = not enabled
	save()
	if enabled_button and main.ui_controller:
		main.ui_controller.update_option_btn(enabled_button, "On" if enabled else "Off")
	main._log("[BUTTONS] custom buttons %s" % ("on" if enabled else "off (Default layout)"))

## What a control does right now: your binding, or the Default layout's while
## Custom Buttons is off.
func active_action(control: String) -> String:
	return bindings[control] if enabled else CONTROLS[control][3]

# --- Profiles -------------------------------------------------------------

var current_profile := ""  # name of the profile last loaded or saved

func profile_names() -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILES_PATH) != OK:
		return []
	var names: Array = cfg.get_sections()
	names.sort_custom(func(a, b): return String(a).naturalnocasecmp_to(String(b)) < 0)
	return names

func has_profile(profile: String) -> bool:
	return profile_names().has(profile)

func save_profile(profile: String) -> void:
	profile = profile.strip_edges().left(PROFILE_NAME_MAX)
	if profile.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.load(PROFILES_PATH)
	if cfg.has_section(profile):
		cfg.erase_section(profile)
	for c in bindings:
		cfg.set_value(profile, c, bindings[c])
	for id in GAME_CONTROLS:
		cfg.set_value(profile, "game:" + id, game_key(id, 0))
	for id in PAD_CONTROLS:
		cfg.set_value(profile, "pad:" + id, pad_flag(id))
		if pad_key(id) != 0:
			cfg.set_value(profile, "padkey:" + id, pad_key(id))
	_write_chord(cfg, profile, "chord:")
	cfg.set_value(profile, "pad_layout", main.settings.gamepad_layout)
	cfg.save(PROFILES_PATH)
	current_profile = profile
	main._log("[BUTTONS] saved profile '%s'" % profile)

func load_profile(profile: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILES_PATH) != OK or not cfg.has_section(profile):
		return
	_release_all()
	for c in CONTROLS:
		var a: String = cfg.get_value(profile, c, CONTROLS[c][3])
		bindings[c] = a if is_action(a) else CONTROLS[c][3]
	_read_chord(cfg, profile, "chord:") # a profile saved by an older build has Chord's start
	for id in GAME_CONTROLS:
		game_keys[id] = int(cfg.get_value(profile, "game:" + id, GAME_CONTROLS[id][1]))
	pad_keys.clear()
	for id in PAD_CONTROLS:
		pad_map[id] = int(cfg.get_value(profile, "pad:" + id, PAD_CONTROLS[id][1]))
		var key := int(cfg.get_value(profile, "padkey:" + id, 0))
		if key != 0:
			pad_keys[id] = key
	if cfg.has_section_key(profile, "pad_layout"):
		main.settings.gamepad_layout = clampi(int(cfg.get_value(profile, "pad_layout", 0)), 0, 2)
		main.settings.gamepad_face_swap = main.settings.gamepad_layout == 1
		main.state_manager.save_state()
	save()
	current_profile = profile
	main._log("[BUTTONS] loaded profile '%s'" % profile)

## Ready-made profiles. Each keeps the Default layout and gives the grip
## (Chord) a set of jobs for one kind of work; One Controller gives each
## controller, with its grip held, the other controller's own buttons. They are
## added once to the saved profiles, so they can be changed or deleted like any
## other; a profile of yours with the same name is left as it is.
const STARTER_PROFILES := {
	"Media": {"a": "play_pause", "b": "next_track", "x": "prev_track", "y": "pc_mute",
		"rbumper": "pc_vol_up", "rtrigger": "pc_vol_down",
		"dpad_up": "pc_vol_up", "dpad_down": "pc_vol_down", "dpad_left": "left", "dpad_right": "right",
		"lbumper": "passthrough"},
	"Browsing": {"a": "ctrl_t", "b": "f5", "x": "ctrl_shift_t", "y": "f11", "rstick": "mclick",
		"rbumper": "pageup", "rtrigger": "pagedown",
		"dpad_left": "alt_left", "dpad_right": "alt_right", "dpad_up": "pageup", "dpad_down": "pagedown",
		"ltrigger": "home", "lbumper": "end", "lstick": "escape"},
	"Editing": {"a": "ctrl_c", "b": "ctrl_v", "x": "ctrl_x", "y": "ctrl_z", "rtrigger": "ctrl_a",
		"rbumper": "ctrl_y", "rstick": "win_v",
		"dpad_left": "home", "dpad_right": "end", "dpad_up": "pageup", "dpad_down": "pagedown",
		"ltrigger": "ctrl_f", "lbumper": "delete", "lstick": "ctrl_s"},
	"One Controller": {"y": "up", "a": "down", "x": "left", "b": "right",
		"dpad_up": "voice", "dpad_down": "dclick", "dpad_left": "keyboard", "dpad_right": "win_tab"},
}
var _starters_done := false

func add_starter_profiles() -> void:
	if _starters_done:
		return
	var cfg := ConfigFile.new()
	cfg.load(PROFILES_PATH)
	for pname in STARTER_PROFILES:
		if cfg.has_section(pname):
			continue
		for c in CONTROLS:
			cfg.set_value(pname, c, CONTROLS[c][3])
		for id in GAME_CONTROLS:
			cfg.set_value(pname, "game:" + id, GAME_CONTROLS[id][1])
		for id in PAD_CONTROLS:
			cfg.set_value(pname, "pad:" + id, PAD_CONTROLS[id][1])
		for hand in ["right", "left"]:
			cfg.set_value(pname, "chord:grip_" + hand, CHORD)
		var jobs: Dictionary = STARTER_PROFILES[pname]
		for c in jobs:
			cfg.set_value(pname, "chord:chord_" + c, jobs[c])
	cfg.save(PROFILES_PATH)
	_starters_done = true
	save()
	main._log("[BUTTONS] ready-made profiles added")

## The built-in profile: Nightfall's own buttons, game keys and gamepad
## layout for the Steam Frame. Always in the list, never saved or deleted.
const DEFAULT_PROFILE := "Default"

func load_default_profile() -> void:
	reset_defaults()
	reset_game_keys()
	reset_pad_map()
	current_profile = DEFAULT_PROFILE
	main._log("[BUTTONS] loaded the default profile")

func delete_profile(profile: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILES_PATH) != OK or not cfg.has_section(profile):
		return
	cfg.erase_section(profile)
	cfg.save(PROFILES_PATH)
	if current_profile == profile:
		current_profile = ""
	main._log("[BUTTONS] deleted profile '%s'" % profile)

func next_profile_name() -> String:
	var names := profile_names()
	var n := names.size() + 1
	while names.has("Profile %d" % n):
		n += 1
	return "Profile %d" % n

func reset_defaults() -> void:
	_release_all()
	for c in CONTROLS:
		bindings[c] = CONTROLS[c][3]
		if buttons.has(c) and main.ui_controller:
			main.ui_controller.update_option_btn(buttons[c], label_for(c))
	# Both grips Chord, no chorded jobs set.
	for hand in grip_modes:
		grip_modes[hand] = DEFAULT_GRIP
	chord_bindings.clear()
	save()

func set_binding(control: String, action_id: String) -> void:
	if not CONTROLS.has(control) or not is_action(action_id):
		return
	if _down.get(control, false):
		_apply(String(_down_action.get(control, active_action(control))), false)
		_down[control] = false
	bindings[control] = action_id
	save()
	main._log("[BUTTONS] %s %s -> %s" % [CONTROLS[control][1], CONTROLS[control][0], action_log_name(bindings[control])])

func label_for(control: String) -> String:
	return action_entry(bindings[control])[0]

func cycle(control: String) -> void:
	var i := ORDER.find(bindings[control])
	bindings[control] = ORDER[(i + 1) % ORDER.size()]
	save()
	if buttons.has(control) and main.ui_controller:
		main.ui_controller.update_option_btn(buttons[control], label_for(control))
	main._log("[BUTTONS] %s -> %s" % [CONTROLS[control][0], action_log_name(bindings[control])])

## Called every frame from main._process_button_input() while XR is active.
# Diagnostics: log every change of every bound OpenXR button on both hands, so
# a log shows which physical Frame button reaches which action.
# The touch entries show in a log what the Frame controllers' touch sensors
# report while held and while lying in a lap (ControllerTouch).
const _RAW_ACTIONS := ["ax_button", "by_button", "frame_x", "frame_y", "menu_button",
	"view_button", "primary_click", "trigger_click", "grip_click", "bumper",
	"dpad_up", "dpad_down", "dpad_left", "dpad_right"]
var _raw_state := {}
func _log_raw_buttons() -> void:
	for side in ["left", "right"]:
		var hand = main.left_hand if side == "left" else main.right_hand
		if hand == null:
			continue
		for a in _RAW_ACTIONS:
			var key: String = side + ":" + a
			var p: bool = hand.is_button_pressed(a)
			if p != _raw_state.get(key, false):
				_raw_state[key] = p
				main._log("[RAWBTN] %s %s %s" % [side, a, "down" if p else "up"])

func process() -> void:
	_log_raw_buttons()
	if main.controller_mapper and main.controller_mapper.is_active():
		_release_all()
		return
	for c in CONTROLS:
		var hand = main.left_hand if CONTROLS[c][1] == "left" else main.right_hand
		var pressed: bool = hand != null and hand.is_button_pressed(CONTROLS[c][2])
		var was: bool = _down.get(c, false)
		if pressed == was:
			continue
		_down[c] = pressed
		# The job is chosen when the button goes down (its chorded one
		# while that controller's chord is held) and let go the same way, even
		# if the grip is let go first.
		var chorded := false
		var action_id: String
		if pressed:
			chorded = chord_held(CONTROLS[c][1])
			action_id = chord_action(c) if chorded else active_action(c)
			_down_action[c] = action_id
		else:
			action_id = String(_down_action.get(c, active_action(c)))
			_down_action.erase(c)
		# Keys and mouse only make sense while streaming; menu/keyboard always.
		var special: String = action_entry(action_id)[2]
		if not main.is_streaming and special not in ["menu", "keyboard"]:
			continue
		_apply(action_id, pressed)
		if pressed:
			main._log("[BUTTONS] %s %s pressed%s -> %s" % [CONTROLS[c][1], CONTROLS[c][0], " with Chord" if chorded else "", action_log_name(action_id)])
	_post_process()

func _post_process() -> void:
	if main.virtual_keyboard and main.right_hand and not main.right_hand.is_button_pressed("primary_click"):
		main.virtual_keyboard.thumbstick_exit_flag = false

## True while this script owns the face buttons (main skips its own A/B/stick
## handling): always, except in the controller mapping modes.
func owns_buttons() -> bool:
	return not (main.controller_mapper and main.controller_mapper.is_active())

# Spaced out like a real double-click: some Windows apps ignore four mouse
# events that arrive in the same instant (it sometimes didn't register), and
# the cursor should land on the pointer before the first click.
func _double_click() -> void:
	var be = main.stream_backend
	if main.xr_interaction:
		main.xr_interaction.move_host_cursor_to_pointer()
	await main.get_tree().create_timer(0.03).timeout
	be.send_mouse_button_event(7, 1)
	await main.get_tree().create_timer(0.03).timeout
	be.send_mouse_button_event(8, 1)
	await main.get_tree().create_timer(0.06).timeout
	be.send_mouse_button_event(7, 1)
	await main.get_tree().create_timer(0.03).timeout
	be.send_mouse_button_event(8, 1)

# A right or middle click from a button, spaced like _double_click(): the
# cursor is moved first, the press follows CLICK_SETTLE_MS later, and the
# release no sooner than CLICK_HOLD_MS after the press. A quick tap of a
# bumper would otherwise be a move, a press and a release within two frames
# (some 20 ms), which can lose the click.
const CLICK_SETTLE_MS := 30
const CLICK_HOLD_MS := 70
var _click_down_at := {}  # mouse button -> when its press is sent (ms)

## After a button's click the PC cursor stays put a moment longer, so a
## menu that opens under it isn't swept by the shaking aim.
const CLICK_AFTER_HOLD_MS := 150

func _spaced_click(button: int, pressed: bool) -> void:
	var be = main.stream_backend
	var now := Time.get_ticks_msec()
	if pressed:
		var moved: bool = main.xr_interaction != null and main.xr_interaction.move_host_cursor_to_pointer()
		_click_down_at[button] = now + (CLICK_SETTLE_MS if moved else 0)
		if main.xr_interaction:
			main.xr_interaction.hold_cursor_for(CLICK_SETTLE_MS + CLICK_HOLD_MS + 1000) # until let go, below
		if moved:
			await main.get_tree().create_timer(CLICK_SETTLE_MS / 1000.0).timeout
		be.send_mouse_button_event(7, button)
		return
	var wait := int(_click_down_at.get(button, 0)) + CLICK_HOLD_MS - now
	if wait > 0:
		await main.get_tree().create_timer(wait / 1000.0).timeout
	be.send_mouse_button_event(8, button)
	if main.xr_interaction:
		main.xr_interaction._hold_cursor_until_ms = Time.get_ticks_msec() + CLICK_AFTER_HOLD_MS

func _apply(action_id: String, pressed: bool) -> void:
	var entry: Array = action_entry(action_id)
	var special: String = entry[2]
	var be = main.stream_backend
	match special:
		"lclick":
			if pressed and main.xr_interaction:
				main.xr_interaction.move_host_cursor_to_pointer()
			be.send_mouse_button_event(7 if pressed else 8, 1)
			return
		"dclick":
			if pressed:
				_double_click()
			return
		"scroll_up", "scroll_down":
			if pressed:
				be.send_scroll_event(1 if special == "scroll_up" else -1)
			return
		"sbs":
			if pressed:
				var vk = main.virtual_keyboard
				if vk and (vk.trackpad_active or vk.thumbstick_exit_flag):
					return
				main.screen_shortcuts.invoke(ScreenShortcutBar.ACTION_SBS)
			return
		"depthview":
			if pressed:
				main.ui_controller.on_ai_3d_depth_view_toggled()
			return
		"hidecursor":
			if pressed and main.xr_interaction:
				main.xr_interaction.park_host_cursor()
			return
		"hidepccursor":
			if pressed:
				main.settings_controller.toggle_hide_pc_cursor()
			return
		"passthrough":
			if pressed:
				main.settings_controller.toggle_passthrough()
			return
		"hidescreens":
			if pressed:
				main.set_screens_hidden(not main.screens_hidden)
			return
		"microphone":
			if pressed:
				main.settings_controller.toggle_microphone()
			return
		"streamlink":
			if pressed:
				main.settings_controller.cycle_link_mode()
				main.comp.show_notice(Localization.t("Stream Connection: %s") % Localization.t(FrameSecondLink.MODE_LABELS[main.settings.frame_link_mode]), 3.0)
			return
		"stats":
			if pressed:
				main.toggle_performance_overlay()
			return
		"reconnect":
			if pressed:
				main.settings_controller.reconnect_audio()
			return
		"connection":
			if pressed:
				main.ui_controller.open_connection_page()
			return
		"ray":
			if pressed:
				main.settings_controller.toggle_pointer_ray()
			return
		"follow":
			if pressed:
				main.settings_controller.toggle_cursor_follow()
			return
		"ai3d":
			if pressed:
				main.auto_detect_enabled = false
				main.settings_controller.toggle_ai_3d_enabled()
			return
		"rclick":
			_spaced_click(3, pressed)
			return
		"mclick":
			_spaced_click(2, pressed)
			return
		"keyboard":
			if pressed:
				main.screen_shortcuts.invoke(ScreenShortcutBar.ACTION_KEYBOARD)
			_hold_to_view("keyboard", pressed)
			return
		"menu":
			if pressed:
				main.screen_shortcuts.invoke(ScreenShortcutBar.ACTION_MENU)
			_hold_to_view("menu", pressed)
			return
		"recenter":
			if pressed:
				main.recenter_view()
			return
		"headlock":
			if pressed:
				main.settings_controller.switch_head_lock()
			return
		"dictation":
			if pressed:
				main.send_win_chord(KEY_H)
			return
		"voice":
			# With no speech model installed, Windows' own dictation
			# instead (the Mic key's default does the same).
			if main.device_is_steam_frame and (main.voice_typing == null or main.voice_typing.typer == null):
				if pressed:
					main.send_win_chord(KEY_H)
				return
			if main.voice_typing:
				if pressed:
					main.voice_typing.press()
				else:
					main.voice_typing.release()
			return
		"vol_up", "vol_down", "mute":
			_media_gen += 1
			if pressed:
				_change_volume(special)
				if special != "mute":
					_repeat_media_key(action_id, _media_gen)
			return
		"pc_media":
			_media_gen += 1
			if pressed:
				var streams = main.get("stream_manager")
				if streams != null and streams.meteor_presses_media_keys():
					streams.press_media_key(PC_MEDIA_KEYS[action_id])
					if action_id in ["pc_vol_down", "pc_vol_up"]:
						_repeat_media_key(action_id, _media_gen)
				elif main.comp:
					main.comp.show_notice("The PC's media keys need Nightfall Frame Meteor on the PC.", 3.0)
			return
	var keys: Array = entry[1]
	if keys.is_empty():
		return
	var mods := 0
	if pressed:
		for k in keys:
			be.send_keyboard_event(k, 3, mods)
			mods |= MOD_BITS.get(k, 0)
	else:
		for k in keys:
			mods |= MOD_BITS.get(k, 0)
		for idx in range(keys.size() - 1, -1, -1):
			var k = keys[idx]
			mods &= ~MOD_BITS.get(k, 0)
			be.send_keyboard_event(k, 4, mods)

# A volume button held down repeats, as on the keyboard's Media panel (the
# PC's, and the headset's too).
var _media_gen := 0

## The headset's own volume buttons too.
func _repeat_media_key(action_id: String, gen: int) -> void:
	await main.get_tree().create_timer(VirtualKeyboard.MEDIA_REPEAT_AFTER_MS / 1000.0).timeout
	while _media_gen == gen:
		if PC_MEDIA_KEYS.has(action_id):
			var streams = main.get("stream_manager")
			if streams == null:
				return
			streams.press_media_key(PC_MEDIA_KEYS[action_id])
		else:
			_change_volume(ACTIONS[action_id][2])
		await main.get_tree().create_timer(VirtualKeyboard.MEDIA_REPEAT_EVERY_MS / 1000.0).timeout

# Holding the Menu or Keyboard button works like holding its icon under the
# screen: after about a second the panel goes back to its default spot
# (shown, if the press had hidden it); held on to about 3 s, it comes right in
# front of your eyes (Steam Frame).
var _hold_gen := {"menu": 0, "keyboard": 0}

func _hold_to_view(which: String, pressed: bool) -> void:
	_hold_gen[which] += 1
	if not pressed or not main.device_is_steam_frame:
		return
	var gen: int = _hold_gen[which]
	await main.get_tree().create_timer(XRInteraction.LONG_PRESS_MS / 1000.0).timeout
	if _hold_gen[which] != gen:
		return # a press, not a hold
	main.buzz(main.xr_interaction._active_hand, 0.4, 0.04)
	if which == "menu":
		if not main.ui_visible:
			main._toggle_ui()
		main.reset_ui_position()
	elif main.virtual_keyboard:
		if not main.virtual_keyboard.visible:
			main.virtual_keyboard.toggle()
		main.virtual_keyboard.reset_to_default()
	main._log("[BUTTONS] held: %s back to its default spot" % which)
	await main.get_tree().create_timer((XRInteraction.LONG_LONG_PRESS_MS - XRInteraction.LONG_PRESS_MS) / 1000.0).timeout
	if _hold_gen[which] != gen:
		return # let go before 3 s
	main.buzz(main.xr_interaction._active_hand, 0.6, 0.06)
	if which == "menu":
		main.show_menu_in_view()
	else:
		main.show_keyboard_in_view()

# Stream volume on the headset: the same setting as Stream > Volume.
func _change_volume(what: String) -> void:
	main.settings_controller.step_volume(what)

func _release_all() -> void:
	for c in _down.keys():
		if _down[c]:
			_apply(String(_down_action.get(c, active_action(c))), false)
	_down.clear()
	_down_action.clear()
