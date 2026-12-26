extends SceneTree

## The starting settings of a new install (12-26): what they are, that a
## first choice ends the ones that go with the PC's host, and that nobody
## who had settings before gets any of them.

func _init() -> void:
	var fresh := AppSettings.new()
	FrameDefaults.apply(fresh, false, true)
	assert(fresh.eye_resolution_auto and fresh.beam_length == 1 and fresh.pointer_steady == 3 and fresh.hide_in_room_view)
	assert(fresh.frame_heat_icon == 2 and fresh.frame_battery_icon == 2 and fresh.clipboard_sharing)
	assert(SettingsController.HEAT_ICON_LABELS[2] == "Number" and FrameHeadsetPanel.BATTERY_ICON_LABELS[2] == "Number")
	assert(fresh.frame_cursor_by_host and not fresh.frame_hide_pc_cursor and fresh.host.resolution_start)

	# With this port's Meteor, and with any other host.
	FrameDefaults.apply_cursor(fresh, true, false)
	assert(not fresh.frame_hide_pc_cursor, "a Meteor that can't tell the PC's mouse")
	FrameDefaults.apply_cursor(fresh, true, true)
	assert(fresh.frame_hide_pc_cursor)
	assert(fresh.cursor_mode == AppSettings.CURSOR_MODE_POINTER and fresh.cursor_follow and fresh.sleep_when_put_down)
	FrameDefaults.apply_cursor(fresh, false, false)
	assert(not fresh.frame_hide_pc_cursor and fresh.cursor_mode == AppSettings.CURSOR_MODE_HIDDEN and fresh.cursor_follow and not fresh.sleep_when_put_down)

	# Written and read back; a file from before has none of it.
	var file := ConfigFile.new()
	SettingsPersistence.write_app(file, fresh)
	var again := AppSettings.new()
	SettingsPersistence.read_app(file, again, true, [])
	assert(again.frame_cursor_by_host and again.beam_length == 1 and again.eye_resolution_auto and again.hide_in_room_view)
	var before := AppSettings.new()
	SettingsPersistence.read_app(ConfigFile.new(), before, true, [])
	assert(not before.frame_cursor_by_host and before.beam_length == 0 and not before.eye_resolution_auto and not before.hide_in_room_view)
	assert(before.frame_heat_icon == 1 and before.frame_battery_icon == 0)
	var hosts := ConfigFile.new()
	var host := HostSettings.new()
	host.resolution_start = true
	SettingsPersistence.write_host(hosts, "a", host)
	var read := HostSettings.new()
	SettingsPersistence.read_host(hosts, "a", read, [60, 72], [100, 50], 5, 5)
	assert(read.resolution_start)
	SettingsPersistence.read_host(ConfigFile.new(), "a", read, [60, 72], [100, 50], 5, 5)
	assert(not read.resolution_start)

	# About 1920x1080, or the PC's own size when that is smaller.
	var steps := [100, 90, 80, 70, 60, 50]
	assert(HostSettings.start_pct(steps, Vector2i(1920, 1080)) == 100)
	assert(HostSettings.start_pct(steps, Vector2i(2560, 1440)) in [70, 80])
	assert(HostSettings.start_pct(steps, Vector2i(3840, 2160)) == 50)
	assert(HostSettings.start_pct(steps, Vector2i(1280, 720)) == 100)
	assert(HostSettings.start_pct(steps, Vector2i(3840, 1080)) == 100, "two monitors side by side")
	assert(HostSettings.start_pct([85, 80, 70, 60, 50], Vector2i(7680, 4320)) == 50)

	# Choosing one ends it.
	var source := FileAccess.get_file_as_string("res://src/settings_controller.gd")
	for f in ["cycle_cursor_mode", "cycle_cursor_follow", "toggle_cursor_follow"]:
		assert(source.contains("func %s():\n\tmain.settings.frame_cursor_by_host = false" % f), f)
	assert(source.contains("func cycle_resolution():\n\tmain.settings.host.resolution_start = false"))

	# The glow's Default is the blue it starts with; white chosen before stays white.
	var colors: Array = [Color.WHITE, Color.RED, Color.ORANGE, Color.YELLOW, Color.GREEN, Color(0.15, 0.45, 1.0), Color.PURPLE]
	assert(SettingsController.color_from(fresh, colors, "glow").is_equal_approx(colors[5]))
	assert(SettingsController.color_pick(fresh, colors, "glow").x == SettingsController.HUE_DEFAULT)
	fresh.glow_hue = SettingsController.HUE_DEFAULT
	assert(SettingsController.color_from(fresh, colors, "glow") == colors[5])
	assert(SettingsController.color_from(before, colors, "glow") == Color.WHITE)
	assert(SettingsController.color_from(before, colors, "cursor") == Color.WHITE)
	# The color buttons are always there.
	assert(not FileAccess.get_file_as_string("res://src/menu_schema.gd").contains("_ui_colors_btn"))
	print("All start settings tests passed")
	quit()
