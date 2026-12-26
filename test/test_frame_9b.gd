extends SceneTree

# Steam Frame 9b: the log lists, once, the heat limits the system itself sets
# (trip points per temperature sensor) and the brakes it has (cooling
# devices). A made-up /sys/class/thermal here.

func _write(base: String, files: Dictionary) -> void:
	for rel in files:
		DirAccess.make_dir_recursive_absolute(base.path_join(rel).get_base_dir())
		var f := FileAccess.open(base.path_join(rel), FileAccess.WRITE)
		f.store_string(str(files[rel]) + "\n")
		f.close()

func _init() -> void:
	var base := OS.get_user_data_dir().path_join("frame_9b_sys")
	_write(base, {
		# Two graphics sensors with the same limits, in thousandths of a degree.
		"thermal_zone0/type": "gpuss-0", "thermal_zone0/temp": "61000",
		"thermal_zone0/trip_point_0_temp": "95000", "thermal_zone0/trip_point_0_type": "passive",
		"thermal_zone0/trip_point_1_temp": "115000", "thermal_zone0/trip_point_1_type": "critical",
		"thermal_zone1/type": "gpuss-1", "thermal_zone1/temp": "60000",
		"thermal_zone1/trip_point_0_temp": "95000", "thermal_zone1/trip_point_0_type": "passive",
		"thermal_zone1/trip_point_1_temp": "115000", "thermal_zone1/trip_point_1_type": "critical",
		# A processor sensor with its own, one of them a placeholder.
		"thermal_zone2/type": "cpu-0-0", "thermal_zone2/temp": "55000",
		"thermal_zone2/trip_point_0_temp": "-273000", "thermal_zone2/trip_point_0_type": "passive",
		"thermal_zone2/trip_point_1_temp": "110000", "thermal_zone2/trip_point_1_type": "hot",
		# A sensor with no limit at all.
		"thermal_zone3/type": "battery", "thermal_zone3/temp": "31000",
		"cooling_device0/type": "thermal-devfreq-0", "cooling_device0/max_state": "6", "cooling_device0/cur_state": "2",
		"cooling_device1/type": "fan", "cooling_device1/max_state": "5", "cooling_device1/cur_state": "0",
	})
	var lines := FrameSystemStats.limits(base)
	var text := "\n".join(lines)
	assert(lines[0] == "limits the system sets, from 4 sensors (1 of them without one):", lines[0])
	assert(text.contains("  passive 95 C, critical 115 C: gpuss-0, gpuss-1"), text)
	assert(text.contains("  hot 110 C: cpu-0-0"), text)
	assert(not text.contains("-273"), "a placeholder is not a limit")
	assert(text.contains("brakes the system has (2; how far each is applied right now): "), text)
	assert(text.contains("thermal-devfreq-0 2 of 6") and text.contains("fan 0 of 5"), text)
	# Many sensors with one set of limits: the names are cut short.
	var many := {}
	for i in 9:
		many["thermal_zone%d/type" % i] = "cpu-%d" % i
		many["thermal_zone%d/trip_point_0_temp" % i] = "90000"
		many["thermal_zone%d/trip_point_0_type" % i] = "passive"
	var base2 := OS.get_user_data_dir().path_join("frame_9b_sys2")
	_write(base2, many)
	var cut := "\n".join(FrameSystemStats.limits(base2))
	assert(cut.contains("and 3 more"), cut)
	assert(cut.contains("brakes the system has: none listed"), cut)
	# Nothing there (another machine): one line saying so, no error.
	var none := FrameSystemStats.limits(base.path_join("missing"))
	assert(none.size() == 1 and none[0].begins_with("limits: none readable"), str(none))
	# main.gd asks for it once, off the main thread, and logs it as [HEAT].
	var main_src := FileAccess.get_file_as_string("res://main.gd")
	assert(main_src.contains("FrameSystemStats.limits(thermal_root)") and main_src.contains("WorkerThreadPool.add_task"))
	assert(main_src.contains('_log("[HEAT] %s" % line)'))
	# The package's own README names the two PC extras (they came after 9a).
	var readme := FileAccess.get_file_as_string("res://steam-frame/package/README.txt")
	assert(readme.contains("VB-CABLE") and readme.contains("ViGEmBus"), "package README: the two PC extras")
	OS.move_to_trash(base)
	OS.move_to_trash(base2)
	print("All frame 9b tests passed")
	quit()
