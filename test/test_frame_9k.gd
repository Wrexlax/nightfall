extends SceneTree

# Steam Frame 9k (a trial): the launcher starts Nightfall outside Steam's
# launch tree, and three of the original's EdgePad models are offered on the
# headset's processor beside the two ZipDepth ones.

func _init() -> void:
	var sh := FileAccess.get_file_as_string("res://steam-frame/package/nightfall.sh")
	assert(sh.contains("systemd-run --user --unit=\"$UNIT\" --collect --wait --quiet"))
	assert(sh.contains("launch-inside-steam"), "a way to switch it off")
	assert(sh.contains("if [ -e \"$MARK\" ]; then"), "falls back to running as before when the unit never ran")
	assert(sh.contains("rm -f \"$ENVF\"") and sh.contains("rm -f \"$NIGHTFALL_ENV_FILE\""), "the copy of the environment is not left behind")
	assert(sh.contains("echo \"[LAUNCH] $LAUNCH_NOTE\""))
	assert(sh.contains("tools/steam_frame/launch-from-steam.sh"), "says where the idea is from")

	var labels := SettingsController.FRAME_DEPTH_LABELS
	# Named by size (the chip is on its own button); saved choices keep their numbers.
	assert(labels.slice(0, 3) == ["Headset: Detail 512", "Headset: Light 256", "Headset: Detail 512"], "saved choices keep their numbers")
	assert(labels.slice(3, 6) == ["Headset: Detail 512", "Headset: Light 256", "Headset: Balanced 384"])
	assert(labels.slice(6) == ["Headset: Light 256", "Headset: Balanced 384", "Headset: Fine 672"])
	var engine := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/frame_depth_engine.cpp")
	var header := FileAccess.get_file_as_string("res://addons/nightfall-stream/src/video/frame_depth_engine.h")
	assert(header.contains("MODEL_COUNT = %d;" % labels.size()))
	var sums := FileAccess.get_file_as_string("res://steam-frame/depth-models.sha256")
	for file in ["zipdepth-wide-512x288-edgepad-gpu.tflite", "zipdepth-base-256-cpu.tflite", "zipdepth-base-384-cpu.tflite"]:
		assert(engine.contains("\"%s\"" % file) and sums.contains("  " + file), file)
	print("All frame 9k tests passed")
	quit()
