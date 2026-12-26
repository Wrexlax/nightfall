extends SceneTree

# Steam Frame 9n with Meteor 0.9.0-sf20: the headset names itself in its
# hello, and Meteor leaves its PCVR menu out while a Steam Frame is in use.

func _init() -> void:
	assert(MeteorClient.hello_headers.is_empty(), "nothing is added on other devices")
	var client := FileAccess.get_file_as_string("res://src/meteor_client.gd")
	assert(client.contains('request.request("http://%s:%d/meteor" % [host, port], hello_headers)'))
	var main_src := FileAccess.get_file_as_string("res://main.gd")
	assert(main_src.count('MeteorClient.hello_headers = PackedStringArray(["X-Nightfall-Device: steam-frame"])') == 2)
	var kind := FileAccess.get_file_as_string("res://meteor/src/headset_kind.rs")
	assert(kind.contains('const HEADER: &str = "x-nightfall-device";') and kind.contains('const FRAME_VALUE: &str = "steam-frame";'))
	var discovery := FileAccess.get_file_as_string("res://meteor/src/discovery.rs")
	assert(discovery.contains('if path == "/meteor" && method == "GET" {\n        crate::headset_kind::note('))
	var tray := FileAccess.get_file_as_string("res://meteor/src/tray_windows.rs")
	assert(tray.contains("if crate::headset_kind::pc_vr_menu_hidden() {std::ptr::null_mut()} else {CreatePopupMenu()}"))
	var version := FileAccess.get_file_as_string("res://meteor/tools/frame-version.txt").strip_edges()
	assert(version.begins_with("0.9.0-port.") or version.trim_prefix("0.9.0-sf").to_int() >= 20, "sf20 or later")
	print("All frame 9n tests passed")
	quit()
