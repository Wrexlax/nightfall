class_name MeteorClient
extends RefCounted

## Nightfall Frame Meteor (meteor/) is an optional companion app on the Sunshine PC.
## Before each launch the client asks it, on discovery_port(), which ports to
## use. When it answers, the launch, RTSP, and stream traffic go through
## Meteor's ports instead of Sunshine's; Meteor forwards them to Sunshine.

## Meteor's discovery port sits this far below the host's base (HTTP) port:
## 47900 for the default 47989, 49900 for a second host on 49989. Keep in
## sync with DISCOVERY_BELOW_BASE in meteor/src/config.rs.
const DISCOVERY_BELOW_BASE := 89
## The host's HTTP port is 5 above its HTTPS port.
const HTTPS_BELOW_BASE := 5
const PROTOCOL_VERSION := 1
const PROBE_TIMEOUT_SEC := 0.8
## Read by NightfallComputerManager::establish_stream() in place of the host's
## saved HTTPS port.
const HTTPS_PORT_OPTION := "meteor_https_port"

## Meteor's port map for this host, or {} when Meteor isn't running there.
## sunshine_https_port guards against a Meteor that fronts a different
## Sunshine instance on the same PC.
## Steam Frame: sent with the hello, so that this port's Meteor can leave its PCVR menu out while a Steam Frame is the headset in use.
## Set once at start by main.gd; empty on every other device.
static var hello_headers := PackedStringArray()

static func probe(owner: Node, ip: String, sunshine_https_port: int) -> Dictionary:
	if ip.is_empty():
		return {}
	var port := discovery_port(sunshine_https_port)
	if is_link_local(ip):
		# Godot's HTTP client can't reach a zoned link-local address (USB
		# Link); nightfall-stream's can.
		var url := "http://[%s]:%d/meteor" % [zone_address(ip).replace("%", "%25"), port]
		return parse_info(await _native_get(owner, url), sunshine_https_port)
	var request := HTTPRequest.new()
	request.timeout = PROBE_TIMEOUT_SEC
	owner.add_child(request)
	var host := "[%s]" % ip if ":" in ip else ip
	var err := request.request("http://%s:%d/meteor" % [host, port], hello_headers)
	if err != OK:
		request.queue_free()
		return {}
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {}
	return parse_info(PackedByteArray(result[3]).get_string_from_utf8(), sunshine_https_port)

## The Stream Connection choice as Meteor has it: { "choice": 0 both links, 1 the
## adapter first, 2 Wi-Fi only; "rev": the number of the last pick made in
## its own menu }. Empty when it doesn't answer, or is too old to keep one.
## From a Meteor that says so, also "depth": whether it offers depth now.
## Asked every couple of seconds while a stream runs, so it has its own small
## page that Meteor answers without writing to its log.
## `query`: "?cursor=<0|1>&crev=<n>", this headset's Hide PC Cursor and the
## number of the last tray pick of it it has seen (Meteor's "cursor-sync").
static func link_pick(owner: Node, ip: String, sunshine_https_port: int, query := "") -> Dictionary:
	if ip.is_empty() or is_link_local(ip):
		return {}
	var request := HTTPRequest.new()
	request.timeout = PROBE_TIMEOUT_SEC
	owner.add_child(request)
	var host := "[%s]" % ip if ":" in ip else ip
	if request.request("http://%s:%d/meteor/link%s" % [host, discovery_port(sunshine_https_port), query]) != OK:
		request.queue_free()
		return {}
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {}
	return parse_link_pick(PackedByteArray(result[3]).get_string_from_utf8())

## Steam Frame: has Meteor press a volume or playback key on the PC (this
## port's Meteor, "media-keys"; meteor/src/media_keys.rs says why the stream
## can't carry them). `key` is one of MEDIA_KEYS' names. Meteor's answer when
## it pressed the key: { "pressed": key, "muted": whether
## the PC's sound is muted now }; empty otherwise. Meteor only presses keys
## for the headset whose stream it carries.
const MEDIA_KEYS := ["mute", "volume-down", "volume-up", "next", "previous", "stop", "play-pause"]

static func media_key_url(ip: String, sunshine_https_port: int, key: String) -> String:
	var host := "[%s]" % ip if ":" in ip else ip
	return "http://%s:%d/meteor/media?key=%s" % [host, discovery_port(sunshine_https_port), key]

static func media_key(owner: Node, ip: String, sunshine_https_port: int, key: String) -> Dictionary:
	if ip.is_empty() or is_link_local(ip) or key not in MEDIA_KEYS:
		return {}
	var request := HTTPRequest.new()
	request.timeout = 2.0
	owner.add_child(request)
	if request.request(media_key_url(ip, sunshine_https_port, key), PackedStringArray(), HTTPClient.METHOD_POST) != OK:
		request.queue_free()
		return {}
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {}
	return parse_media_answer(PackedByteArray(result[3]).get_string_from_utf8(), key)

static func parse_media_answer(body: String, key: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(body) != OK or not json.data is Dictionary or json.data.get("pressed", "") != key:
		return {}
	var answer := {"pressed": key}
	if json.data.get("muted", null) is bool:
		answer["muted"] = json.data["muted"]
	return answer

## Steam Frame: which of Windows' cursors the PC shows (this port's Meteor,
## "cursor-shape"; meteor/src/cursor_shape.rs). Meteor holds the
## question until the cursor is no longer `seen`, or for 4 seconds, so this
## can be asked again as soon as it answers. The name (PcCursorShapes), or ""
## when there was no answer. Meteor only tells the headset whose stream it
## carries.
const CURSOR_TIMEOUT_SEC := 6.0

static func cursor_shape_url(ip: String, sunshine_https_port: int, seen: String) -> String:
	var host := "[%s]" % ip if ":" in ip else ip
	return "http://%s:%d/meteor/cursor?seen=%s" % [host, discovery_port(sunshine_https_port), seen.uri_encode()]

static func cursor_shape(owner: Node, ip: String, sunshine_https_port: int, seen: String) -> String:
	return parse_cursor_answer(await _held_question(owner, ip, cursor_shape_url(ip, sunshine_https_port, seen)))

## The answer to a question Meteor may hold for a few seconds; "" without one.
static func _held_question(owner: Node, ip: String, url: String) -> String:
	if ip.is_empty() or is_link_local(ip):
		return ""
	var request := HTTPRequest.new()
	request.timeout = CURSOR_TIMEOUT_SEC
	owner.add_child(request)
	if request.request(url) != OK:
		request.queue_free()
		return ""
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return ""
	return PackedByteArray(result[3]).get_string_from_utf8()

## Steam Frame: whether the PC's own mouse is being moved (this port's Meteor,
## "mouse-moves"; meteor/src/pc_mouse.rs), held like the cursor's shape until it
## differs from `seen`. 1, 0, or -1 when there was no answer.
static func mouse_moves(owner: Node, ip: String, sunshine_https_port: int, seen: bool) -> int:
	return parse_mouse_answer(await _held_question(owner, ip, mouse_moves_url(ip, sunshine_https_port, seen)))

static func mouse_moves_url(ip: String, sunshine_https_port: int, seen: bool) -> String:
	var host := "[%s]" % ip if ":" in ip else ip
	return "http://%s:%d/meteor/mouse?seen=%d" % [host, discovery_port(sunshine_https_port), int(seen)]

static func parse_mouse_answer(body: String) -> int:
	var json := JSON.new()
	if json.parse(body) != OK or not json.data is Dictionary or not json.data.get("moving", null) is bool:
		return -1
	return int(json.data["moving"])

## The name in Meteor's answer, if it looks like one (a few lowercase letters
## and dashes); "" otherwise.
static func parse_cursor_answer(body: String) -> String:
	var json := JSON.new()
	if json.parse(body) != OK or not json.data is Dictionary:
		return ""
	var shape = json.data.get("cursor", null)
	if not shape is String or shape.is_empty() or shape.length() > 24:
		return ""
	for c in shape:
		if not (c == "-" or (c >= "a" and c <= "z")):
			return ""
	return shape

static func parse_link_pick(body: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(body) != OK:
		return {}
	var answer = json.data
	if not answer is Dictionary or answer.get("service", "") != "nightfall-meteor":
		return {}
	var link = answer.get("link", null)
	if not link is Dictionary or not link.has("choice") or not link.has("rev"):
		return {}
	var pick := {"choice": clampi(int(link["choice"]), 0, 2), "rev": clampi(int(link["rev"]), 0, 255)}
	# Whether depth is offered at this moment.
	if answer.get("depth", null) is bool:
		pick["depth"] = answer["depth"]
	# Hide PC Cursor as picked in Meteor's tray menu, and that pick's number.
	var cursor = answer.get("cursor", null)
	if cursor is Dictionary and cursor.get("hidden", null) is bool and cursor.has("rev"):
		pick["cursor_hidden"] = cursor["hidden"]
		pick["cursor_rev"] = clampi(int(cursor["rev"]), 0, 255)
	# To a streaming headset: whether the PC's sound is muted.
	if answer.get("muted", null) is bool:
		pick["muted"] = answer["muted"]
	return pick

## Where the Meteor in front of a host with this HTTPS port answers.
static func discovery_port(sunshine_https_port: int) -> int:
	return sunshine_https_port + HTTPS_BELOW_BASE - DISCOVERY_BELOW_BASE

static func is_link_local(ip: String) -> bool:
	return ip.to_lower().begins_with("fe80:")

## A link-local address with the USB Link interface as its zone
## ("fe80::1%usb0"), which sockets need to know where to send. Other
## addresses, and ones that already have a zone, come back unchanged.
static func zone_address(ip: String) -> String:
	if not is_link_local(ip) or "%" in ip or not ClassDB.class_exists("UsbLinkBridge"):
		return ip
	var iface: String = ClassDB.instantiate("UsbLinkBridge").get_interface_name()
	return ip if iface.is_empty() else "%s%%%s" % [ip, iface]

## GET through nightfall-stream's HttpRequester; the body, or "" on failure.
static func _native_get(owner: Node, url: String) -> String:
	if not ClassDB.class_exists("HttpRequester"):
		return ""
	var state := {"done": false, "code": 0, "body": PackedByteArray()}
	var requester = ClassDB.instantiate("HttpRequester")
	requester.request(url, "GET", PackedByteArray(), {}, {}, func(code: int, body: PackedByteArray, _headers, _error) -> void:
		state["code"] = code
		state["body"] = body
		state["done"] = true, int(PROBE_TIMEOUT_SEC * 1000))
	var give_up := Time.get_ticks_msec() + int(PROBE_TIMEOUT_SEC * 1000) + 500
	while not state["done"] and Time.get_ticks_msec() < give_up:
		await owner.get_tree().process_frame
	if not state["done"] or state["code"] != 200:
		return ""
	return PackedByteArray(state["body"]).get_string_from_utf8()

static func parse_info(body: String, sunshine_https_port: int) -> Dictionary:
	# Something else may answer on the port; JSON.parse_string() would log an error.
	var json := JSON.new()
	if json.parse(body) != OK:
		return {}
	var info = json.data
	if not info is Dictionary or info.get("service", "") != "nightfall-meteor":
		return {}
	if int(info.get("protocol", 0)) != PROTOCOL_VERSION:
		push_warning("Nightfall Frame Meteor speaks protocol %d, expected %d" % [int(info.get("protocol", 0)), PROTOCOL_VERSION])
		return {}
	var ports = info.get("ports", {})
	var sunshine = info.get("sunshine", {})
	if not ports is Dictionary or not sunshine is Dictionary:
		return {}
	if int(sunshine.get("https", 0)) != sunshine_https_port:
		return {}
	if int(ports.get("https", 0)) <= 0 or int(ports.get("rtsp", 0)) <= 0:
		return {}
	return info

## Points Sunshine's RTSP session URL at Meteor's RTSP port. moonlight-common-c
## only takes the port from this URL; it connects to the host it was given.
static func route_rtsp_url(session_url: String, info: Dictionary) -> String:
	if info.is_empty() or session_url.is_empty():
		return session_url
	var port_re := RegEx.create_from_string(":(\\d+)/?$")
	var found := port_re.search(session_url)
	if found == null:
		return session_url
	return session_url.substr(0, found.get_start(1)) + str(int(info["ports"]["rtsp"])) + session_url.substr(found.get_end(1))

## Keep in sync with FORMAT_PCM_S16LE_48K_MONO in meteor/src/mic.rs and
## ENCRYPTION in meteor/src/crypto.rs.
const MIC_FORMAT := "pcm_s16le_48k_mono"
const MIC_FORMAT_OPUS := "opus_48k_mono"
const ENCRYPTION := "x25519-hkdf-sha256-aes256gcm"
## Meteor keys this client has seen, by Sunshine host (see check_key()).
const KEYS_FILE := "user://meteor_keys.cfg"
enum KeyCheck { NEW, SAME, CHANGED }

## Meteor's public key (64 hex digits), which its side channels are
## encrypted for, or "" if it sent none.
static func meteor_key(info: Dictionary) -> String:
	var key := String(info.get("key", "")).to_lower()
	if key.length() != 64:
		return ""
	for c in key:
		if not c in "0123456789abcdef":
			return ""
	return key

## XR control is discovered only after the caller checks the remembered host key.
static func xr_info(info: Dictionary) -> Dictionary:
	var xr = info.get("xr", {})
	if not xr is Dictionary or meteor_key(info).is_empty(): return {}
	var raw_port = xr.get("port", 0)
	if not raw_port is int and not raw_port is float: return {}
	if not is_finite(float(raw_port)) or raw_port < 1 or raw_port > 65535 or raw_port != floor(raw_port): return {}
	var port := int(raw_port)
	if xr.get("backend", "") != "linux-nvidia": return {}
	if xr.get("authorization", "") != "allowlist": return {}
	var protocol = xr.get("protocol", 1)
	if (not protocol is int and not protocol is float) or protocol != 1: return {}
	return {"port": port, "key": meteor_key(info)}

## Meteor's microphone offer ({port, formats, encryption, key, opus}), or {} when
## it has no microphone device, or none in a format and encryption this
## client sends.
static func mic_info(info: Dictionary) -> Dictionary:
	var mic = info.get("mic", {})
	if not mic is Dictionary or int(mic.get("port", 0)) <= 0:
		return {}
	var formats = mic.get("formats", [])
	if not formats is Array or not (formats.has(MIC_FORMAT) or formats.has(MIC_FORMAT_OPUS)):
		return {}
	if mic.get("encryption", "") != ENCRYPTION or meteor_key(info).is_empty():
		return {}
	var offer: Dictionary = mic.duplicate()
	offer["key"] = meteor_key(info)
	offer["opus"] = formats.has(MIC_FORMAT_OPUS)
	return offer

## Whether Meteor plays only microphone sessions it was told about
## (meteor/src/mic.rs, "register"): then Nightfall tells it each session's key.
static func mic_wants_register(offer: Dictionary) -> bool:
	return offer.get("register", "") == MIC_REGISTER_PATH

const MIC_REGISTER_PATH := "/meteor/mic/session"

## Tells Meteor this microphone session's public key, over TCP from the
## streaming address. True when accepted.
static func register_mic_session(owner: Node, ip: String, sunshine_https_port: int, session_hex: String) -> bool:
	if ip.is_empty() or session_hex.length() != 64 or not ClassDB.class_exists("HttpRequester"):
		return false
	var host := zone_address(ip).replace("%", "%25")
	if ":" in host: host = "[%s]" % host
	var url := "http://%s:%d%s" % [host, discovery_port(sunshine_https_port), MIC_REGISTER_PATH]
	var payload := JSON.stringify({"session": session_hex}).to_utf8_buffer()
	var state := {"done": false, "code": 0}
	var requester = ClassDB.instantiate("HttpRequester")
	requester.request(url, "POST", payload, {"Content-Type": "application/json"}, {}, func(code: int, _body, _headers, _error) -> void:
		state.code = code
		state.done = true, 2500)
	var deadline := Time.get_ticks_msec() + 3000
	while not state.done and Time.get_ticks_msec() < deadline:
		await owner.get_tree().process_frame
	return state.code == 200

## Trust on first use: the first key a host's Meteor sends is remembered,
## and a different one later means another program answered as Meteor (or
## Meteor was reinstalled), so the client doesn't use it until the user
## forgets the old key (Settings > Connection).
static func check_key(remembered: String, offered: String) -> KeyCheck:
	if remembered.is_empty():
		return KeyCheck.NEW
	return KeyCheck.SAME if remembered == offered else KeyCheck.CHANGED

## Which host a remembered key belongs to: the id the host gave when paired,
## which PIN pairing remembers it under too. A saved host's "uuid" won't do: it
## is this client's own id, the same for every host.
static func key_id(host: Dictionary, address: String) -> String:
	var server := String(host.get("server_unique_id", ""))
	return server if not server.is_empty() else address

static func remembered_key(host_id: String) -> String:
	var keys := ConfigFile.new()
	keys.load(KEYS_FILE)
	return String(keys.get_value("keys", host_id, ""))

static func remember_key(host_id: String, key: String) -> void:
	var keys := ConfigFile.new()
	keys.load(KEYS_FILE)
	keys.set_value("keys", host_id, key)
	keys.save(KEYS_FILE)

static func forget_keys() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(KEYS_FILE))

## Meteor's host depth offer ({port, width, height, model, key, ...}), or {}
## when it isn't offering depth in a format and encryption this client reads.
## Virtual display capability reported by Meteor ({driver_installed, max_count}),
## or {} when the bundled host doesn't support virtual displays.
static func virtual_display_info(info: Dictionary) -> Dictionary:
	var vd = info.get("virtual_display", {})
	if not vd is Dictionary or not vd.get("driver_installed", false):
		return {}
	return {"driver_installed": true, "max_count": int(vd.get("max_count", 1))}

## Sends POST /meteor/virtual to request virtual display creation or removal.
## count must be 0 (disable) or 1 (enable). Calls back with true on success.
static func post_virtual(owner: Node, host: String, sunshine_https_port: int, count: int, callback: Callable) -> void:
	var port := discovery_port(sunshine_https_port)
	var url := "http://%s:%d/meteor/virtual" % [host, port]
	var body := JSON.stringify({"count": count})
	var request := HTTPRequest.new()
	owner.add_child(request)
	var err := request.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		request.queue_free()
		callback.call(false, {})
		return
	var result: Array = await request.request_completed
	request.queue_free()
	var ok: bool = result[0] == HTTPRequest.RESULT_SUCCESS and result[1] in [200, 202]
	# Meteor reports whether it applied the change through Vibepollo's config
	# reload or fell back to restarting the host, which decide how long the
	# client must wait before the new manifest is available.
	var reply := {}
	if ok and result.size() > 3:
		var parsed = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
		if parsed is Dictionary:
			reply = parsed
	callback.call(ok, reply)

static func depth_info(info: Dictionary) -> Dictionary:
	var depth = info.get("depth", {})
	if not depth is Dictionary or depth.is_empty():
		return {}
	var formats = depth.get("formats", [])
	if not formats is Array or not formats.has("L8") or depth.get("compression", "") != "zstd":
		return {}
	if int(depth.get("port", 0)) <= 0 or int(depth.get("width", 0)) <= 0 or int(depth.get("height", 0)) <= 0:
		return {}
	if depth.get("encryption", "") != ENCRYPTION or meteor_key(info).is_empty():
		return {}
	var offer: Dictionary = depth.duplicate()
	offer["key"] = meteor_key(info)
	return offer
