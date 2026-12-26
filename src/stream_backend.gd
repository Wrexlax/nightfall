class_name StreamBackend
extends RefCounted

var _v2: Node = null

var config_mgr: RefCounted = null
var comp_mgr: RefCounted = null

signal log_message(msg: String)
signal connection_started
signal connection_terminated(err, msg)
signal pair_completed(success: bool, msg: String)

func _init(v2_node: Node):
	_v2 = v2_node

func set_config_manager(cm: RefCounted):
	config_mgr = cm
	if _v2:
		var nf_cm = _v2.get_config_manager()
		if nf_cm:
			nf_cm.load_config()

func set_computer_manager(cm: RefCounted):
	comp_mgr = cm

func get_config_manager() -> RefCounted:
	if _v2:
		var nf_cm = _v2.get_config_manager()
		if nf_cm:
			return nf_cm
	return config_mgr

func get_computer_manager() -> RefCounted:
	if _v2:
		var nf_cm = _v2.get_computer_manager()
		if nf_cm:
			return nf_cm
	return comp_mgr

func get_hosts() -> Array:
	var cm = get_config_manager()
	if cm:
		return cm.get_hosts()
	return []

func get_apps(host_id: int) -> Array:
	var cm = get_config_manager()
	if cm:
		return cm.get_apps(host_id)
	return []

func start_pair(ip: String, port: int = 47989) -> String:
	var cm = get_computer_manager()
	if cm:
		return cm.start_pair(ip, port)
	return ""

func get_last_paired_unique_id() -> String:
	var cm = get_computer_manager()
	if cm:
		return cm.get_last_paired_unique_id()
	return ""

func get_app_list(host_id: int, callback: Callable):
	var cm = get_computer_manager()
	if cm:
		cm.get_app_list(host_id, callback)

func establish_stream(host_id: int, app_id: int, options: Dictionary, callback: Callable):
	var cm = get_computer_manager()
	if cm:
		cm.establish_stream(host_id, app_id, options, callback)

func start_stream_v2(host: String, server_info: Dictionary, stream_config: Dictionary, disable_hw: bool = false):
	if _v2:
		_v2.start_stream(host, server_info, stream_config, disable_hw)

func set_local_capture_mode(enabled: bool):
	if _v2 and _v2.has_method("set_local_capture_mode"):
		_v2.set_local_capture_mode(enabled)

func get_local_capture_region() -> Dictionary:
	if _v2 and _v2.has_method("get_local_capture_region"):
		return _v2.get_local_capture_region()
	return {}

func export_diagnostics() -> String:
	if not _v2:
		return "ERROR: Streaming backend unavailable"
	var depth_bridge = _v2.get_depth_bridge()
	if not depth_bridge or not depth_bridge.has_method("export_diagnostics"):
		return "ERROR: Diagnostic exporter unavailable"
	return depth_bridge.export_diagnostics()

func stop_play_stream():
	if _v2:
		_v2.stop_stream()

## Ends the host's session (its /cancel) at the address and port the launch
## used, and calls back with the reply ("" on failure).
func stop_host_session(host_id: int, port: int, callback: Callable):
	var cm = get_computer_manager()
	if not cm:
		callback.call("")
		return
	for h in get_hosts():
		if h.has("id") and h.id == host_id:
			var target_port := port if port > 0 else int(h.get("https_port", 47984))
			cm.stop_stream_at(cm.get_host_address(h), target_port, callback)
			return
	callback.call("")

func cancel_host_stream(host_id: int):
	var cm = get_computer_manager()
	if not cm:
		return
	var hosts = get_hosts()
	var ip = ""
	var port = 47984
	for h in hosts:
		if h.has("id") and h.id == host_id:
			ip = h.get("localaddress", "")
			port = h.get("https_port", 47984)
			break
	if ip.is_empty():
		return
	cm.cancel_host_stream(host_id, ip, port)

func set_cursor_visible(host_id: int, visible: bool, callback: Callable):
	var cm = get_computer_manager()
	if cm:
		cm.set_cursor_visible(host_id, visible, callback)

func fetch_display_manifest(host_id: int, callback: Callable, query: String = ""):
	var cm = get_computer_manager()
	if cm:
		cm.fetch_display_manifest(host_id, callback, query)
	else:
		callback.call({})

func is_streaming() -> bool:
	if _v2:
		return _v2.get_state() == 2
	return false

func send_mouse_position_event(x: int, y: int, ref_w: int, ref_h: int):
	if _v2:
		_v2.get_input_bridge().send_mouse_position(x, y, ref_w, ref_h)

## Mouse Follows Pointer: the native side sends this sample and fills the
## frames in between at 250 Hz. Call once per frame, even when unchanged.
func follow_mouse_position_event(x: int, y: int, ref_w: int, ref_h: int):
	if _v2:
		_v2.get_input_bridge().follow_mouse_position(x, y, ref_w, ref_h)

func stop_mouse_follow():
	if _v2:
		_v2.get_input_bridge().stop_mouse_follow()

func send_mouse_move_event(dx: int, dy: int):
	if _v2:
		_v2.get_input_bridge().send_mouse_move(dx, dy)

func send_mouse_button_event(action: int, button: int):
	if _v2:
		if action == 7:
			_v2.get_input_bridge().send_mouse_button_pressed(button)
		else:
			_v2.get_input_bridge().send_mouse_button_released(button)

## Every key to the PC also goes past key_watch (InputHandler's
## note_key), whatever sent it.
var key_watch: Callable

func send_keyboard_event(keycode: int, action: int, modifiers: int):
	if _v2:
		if key_watch.is_valid():
			key_watch.call(keycode, action)
		_v2.get_input_bridge().send_keyboard_event(keycode, action, modifiers)

# Typed text (voice typing): sent as text in the encrypted input channel.
func send_utf8_text(text: String) -> void:
	if _v2 and not text.is_empty():
		_v2.get_input_bridge().send_utf8_text(text)

func send_scroll_event(clicks: int):
	if _v2:
		_v2.get_input_bridge().send_scroll(clicks)

func send_multi_controller_event(device: int, active_mask: int, buttons: int, lt: int, rt: int, lx: int, ly: int, rx: int, ry: int):
	if _v2:
		_v2.get_input_bridge().send_multi_controller_event(device, active_mask, buttons, lt, rt, lx, ly, rx, ry)

func send_controller_motion(device: int, motion_type: int, x: float, y: float, z: float):
	if _v2:
		_v2.get_input_bridge().send_controller_motion(device, motion_type, x, y, z)

func send_controller_arrival(device: int, active_mask: int, ctype: int, button_flags: int, capabilities: int):
	if _v2:
		_v2.get_input_bridge().send_controller_arrival(device, active_mask, ctype, button_flags, capabilities)

func get_decoder_name() -> String:
	if _v2:
		return _v2.get_decoder_name()
	return ""

func get_video_width() -> int:
	if _v2:
		return _v2.get_video_width()
	return 0

func get_video_height() -> int:
	if _v2:
		return _v2.get_video_height()
	return 0

func is_hw_decode() -> bool:
	if _v2:
		return _v2.is_hw_decode()
	return false

# "HW", "SW", or for PyroWave "SW-GPU" (zero-copy) / "SW-CPU" (CPU readback).
func get_decode_mode() -> String:
	if _v2 and _v2.has_method("get_decode_mode"):
		return _v2.get_decode_mode()
	return "HW" if is_hw_decode() else "SW"

## Frames lost on the network (gaps in frame numbers) since the stream began.
func get_network_frames_lost() -> int:
	if _v2 and _v2.has_method("get_network_frames_lost"):
		return _v2.get_network_frames_lost()
	return 0

func get_frames_dropped() -> int:
	if _v2:
		return _v2.get_frames_dropped()
	return 0

func get_frames_decoded() -> int:
	if _v2:
		return _v2.get_frames_decoded()
	return 0

## Moonlight frame number of the frame most recently handed to the display,
## or 0 (also from a native library that predates it).
func get_presented_frame_number() -> int:
	if _v2 and _v2.has_method("get_presented_frame_number"):
		return _v2.get_presented_frame_number()
	return 0

func get_decode_queue_size() -> int:
	if _v2:
		return _v2.get_decode_queue_size()
	return 0

func get_last_frame_latency() -> int:
	if _v2:
		return _v2.get_last_frame_latency_us()
	return 0

## Steam Frame: the host's address on a second network path, "" for none
## (FrameSecondLink). Nothing happens where the library has no such thing.
func set_second_link(address: String) -> void:
	if _v2 and _v2.has_method("set_second_link"):
		_v2.set_second_link(address)

## What the second link's pings tell Meteor. choice: -1 nothing (plain pings),
## 0 copies on both links, 1 the second link first, 2 no second link. rev: the
## last pick in Meteor's own menu seen, -1 to send none.
func set_second_link_choice(choice: int, rev: int) -> void:
	if _v2 and _v2.has_method("set_second_link_choice"):
		_v2.set_second_link_choice(choice, rev)

## Asks the host for a keyframe now; false when it couldn't be asked (no
## stream, or a native library that predates this).
func request_keyframe() -> bool:
	if _v2 and _v2.has_method("request_keyframe"):
		return _v2.request_keyframe()
	return false

## "Adapter first": the headset itself judges whether the adapter's link can
## carry the stream alone, and asks Meteor for both whenever it can't. Only
## for a Meteor that knows the request ("link-hold").
func set_second_link_watch(enabled: bool) -> void:
	if _v2 and _v2.has_method("set_second_link_watch"):
		_v2.set_second_link_watch(enabled)

## Steam Frame: whether the Wi-Fi scan guard may be taken at all. Told before
## every start, since the library takes it by itself then.
func set_scan_guard_wanted(wanted: bool) -> void:
	if _v2 and _v2.has_method("set_scan_guard_wanted"):
		_v2.set_scan_guard_wanted(wanted)

## Steam Frame: let the Wi-Fi scan guard go (false) or take it again (true).
func set_scan_guard_hold(hold: bool) -> void:
	if _v2 and _v2.has_method("set_scan_guard_hold"):
		_v2.set_scan_guard_hold(hold)

## The controls (and the connection's own "are you there") over the second
## link as well, so a stream outlives either link going silent. Only for a
## Meteor that takes both as one headset ("control-both"). The library turns
## it off at the start of every stream: ask after the stream has started,
## and before set_second_link(), which is what applies it.
func set_second_link_control(enabled: bool) -> void:
	if _v2 and _v2.has_method("set_second_link_control"):
		_v2.set_second_link_control(enabled)

## What came over each path since set_second_link(); {} without the feature.
func second_link_stats() -> Dictionary:
	if _v2 and _v2.has_method("get_second_link_stats"):
		return _v2.get_second_link_stats()
	return {}

func get_network_latency_ms() -> int:
	if _v2 and _v2.has_method("get_network_latency_ms"):
		return _v2.get_network_latency_ms()
	return -1

func take_performance_stats() -> Dictionary:
	if _v2 and _v2.has_method("take_performance_stats"):
		return _v2.take_performance_stats()
	return {}

func set_depth_model(model_id: int):
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			db.set_depth_model(model_id)

func configure_depth(model_id: int, requested_backend: int):
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			db.configure_depth(model_id, requested_backend)

func set_depth_gpu_priority(priority: int):
	if _v2:
		var db = _v2.get_depth_bridge()
		if db and db.has_method("set_depth_gpu_priority"):
			db.set_depth_gpu_priority(priority)

## On-headset depth fed straight from the video decoder (Steam Frame). False
## from a native library without it, and then the calls below do nothing.
func has_decoder_depth() -> bool:
	var db = _v2.get_depth_bridge() if _v2 else null
	return db != null and db.has_method("has_decoder_depth") and db.has_decoder_depth()

func set_decoder_depth_enabled(enabled: bool) -> void:
	if has_decoder_depth():
		_v2.get_depth_bridge().set_decoder_depth_enabled(enabled)

## Whether one of the headset's own depth models can be used here.
func decoder_depth_model_present(model_index: int) -> bool:
	if not has_decoder_depth():
		return false
	var db = _v2.get_depth_bridge()
	return db.has_method("decoder_depth_model_present") and db.decoder_depth_model_present(model_index)

## The part of each decoded frame to make depth for (the primary screen's).
func set_decoder_depth_region(region: Vector4) -> void:
	if has_decoder_depth():
		_v2.get_depth_bridge().set_decoder_depth_region(region.x, region.y, region.z, region.w)

func take_decoder_depth_report() -> String:
	return _v2.get_depth_bridge().take_decoder_depth_report() if has_decoder_depth() else ""

func set_depth_hz_cap(hz: int):
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			db.set_depth_hz_cap(hz)

func get_depth_backend_capabilities(model_id: int) -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_depth_backend_capabilities(model_id)
	return 1 # CPU

func get_effective_depth_backend() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_effective_depth_backend()
	return 1 # CPU

func get_depth_backend_status() -> String:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_depth_backend_status()
	return ""

func submit_depth_frame(data: PackedByteArray, w: int, h: int):
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			db.submit_depth_frame(data, w, h)

func supports_native_depth_capture() -> bool:
	if not _v2 or not _v2.has_method("get_texture_uploader"):
		return false
	var uploader = _v2.get_texture_uploader()
	return uploader != null and uploader.has_method("supports_native_depth_capture") and uploader.supports_native_depth_capture()

## The part of the frame on-device depth sees ((x, y, w, h) in [0, 1]; empty for all of it).
## With several screens in one frame, the native XR renderer passes the primary's part here.
## Without this forwarder its has_method() check failed and depth saw every screen at once.
func set_native_depth_capture_crop(crop: PackedFloat32Array):
	if not _v2 or not _v2.has_method("get_texture_uploader"):
		return
	var uploader = _v2.get_texture_uploader()
	if uploader != null and uploader.has_method("set_native_depth_capture_crop"):
		uploader.set_native_depth_capture_crop(crop)

func request_native_depth_capture(width: int, height: int):
	if not _v2 or not _v2.has_method("get_texture_uploader"):
		return
	var uploader = _v2.get_texture_uploader()
	if uploader != null and uploader.has_method("request_native_depth_capture"):
		uploader.request_native_depth_capture(width, height)

func consume_native_depth_capture() -> PackedByteArray:
	if not _v2 or not _v2.has_method("get_texture_uploader"):
		return PackedByteArray()
	var uploader = _v2.get_texture_uploader()
	if uploader != null and uploader.has_method("consume_native_depth_capture"):
		return uploader.consume_native_depth_capture()
	return PackedByteArray()

func get_depth_map() -> PackedByteArray:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_depth_map()
	return PackedByteArray()

func get_depth_model_size() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_depth_model_size()
	return 256

func get_depth_model_width() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			if db.has_method("get_depth_model_width"):
				return db.get_depth_model_width()
			return db.get_depth_model_size()
	return 256

func get_depth_model_height() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			if db.has_method("get_depth_model_height"):
				return db.get_depth_model_height()
			return db.get_depth_model_size()
	return 256

func get_depth_model_input_width() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			if db.has_method("get_depth_model_input_width"):
				return db.get_depth_model_input_width()
			return get_depth_model_width()
	return 256

func get_depth_model_input_height() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			if db.has_method("get_depth_model_input_height"):
				return db.get_depth_model_input_height()
			return get_depth_model_height()
	return 256

func get_depth_last_inference_ms() -> float:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_depth_last_inference_ms()
	return 0.0

func get_depth_last_inference_hz() -> float:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_depth_last_inference_hz()
	return 0.0

func get_depth_last_age_ms() -> float:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db and db.has_method("get_depth_last_age_ms"):
			return db.get_depth_last_age_ms()
	return 0.0

func get_depth_last_skipped_frames() -> int:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db and db.has_method("get_depth_last_skipped_frames"):
			return db.get_depth_last_skipped_frames()
	return 0

func get_device_model() -> String:
	if _v2:
		var db = _v2.get_depth_bridge()
		if db:
			return db.get_device_model()
	return ""

func probe_video_format(codec_pref: int, disable_hw: bool) -> int:
	if _v2:
		return _v2.probe_video_format(codec_pref, disable_hw)
	return 1

func probe_all_video_formats() -> Dictionary:
	if _v2 and _v2.has_method("probe_all_video_formats"):
		return _v2.probe_all_video_formats()
	var result = {}
	result["h264"] = true
	result["hevc"] = false
	result["av1"] = false
	result["raw"] = true
	return result

func get_server_codec_mode_support() -> int:
	if _v2 and _v2.has_method("get_server_codec_mode_support"):
		return _v2.get_server_codec_mode_support()
	return 0

func get_shader_material():
	if _v2:
		return _v2.get_shader_material()
	return null

## Smooth Video, not offered in the menu (TextureUploader.set_smooth_video; the queue is
## in addons/nightfall-stream/src/video/smooth_video_queue.h). Pictures are
## held one headset frame and shown at the PC's spacing. Needs a native
## library with it (has_method), else nothing changes.
var _smooth_on := false
var _smooth_seconds := 0
const SMOOTH_LOG_SECONDS := 10

func _uploader():
	if not _v2 or not _v2.has_method("get_texture_uploader"):
		return null
	return _v2.get_texture_uploader()

func apply_smooth_video(on: bool, refresh_hz: float) -> void:
	var uploader = _uploader()
	if uploader == null or not uploader.has_method("set_smooth_video"):
		_smooth_on = false
		return
	uploader.set_smooth_video(on, int(1000000.0 / maxf(refresh_hz, 30.0)))
	if on != _smooth_on:
		_smooth_seconds = 0
		if not on:
			uploader.take_smooth_stats()
	_smooth_on = on

func smooth_tick() -> void:
	if not _smooth_on:
		return
	var uploader = _uploader()
	if uploader != null:
		uploader.smooth_tick()

## Once a second; a line for the log every SMOOTH_LOG_SECONDS while on.
func smooth_log_line() -> String:
	if not _smooth_on:
		return ""
	_smooth_seconds += 1
	if _smooth_seconds < SMOOTH_LOG_SECONDS:
		return ""
	_smooth_seconds = 0
	var uploader = _uploader()
	if uploader == null:
		return ""
	return smooth_line_from(uploader.take_smooth_stats(), SMOOTH_LOG_SECONDS)

static func smooth_line_from(st: Dictionary, seconds: int) -> String:
	return "[SMOOTH] last %d s: %d pictures shown, %d skipped (two due at once), %d dropped (too many waiting), waited %.1f ms on average, %d waiting now" % [
		seconds, int(st.get("shown", 0)), int(st.get("skipped", 0)), int(st.get("overflowed", 0)),
		float(st.get("held_ms", 0.0)), int(st.get("waiting", 0))]

func consume_new_frame() -> bool:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader:
			return uploader.consume_new_frame()
	return false

# Android/GLES direct-render path. These values belong to the latest
# SurfaceTexture image and are consumed by NightfallXrRenderer without a
# full-resolution Godot SubViewport conversion.
func get_oes_texture_id() -> int:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader and uploader.has_method("get_oes_texture_id"):
			return uploader.get_oes_texture_id()
	return 0

# Authoritative decoder transfer function: 0=SDR, 1=PQ/ST 2084, 2=HLG.
# Kept beside the OES accessors because the value describes those raw samples.
func get_color_transfer_type() -> int:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader and uploader.has_method("get_color_transfer_type"):
			return uploader.get_color_transfer_type()
	return 0

func get_oes_transform_matrix() -> PackedFloat32Array:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader and uploader.has_method("get_oes_transform_matrix"):
			return uploader.get_oes_transform_matrix()
	return PackedFloat32Array()

# Ownership of the returned GLsync transfers to NightfallXrRenderer.
func get_oes_ready_fence() -> int:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader and uploader.has_method("consume_oes_ready_fence"):
			return uploader.consume_oes_ready_fence()
	return 0

func set_native_direct_mode(enabled: bool) -> void:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader and uploader.has_method("set_native_direct_mode"):
			uploader.set_native_direct_mode(enabled)

func get_native_depth_guide_texture_id() -> int:
	if _v2:
		var uploader = _v2.get_texture_uploader()
		if uploader and uploader.has_method("get_native_depth_guide_texture_id"):
			return uploader.get_native_depth_guide_texture_id()
	return 0

# True only once the CURRENT session's first decoded frame has actually been
# wired into the shader material's tex_y (native StreamConnection::display_wired_).
# A shader material's tex_y parameter can hold a non-null Texture2DRD/RID that
# still passes RID.is_valid() while pointing at a previous session's freed GPU
# texture - that check alone can't tell "stale" from "fresh", so this asks the
# native side directly instead of guessing from the Godot-side RID.
func is_display_ready() -> bool:
	if _v2 and _v2.has_method("is_display_ready"):
		return _v2.is_display_ready()
	return false

func get_codec_capabilities_info() -> String:
	if _v2 and _v2.has_method("get_codec_capabilities_info"):
		return _v2.get_codec_capabilities_info()
	return ""

func browse_mdns(timeout: float) -> Array:
	if ClassDB.class_exists("MdnsBrowser"):
		var mdns_browser = ClassDB.instantiate("MdnsBrowser")
		if mdns_browser:
			return mdns_browser.browse(timeout)
	return []

func browse_mdns_usb(iface_name: String, timeout: float) -> Array:
	if ClassDB.class_exists("MdnsBrowser"):
		var mdns_browser = ClassDB.instantiate("MdnsBrowser")
		if mdns_browser:
			return mdns_browser.browse_on_interface(iface_name, timeout)
	return []

## Clipboard sharing (ClipboardSharing): reads (write false) or sets the
## host's clipboard through its paired API. callback gets {"ok", "status",
## "text"}; {"ok": false} with a native library that predates it.
func request_clipboard(host_id: int, write: bool, text: String, callback: Callable) -> void:
	var manager = get_computer_manager()
	if manager != null and manager.has_method("request_clipboard"):
		manager.request_clipboard(host_id, write, text, callback)
	else:
		callback.call({"ok": false, "status": 0})
