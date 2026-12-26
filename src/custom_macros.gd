class_name CustomMacros
extends RefCounted
## Custom Shortcuts (macros in the code): key combinations someone made for themselves (Ctrl+Shift+S,
## say), each with a name. Made on the keyboard's Win panel (Custom) and kept
## in user://custom_macros.cfg. A controller button can do one too: its job is
## then "macro:<id>" (ButtonBindings), so a change made here is a change
## everywhere. An id is never used again, so a button can't end up with
## another macro that was made later in the same place.
## The names and keys are never written to the log.

const SAVE_PATH := "user://custom_macros.cfg"
const SLOTS := 10
const NAME_MAX := 20
const ACTION_PREFIX := "macro:"
## The order the held keys are pressed in, and shown in.
const HELD_KEYS: Array[int] = [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]

const KEY_LABELS := {
	KEY_CTRL: "Ctrl", KEY_META: "Win", KEY_ESCAPE: "Esc", KEY_DELETE: "Del", KEY_INSERT: "Ins",
	KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_BACKSPACE: "Bksp",
	KEY_KP_ENTER: "Enter", KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /",
}

static var _macros := {}  # slot (0 to SLOTS - 1) -> {"id": int, "name": String, "keys": Array}
static var _next_id := 1
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_macros.clear()
	_next_id = 1
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var highest := 0
	for slot in SLOTS:
		var section := "slot_%d" % slot
		if not cfg.has_section(section):
			continue
		var keys := clean_keys(cfg.get_value(section, "keys", []))
		var id := int(cfg.get_value(section, "id", 0))
		if keys.is_empty() or id <= 0 or not by_id(id).is_empty():
			continue
		_macros[slot] = {"id": id, "name": clean_name(str(cfg.get_value(section, "name", "")), keys), "keys": keys}
		highest = maxi(highest, id)
	_next_id = maxi(int(cfg.get_value("macros", "next_id", 1)), highest + 1)

## Read the file again (the tests).
static func reload() -> void:
	_loaded = false
	_load()

static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("macros", "next_id", _next_id)
	for slot in _macros:
		for field in ["id", "name", "keys"]:
			cfg.set_value("slot_%d" % slot, field, _macros[slot][field])
	cfg.save(SAVE_PATH)

## The held keys in their order and then at most one other key; [] when it
## isn't a combination that can be sent.
static func clean_keys(value: Variant) -> Array:
	if not value is Array:
		return []
	var keys: Array = []
	for held in HELD_KEYS:
		if value.has(held):
			keys.append(held)
	for code in value:
		if not (code is int or code is float) or int(code) <= 0:
			return []
		if not int(code) in HELD_KEYS:
			keys.append(int(code))
			break
	return keys

## No name typed: the combination is the name.
static func clean_name(text: String, keys: Array) -> String:
	text = text.strip_edges().left(NAME_MAX).strip_edges()
	return combo_label(keys) if text.is_empty() else text

static func key_label(code: int) -> String:
	if KEY_LABELS.has(code):
		return KEY_LABELS[code]
	if code > 32 and code < 127:
		return String.chr(code) # these key codes are the character's own
	return OS.get_keycode_string(code)

static func combo_label(keys: Array) -> String:
	var parts: PackedStringArray = []
	for code in keys:
		parts.append(key_label(code))
	return "+".join(parts)

## The macro in a place on the panel; {} when it is empty.
static func at(slot: int) -> Dictionary:
	_load()
	return _macros.get(slot, {})

static func by_id(id: int) -> Dictionary:
	_load()
	for slot in _macros:
		if _macros[slot]["id"] == id:
			return _macros[slot]
	return {}

static func is_empty() -> bool:
	_load()
	return _macros.is_empty()

## Make the macro in this place, or change the one there (it keeps its id).
static func store(slot: int, name: String, keys: Array) -> bool:
	_load()
	keys = clean_keys(keys)
	if slot < 0 or slot >= SLOTS or keys.is_empty():
		return false
	var id: int = _macros[slot]["id"] if _macros.has(slot) else _next_id
	_next_id = maxi(_next_id, id + 1)
	_macros[slot] = {"id": id, "name": clean_name(name, keys), "keys": keys}
	_save()
	return true

static func remove(slot: int) -> void:
	_load()
	if _macros.erase(slot):
		_save()

# --- As a controller button's job -------------------------------------------

static func action_of(slot: int) -> String:
	var macro := at(slot)
	return "" if macro.is_empty() else ACTION_PREFIX + str(macro["id"])

## The macro a job names; {} for any other job and for a deleted macro.
static func of_action(action_id: String) -> Dictionary:
	if not action_id.begins_with(ACTION_PREFIX):
		return {}
	return by_id(int(action_id.substr(ACTION_PREFIX.length())))

## Every macro's job, in the panel's order.
static func actions() -> Array:
	var ids: Array = []
	for slot in SLOTS:
		if not at(slot).is_empty():
			ids.append(action_of(slot))
	return ids

## What to know before keeping a combination; "" for most.
static func warning(keys: Array) -> String:
	if keys == [KEY_CTRL, KEY_SHIFT, KEY_ESCAPE]:
		return "While Task Manager is in front, Windows can ignore Nightfall's clicks and keys."
	if keys == [KEY_META, KEY_L]:
		return "This locks the PC."
	return ""
