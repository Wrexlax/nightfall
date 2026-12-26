class_name VoiceMenu
extends RefCounted
## Voice commands made from the menu itself (Steam Frame voice typing).
##
## VoiceCommands holds the hand-written commands. This covers everything else
## in Nightfall's menu, so nobody has to guess which buttons have a command:
## say a button's name and what it should be.
##
##   "bezel off"            "cursor type pointer"      "fps 90"
##   "primary hand left"    "background black"         "next codec"
##   "reconnect stream"     (a button with no value: its name alone)
##
## The commands are read off the menu's own option buttons each time, so a
## new menu item gets its command without anything being added here. Only
## how people say a name needs help now and then (ALIASES).
##
## Left out on purpose (SKIP): buttons that undo or erase something, buttons
## that only open a page, and sliders (those have hand-written commands that
## take the slider's own units).

## Menu labels that get no command.
const SKIP := [
	"Language", "Licenses", "Voice Commands",             # open a page (hand-written commands open these)
	"Cursor", "Beam", "Controllers", "Glow", "Source Code", # open a color page, or a web page
	"Forget Meteor Keys", "Original Default", "Save As Default", "Reset Settings", # undo or overwrite something
	"Type", "GPU Priority",                                # on-headset depth only
]

## Rows for the Voice Commands list.
const HELP := [
	["bezel off", "Say a button's name and what it should be: every button in the menu works this way"],
	["enable bezel / disable bezel", "The same as on and off"],
	["turn bezel off / switch bezel on", "Everyday wording works too"],
	["cursor type pointer", "...or one of its values (anything else after the name is typed)"],
	["stream connection wi-fi only", "New buttons get their command by themselves"],
	["fps 90", "...or a number it offers"],
	["next codec", "The button's next value"],
	["reconnect stream", "A button with nothing to choose: just its name"],
	["depth model meteor", "Where AI 3D's depth comes from (also \"model ...\")"],
	["load <profile name>", "Load a saved button profile (also \"profile ...\", \"layout ...\")"],
	["monitors 2, then apply layout", "Screens tab: choose, then apply"],
	["off bezel", "Either order works, here and above"],
]

## Ways to ask for a saved button profile by name: "<these> <name>", or
## "<name> profile".
const PROFILE_WORDS := ["load profile", "use profile", "button profile", "buttons profile",
	"controller profile", "control profile", "game profile", "profile"]
## The same with "layout", and "load <name>" alone. These load only a name
## that is saved: "layout 2", "next layout" and "button layout" are other
## commands, and "load ..." can be a sentence.
const LAYOUT_WORDS := ["load layout", "use layout", "load button layout", "button layout", "buttons layout",
	"controller layout", "control layout", "layout", "load"]

## Other ways to say a button's name. Key: the label in lower case.
const ALIASES := {
	"fps": ["frame rate", "framerate", "frames per second", "refresh rate"],
	"bitrate": ["bit rate"],
	"usb link": ["usb"], # ("USB-skakel af": "skakel af" is also Afrikaans for "off")
	"hz cap": ["hertz cap", "depth rate"],
	"3d mode": ["3 d mode"],
	"color": ["colour", "glow color", "glow colour", "ambient color", "ambient colour"],
	"icon backdrop": ["icons backdrop", "backdrop"],
	"primary hand": ["main hand", "pointing hand"],
	"controller models": ["controllers", "controller model"],
	"quality": ["depth model", "ai model", "3d model", "ai 3d model", "model", "depth quality"],
	"cursor type": ["cursor"],
	"cursor steady": ["steady", "cursor smoothing", "cursor stabilization"],
	"cursor follow": ["follow cursor", "mouse follow"],
	"cursor off screen": ["hide cursor", "park cursor", "cursor away"],
	"emulate": ["emulation", "controller mode"],
	"gamepad layout": ["button layout"],
	"flat screen": ["screen mode"],
	# Its old name, "Reconnect Audio", still works.
	"reconnect stream": ["reconnect audio", "restart stream", "restart the stream", "fix audio", "restart audio", "reconnect sound", "fix sound"],
	"extended resolution": ["extended res"],
	"high refresh rates": ["high refresh", "high refresh rate"],
	"stats": ["statistics", "stats overlay"],
	# Its old name, "Stream Link", still works; Valve's word is "streaming".
	"stream connection": ["streaming connection", "stream link", "streaming link", "streaming links", "stream links"],
	"menu & keyboard follow": ["menu and keyboard follow", "menu follow", "keyboard follow"],
	"require 'nightfall'": ["require nightfall", "wake word"],
	"sharpen": ["sharpening", "sharpness"],
	"auto-reconnect": ["auto reconnect", "automatic reconnect"],
	# The Screens tab.
	"monitors": ["monitor", "pc monitors", "physical monitors"],
	"virtual": ["virtual monitors", "virtual monitor", "virtual screens", "virtual displays"],
	"grid mode": ["grid"],
}

## What each button with more than On and Off can be set to. A button is only
## pressed when what follows its name is one of these: "background snow" is a
## command, "background noise is loud" is something to type. A button that is
## in neither list, here nor in choices_of(), is never stepped through
## (test_voice_sentences.gd checks that every button in the menu has one).
const CHOICES := {
	"Head Lock": SettingsController.HEAD_LOCK_LABELS,
	"Vibration": SettingsController.HAPTICS_LABELS,
	"Heat Icon": SettingsController.HEAT_ICON_LABELS,
	"Battery Icon": FrameHeadsetPanel.BATTERY_ICON_LABELS,
	"Foveation": SettingsController.FOVEATION_LABELS,
	"Background Resolution": SettingsController.BG_RES_LABELS,
	"Render Resolution": SettingsController.SCENE_RES_LABELS,
	"Camera FPS Limit": SettingsController.CAMERA_LIMIT_LABELS,
	"Grab Bar": SettingsController.BAR_SHOW_LABELS,
	"Touch VR Cursor": SettingsController.PUT_DOWN_LABELS,
	"Gamepad Layout": SettingsController.GAMEPAD_LAYOUT_LABELS,
	"Controller Finish": SettingsController.CONTROLLER_FINISHES,
	"Beam Length": SettingsController.BEAM_LENGTHS,
	"Beam Style": CompositionControllerRays.STYLES,
	"Cursor Position": SettingsController.AI3D_CURSOR_POSITION_LABELS,
	"Stream Connection": FrameSecondLink.MODE_LABELS,
	"Speech Model": VoiceTyping.MODEL_LABELS,
	"Cursor Follow": ["Off", "Standard", "Capacitive Touch"],
	"Legacy Options": ["Disabled", "Shown Below"],
	"Performance Safeguards": ["Enabled", "Shown Below"],
	"Flat Screen": ["Layer", "3D Scene"],
	"Curved Screen": ["Layer", "3D Scene"],
	"Curved Filter": ["Fast", "Full"],
	"Screen Res": ["Full", "Auto"],
	"At Launch": ["In Front", "Same Spot"],
	"Keyboard Mic Key": ["Nightfall", "Windows"],
	"Game Mode Ray": ["Shown", "Hidden"],
	"Gamepad Icon": ["Auto-Hide", "Always Shown"],
	"Runs On": ["PC (Meteor)", "Graphics Chip", "Processor"],
	"Audio Output": ["Native", "AudioTrack"],
	"Voice Threads": ["4", "3", "2"],
	"Browser Res": ["1080p", "1440p"],
	"Monitors": ["0", "1", "2", "3", "4", "5", "6", "7", "8"],
	"Virtual": ["0", "1", "2", "3", "4", "5", "6", "7", "8"],
	"Browsers": ["0", "1", "2", "3", "4", "5", "6", "7", "8"],
}

## Short ways to say one of the choices. [label, choice] -> what people say.
const CHOICE_ALIASES := {
	"Runs On": {"PC (Meteor)": ["meteor", "pc", "the pc"]},
	"Quality": {"Headset: Light 256": ["light"], "Headset: Balanced 384": ["balanced"],
		"Headset: Detail 512": ["detail"], "Headset: Fine 672": ["fine"]},
}

## Words for "the next value".
const NEXT_WORDS := ["next", "cycle", "change", "switch", "toggle"]

## What may follow a number: "fps 90 hertz", "idle disconnect 15 minutes".
const UNITS := "hz|hertz|herz|hercy|hertsi\\S*|hertů|герц\\S*|ヘルツ|헤르츠|赫兹|赫茲|fps|frames|frames per second|p|k|x|db|mbps|mbit|megabits?|megabits? per second|min\\S*|мин\\S*|хв\\S*|мин|dakika|분|分|分钟|分鐘"

const MAX_PRESSES := 40

var main: Node
func _init(main_node: Node) -> void:
	main = main_node

# --- The menu's buttons ------------------------------------------------------

## Every option button a command may press: [{button, label, names}].
func entries() -> Array:
	var out := []
	var ui = main.ui_controller
	if ui == null:
		return out
	var seen := {}
	for root in ui.voice_menu_roots():
		_collect(root, out, seen)
	return out

func _collect(node: Node, out: Array, seen: Dictionary) -> void:
	if node is Button and node.has_meta(&"nightfall_option_label"):
		var label := String(node.get_meta(&"nightfall_option_label", ""))
		# `visible` is the button's own switch: off for buttons this device
		# doesn't have. (Its tab being closed doesn't count.)
		if label != "" and node.visible and not node.has_meta("slider") \
				and label not in SKIP and not seen.has(label):
			seen[label] = true
			out.append({"button": node, "label": label, "names": names_for(label)})
	for child in node.get_children():
		_collect(child, out, seen)

## The ways to say a label, longest first, as VoiceCommands.normalize() gives them.
static func names_for(label: String) -> Array:
	var names := [VoiceCommands.normalize(label.replace("&", " and "))]
	for alias in ALIASES.get(label.to_lower(), []):
		var a := VoiceCommands.normalize(alias)
		if a not in names:
			names.append(a)
	# And by the name the menu shows in its own language (VoicePacks), also
	# run together, as languages written without spaces are cut up.
	var local_name := Localization.t(label).replace("&", " ")
	var shown := VoiceCommands.normalize(VoicePacks.tidy(local_name))
	# (as_said(): "Zeiger auf dem PC" is looked up without its article and
	# with "auf" as "to", like the clip it is compared with.)
	var forms := [shown, shown.replace(" ", ""), as_said(local_name)]
	if Localization.t(label).contains("&"):
		var with_and := Localization.t(label).replace("&", " %s " % VoicePacks.AND_WORDS.get(Localization.current(), "and"))
		forms.append_array([VoiceCommands.normalize(VoicePacks.tidy(with_and)), as_said(with_and)])
	if shown.begins_with("nightfall "):
		forms.append(shown.trim_prefix("nightfall ")) # taken off the clip as well ("'Nightfall' nötig")
	for local in forms:
		if local != "" and local not in names:
			names.append(local)
	names.sort_custom(func(a, b): return a.length() > b.length())
	return names

static func value_of(button: Button) -> String:
	return String(button.get_meta(&"nightfall_option_value", ""))

## The menu's names and values as it shows them now, for cutting up a clip
## in a language written without spaces (VoicePacks.segment()).
func vocabulary() -> Array:
	var words: Array = []
	for entry in entries():
		words.append_array(entry["names"])
		var value := VoicePacks.tidy(Localization.t(value_of(entry["button"])))
		if value != "":
			words.append(value)
	return words

## says(), for a value as the menu shows it in English or in its own language.
static func says_shown(value: String, said: String) -> bool:
	if says(value, said):
		return true
	var shown := Localization.t(value)
	# ("en directo" is said as "to directo", and the "to" goes with the name.)
	return shown != value and (says(VoicePacks.tidy(shown), said) or says(as_said(shown), said) or says(as_said(shown).trim_prefix("to "), said))

## A name or value of the menu, put through what a clip goes through before
## it is compared: the menu language's little words dropped or swapped.
static func as_said(text: String) -> String:
	return VoiceCommands.normalize(VoicePacks.words_of(text, VoicePacks.current()))

# --- What a button can be ----------------------------------------------------

## Every value `label`'s button can show, in English; [] for a button this
## file knows nothing about.
func choices_of(label: String) -> Array:
	if CHOICES.has(label):
		return CHOICES[label]
	var sc = main.get("settings_controller")
	match label:
		"SBS": return sc.sbs_labels if sc else []
		"3D Mode": return sc.ai_3d_speed_labels if sc else []
		"Idle Disconnect": return sc.idle_labels if sc else []
		"3D Debug": return sc.ai_3d_debug_labels if sc else []
		"3D Process": return sc.ai_3d_process_debug_labels if sc else []
		"Backend": return ["OpenCL", "OpenGL", "CPU"]
		"Quality":
			var models: Array = SettingsController.FRAME_DEPTH_LABELS.duplicate()
			if sc and main.get("device_is_steam_frame") != true:
				for model in sc.ai_3d_models:
					models.append(model.label)
			return models
		"Hz Cap": return ["Auto"] + range(1, 121).map(func(hz): return "%dhz" % hz)
		"FPS": return SettingsController.STREAM_FPS_RATES.map(func(rate): return str(rate))
		"Resolution": return ["MAX"] + _list("RESOLUTION_PRESETS").map(func(pct): return "%d%%" % pct) + _list("resolution_labels")
		"Bitrate": return _list("bitrate_labels")
		"Codec": return _list("codec_labels")
		"Ambient": return _list("ambient_mode_labels")
		"Color", "Cursor Color", "Beam Color": return _list("ambient_color_labels")
		"Controller Color": return ["Default"] + _list("ambient_color_labels")
		"Cursor Type": return _list("cursor_labels")
		"Cursor Steady": return _list("pointer_steady_labels")
		"Double Click": return _list("double_click_mode_labels")
		"Tracking": return _list("tracking_labels")
		"Curve": return _list("curvature_labels")
		"Sharpen": return ["Off"] + _list("sharpen_labels")
		"PT Fade": return ["Off"] + range(5, 101, 5).map(func(pct): return "%d%%" % pct)
		"Background":
			var all := _list("background_labels")
			if main.get("device_is_steam_frame") != true:
				return all
			return main.FRAME_BACKGROUND_ORDER.map(func(mode): return all[mode])
		"Primary Hand": return ["Right", "Left", "Auto"]
		"Alternate Mode": return ["Head", "Tilt", "None"]
		"Emulate": return ["Gamepad", "Gamepad+Gyro", "Keyboard+Mouse"] if main.get("device_is_steam_frame") == true \
			else ["Gamepad (Hand)", "Gamepad (ABXY)", "Keyboard+Mouse"]
		"Game Controller": return ["Off", "Gamepad", "Gamepad+Gyro", "Keyboard+Mouse"]
	return []

func _list(member: String) -> Array:
	var found = main.get(member)
	if found == null and main.get_script() != null:
		found = main.get_script().get_script_constant_map().get(member)
	return found if found is Array else []

## The one of `choices` that was said, or "". The speech model may have got a
## letter or two wrong ("beam style adaptiv"): that counts when only one
## choice is that close. Numbers must be right.
static func choice_said(label: String, choices: Array, said: String) -> String:
	said = said.replace("(", "").replace(")", "") # "runs on PC (Meteor)"
	for choice in choices:
		if says_shown(choice, said):
			return choice
	var short_ways: Dictionary = CHOICE_ALIASES.get(label, {})
	for choice in short_ways:
		if said in short_ways[choice] and choice in choices:
			return choice
	var heard := said.replace(" ", "")
	var best := ""
	var best_distance := 99
	for choice in choices:
		var shown := VoicePacks.tidy(Localization.t(choice))
		for form in [VoicePacks.tidy(choice), shown, as_said(shown).trim_prefix("to ")]:
			var meant := VoiceCommands.normalize(form).replace(" ", "")
			var allowed := 2 if meant.length() >= 10 else (1 if meant.length() >= 5 else 0)
			if absi(meant.length() - heard.length()) > allowed or _digits(meant) != _digits(heard):
				continue
			var distance := VoiceCommands._edit_distance(heard, meant)
			if distance <= allowed and distance <= best_distance:
				if distance == best_distance and best != choice:
					return "" # as close to two of them
				best = choice
				best_distance = distance
	return best

static func _digits(text: String) -> String:
	var out := ""
	for ch in text:
		if ch >= "0" and ch <= "9":
			out += ch
	return out

## Does a button's value stand for `choice`? It can add something for the
## moment: "90 (72 now)", "MAX 2560x1440". "Right (Auto)" is Auto.
static func shows_choice(value: String, choice: String) -> bool:
	if value == choice or value.ends_with(" (%s)" % choice):
		return true
	var extra := RegEx.new()
	extra.compile(" (\\([^)]*(now|PCVR)\\)|\\d+x\\d+)$")
	return extra.sub(value, "") == choice

# A label or value as the menu shows it, for the popup after a command.
static func _shown(text: String) -> String:
	return Localization.t(text)

# --- Understanding a clip ----------------------------------------------------

## Splits a simplified command key into a menu button and what was said about
## it. {} when the clip doesn't name a button. `rest` is "" for the name alone.
static func parse(key: String, menu: Array) -> Dictionary:
	key = key.strip_edges()
	for next_word in NEXT_WORDS:
		if key.begins_with(next_word + " "):
			var named := _named(key.substr(next_word.length() + 1), menu)
			if not named.is_empty() and named["rest"] == "":
				return {"entry": named["entry"], "rest": "next", "name_first": true}
	var hit := _named(key, menu)
	if not hit.is_empty():
		hit["name_first"] = true
		return hit
	# "black background", "off bezel": the value first.
	for entry in menu:
		for name in entry["names"]:
			if key.ends_with(" " + name):
				return {"entry": entry, "rest": key.substr(0, key.length() - name.length()).strip_edges(), "name_first": false}
	return {}

## An English name with a Chinese or Japanese value right behind it, written
## without a space: "stream connectionアダプター優先".
static func _runs_on(key: String, name: String) -> bool:
	return key.begins_with(name) and name.unicode_at(name.length() - 1) < 0x80 and key.unicode_at(name.length()) > 0x2E7F

static func _named(key: String, menu: Array) -> Dictionary:
	var best := {}
	var best_len := 0
	for entry in menu:
		for name in entry["names"]:
			if name.length() > best_len and (key == name or key.begins_with(name + " ") or _runs_on(key, name)):
				var rest := key.substr(name.length()).strip_edges()
				if rest.begins_with("to "):
					rest = rest.substr(3).strip_edges() # "background to black"
				best = {"entry": entry, "rest": rest, "name": name}
				best_len = name.length()
	return best

## Does a button value answer to what was said? "90" matches "90", "90 fps";
## "10" matches "+10%"; "pc cursor" matches "PC Cursor"; "3d scene", "3D Scene".
static func says(value: String, said: String) -> bool:
	var v := VoiceCommands.normalize(value.replace("+", " plus ").replace("&", " and ").replace("(", " ").replace(")", " ")).replace("  ", " ")
	if v.begins_with("plus ") and not v.substr(5, 1).is_valid_int():
		v = v.substr(5)
	if v == said or v.replace(" ", "") == said.replace(" ", "") or v.replace(" plus ", " and ") == said \
			or v.replace(" plus ", " ") == said:
		return true
	var number := RegEx.new()
	# After the number only its unit: "bitrate 50 mbps", not "bitrate 50 is low".
	number.compile("^(minus |negative |plus )?(\\d+)( (%s))?$" % UNITS)
	var s := number.search(said)
	if s == null:
		return false
	var said_n := int(s.get_string(2)) * (-1 if s.get_string(1).begins_with("m") or s.get_string(1).begins_with("n") else 1)
	number.compile("(minus |negative |plus )?(\\d+)")
	var all := number.search_all(v)
	if all.size() != 1:
		return false # "3d scene" and the like aren't numbers
	var m: RegExMatch = all[0]
	var value_n := int(m.get_string(2)) * (-1 if m.get_string(1).begins_with("m") or m.get_string(1).begins_with("n") else 1)
	# The number must be the value's main part: "20hz", "+10%", "50 mbps".
	return said_n == value_n and v.replace(m.get_string(0), "").strip_edges().length() <= 5

# --- Running a clip ----------------------------------------------------------

## Tries a spoken clip as a menu command. Returns "" when it isn't one (type
## it instead), otherwise the short message to show.
func run(text: String, require_prefix: bool) -> String:
	var k := VoiceCommands.command_key(text, require_prefix)
	if k.is_empty():
		return ""
	var profile := _profile(k["key"], k["prefixed"])
	if profile != "":
		return profile
	var hit := parse(k["key"], entries())
	if hit.is_empty():
		return ""
	var entry: Dictionary = hit["entry"]
	var button: Button = entry["button"]
	var label: String = entry["label"]
	var rest: String = hit["rest"]
	# Two buttons can have one name in another language ("Color" and
	# "Colors"): the one that has what was said.
	if rest not in ["", "next"] and not _takes(entry, rest):
		for other in entries():
			if other != entry and hit.get("name", "") in other["names"] and _takes(other, rest):
				entry = other
				button = other["button"]
				label = other["label"]
				break
	var current := value_of(button)
	# Certain it is a command: it started with a button's name (not just
	# ended with one), or "Nightfall" came first.
	var sure: bool = hit["name_first"] or k["prefixed"]

	if rest == "":
		# The name alone presses a button that has no value ("reconnect
		# audio"). For the others say what it should be, or "next".
		if current != "" or not hit["name_first"]:
			return ""
		return _press_action(button, label)
	if rest == "next":
		if current == "":
			return _press_action(button, label)
		if button.disabled:
			return "%s isn't available right now." % label
		main.ui_controller.press_option(button)
		return "%s: %s." % [_shown(label), _shown(value_of(button))]
	if current == "":
		return "" # an action button takes no value

	var choices := choices_of(label)
	if choices.is_empty():
		# On or Off.
		if current not in ["On", "Off"]:
			return ""
		if rest not in ["on", "off"]:
			rest = choice_said(label, ["On", "Off"], rest).to_lower()
		if rest == "":
			return ""
		if button.disabled:
			return "%s isn't available right now." % label
		if current.to_lower() != rest:
			main.ui_controller.press_option(button)
		return "%s: %s." % [_shown(label), _shown(value_of(button))]

	# A button with several values. It is pressed only for one of them: a
	# sentence that happens to start with "background ..." is left alone.
	if rest == "on" and "On" not in choices and "Off" in choices:
		# "battery icon on": whichever comes after Off.
		if current == "Off" and sure:
			if button.disabled:
				return "%s isn't available right now." % label
			main.ui_controller.press_option(button)
		return "%s: %s." % [_shown(label), _shown(value_of(button))] if sure else ""
	var wanted := choice_said(label, choices, rest)
	if label == "Quality" and wanted == "":
		# "depth model meteor": the PC makes the depth, which is Runs On.
		wanted = choice_said("Runs On", choices_of("Runs On"), rest)
		if wanted != "":
			for other in entries():
				if other["label"] == "Runs On":
					button = other["button"]
					label = "Runs On"
					current = value_of(button)
			if label != "Runs On":
				return ""
	if wanted == "":
		return "%s can be: %s." % [_shown(label), ", ".join(PackedStringArray(choices.map(_shown)))] if k["prefixed"] and hit["name_first"] else ""
	if shows_choice(current, wanted):
		return "%s: %s." % [_shown(label), _shown(current)]
	if not sure:
		return "" # "a black background": as likely to be something to type
	if button.disabled:
		return "%s isn't available right now." % label
	return _step_to(button, label, wanted)

## Can this button be set to what was said?
func _takes(entry: Dictionary, rest: String) -> bool:
	var choices := choices_of(entry["label"])
	return choice_said(entry["label"], ["On", "Off"] if choices.is_empty() else choices, rest) != ""

func _press_action(button: Button, label: String) -> String:
	if button.disabled:
		return "%s isn't available right now." % label
	main.ui_controller.press_option(button)
	return "%s." % _shown(label)

## Presses the button until it shows `wanted`, one of its choices. A choice
## it doesn't offer just now (a frame rate this headset hasn't got) brings it
## back round to where it began: then it says what it can be.
func _step_to(button: Button, label: String, wanted: String) -> String:
	var sc = main.settings_controller
	var restart_before: int = sc.get("_restart_seq") if sc else 0
	var start := value_of(button)
	var seen := [start]
	var unchanged := 0
	for i in MAX_PRESSES:
		main.ui_controller.press_option(button)
		var now := value_of(button)
		if shows_choice(now, wanted):
			return "%s: %s." % [_shown(label), _shown(now)]
		if now == start:
			# Back at the start: all the way round, if anything else came by.
			# (Some buttons show the same text for two settings in a row,
			# so one press that changes nothing isn't the end yet.)
			unchanged += 1
			if seen.size() > 1 or unchanged >= 3:
				break
		elif now not in seen:
			seen.append(now)
	# Where it started: a stream restart queued by stepping through
	# (Resolution, FPS, Codec...) has nothing to apply.
	if sc and value_of(button) == start and int(sc.get("_restart_seq")) != restart_before:
		sc.cancel_stream_restart()
	return "%s can be: %s." % [_shown(label), ", ".join(PackedStringArray(seen.map(_shown)))]

# --- Button profiles ---------------------------------------------------------

## "profile racing", "load profile racing", "racing profile": loads the saved
## button profile of that name. "" when the clip isn't that.
func _profile(key: String, prefixed: bool) -> String:
	var bb = main.get("button_bindings")
	if bb == null:
		return ""
	var wanted := ""
	for words in PROFILE_WORDS:
		if key.begins_with(words + " "):
			wanted = key.substr(words.length() + 1).strip_edges()
			break
	if wanted == "" and key.ends_with(" profile"):
		wanted = key.substr(0, key.length() - 8).strip_edges()
	var only_saved := false # a layout word: no list, no Default unless asked
	if wanted == "":
		for words in LAYOUT_WORDS:
			if key.begins_with(words + " "):
				wanted = key.substr(words.length() + 1).strip_edges()
				only_saved = true
				break
	if wanted == "" and key.ends_with(" layout"):
		wanted = key.substr(0, key.length() - 7).strip_edges()
		only_saved = true
	if wanted == "":
		return ""
	var names: Array = bb.profile_names()
	if wanted == "default" and "Default" not in names and "default" not in names:
		bb.load_default_profile()
		if main.ui_controller:
			main.ui_controller.refresh_buttons_tab()
		return Localization.t("Button profile: %s.") % Localization.t("Default")
	for name in names:
		var n := VoiceCommands.normalize(String(name))
		if n == wanted or n.replace(" ", "") == wanted.replace(" ", "") or n == key: # "Profile 1" is itself a name
			bb.load_profile(String(name))
			if main.ui_controller:
				main.ui_controller.refresh_buttons_tab()
			return Localization.t("Button profile: %s.") % name
	if not prefixed or only_saved:
		return "" # no such profile: it was just a sentence, or another command
	if names.is_empty():
		return Localization.t("No button profiles saved yet.")
	return Localization.t("Button profiles: %s.") % ", ".join(PackedStringArray(names))
