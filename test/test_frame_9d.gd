extends SceneTree

# Steam Frame 9d: the installer's last window restarts Steam (not the headset),
# the lone gamepad icon of a locked screen waits for the pointer to rest, the
# heat reading includes the processor's core sensors, and the SteamOS log
# script can record the volume buttons.

func _zone(root: String, n: int, type: String, milli: int) -> void:
	var dir := "%s/thermal_zone%d" % [root, n]
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir + "/type", FileAccess.WRITE).store_string(type)
	FileAccess.open(dir + "/temp", FileAccess.WRITE).store_string(str(milli))

func _init() -> void:
	# --- The last window: no "Close desktop" (it once closed the SteamOS desktop or restarted Steam)
	var sh := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(not sh.contains('--yes-label "Close desktop"') and not sh.contains('--ok-label="Close desktop"') and not sh.contains("close_desktop"))
	assert(not sh.contains("org.kde.Shutdown") and not sh.contains("restart steam.service") and not sh.contains("pkill -TERM -u \"$(id -u)\" -x kwin_wayland"), "the installer never ends the desktop or Steam")
	assert(sh.contains('--default done --menu "$(kd_text "$text")"') and sh.contains('items+=(speech "Speech models")'), "a list with Done and the questions")
	assert(not sh.contains("systemctl reboot") and not sh.contains("restart_headset"), "no headset restart from the installer")
	var txt := FileAccess.get_file_as_string("res://steam-frame/package/README.txt")
	assert(not txt.contains("Restart now"))

	# --- The gamepad icon waits for the pointer to rest --------------------
	var owner := Node3D.new()
	var bar := ScreenShortcutBar.new(owner)
	var scr := VRScreen.new()  # not in the tree, as in the 5t test
	var frame := 1.0 / 90.0
	# A pass: pointed at for a fifth of a second, then away.
	for i in 18:
		bar.reveal_controls(scr)
		bar.begin_pointer_frame(frame)
	assert(not bar.locked_pad_shown, "a pass across the screen does not show it")
	bar.begin_pointer_frame(frame)  # a frame without the pointer starts the count again
	for i in 18:
		bar.reveal_controls(scr)
		bar.begin_pointer_frame(frame)
	assert(not bar.locked_pad_shown, "two short passes do not add up")
	# Resting on it.
	for i in 20:
		bar.reveal_controls(scr)
		bar.begin_pointer_frame(frame)
	assert(bar.locked_pad_shown, "resting for 0.35 s shows it")
	# It stays while the controls stay revealed, and goes when they do.
	bar.begin_pointer_frame(frame)
	assert(bar.locked_pad_shown)
	bar.begin_pointer_frame(ScreenShortcutBar.HIDE_DELAY_SECONDS + 1.0)
	assert(not bar.locked_pad_shown, "gone with the controls")
	scr.free()
	owner.free()

	# --- Processor core sensors -------------------------------------------
	var root := OS.get_user_data_dir().path_join("thermal9d")
	var n := 0
	for i in 5:
		_zone(root, n, "gpuss-%d" % i, 60000); n += 1
	for i in 4:
		_zone(root, n, "cpu-0-%d-0" % i, 70000 + i * 1000); n += 1
	var stats := FrameSystemStats.new()
	stats.thermal_root = root
	stats.devfreq_root = root.path_join("none")
	var line := stats.setup()
	assert(line.contains("every 5 s also 3 processor sensors"), line)
	var parts116 := stats.sample()
	assert(parts116.contains("hottest 73 C (cpu-0-3-0)"), "a core hotter than the six is reported")
	assert(parts116.contains("graphics chip 60 C, processor 73 C,"), "each part on its own: " + parts116)
	# Between the five-second reads the last core reading stands.
	_zone(root, 8, "cpu-0-3-0", 90000)
	for i in 4:
		assert(stats.sample().contains("hottest 73 C"))
	assert(stats.sample().contains("hottest 90 C (cpu-0-3-0)"))
	# A graphics sensor that is hotter still wins.
	_zone(root, 0, "gpuss-0", 95000)
	assert(stats.sample().contains("hottest 95 C (gpuss-0)"))

	# --- Both stick clicks: a press turns a game mode on, a hold leaves it ---
	var mapper := ControllerMapper.new(null)
	assert(mapper._both_sticks_toggle(true, false, 0), "off: a press turns it on")
	assert(not mapper._both_sticks_toggle(true, true, 500), "still held: nothing more, whatever the mode now")
	assert(not mapper._both_sticks_toggle(true, true, 5000))
	assert(not mapper._both_sticks_toggle(false, true, 5100))
	assert(not mapper._both_sticks_toggle(true, true, 6000), "on: a press of both (L3 and R3 in a game) does not leave")
	assert(not mapper._both_sticks_toggle(true, true, 7400))
	assert(not mapper._both_sticks_toggle(false, true, 7450), "let go before the time: nothing")
	assert(not mapper._both_sticks_toggle(true, true, 8000))
	assert(mapper._both_sticks_toggle(true, true, 8000 + ControllerMapper.LEAVE_HOLD_MS), "held: leaves")
	assert(not mapper._both_sticks_toggle(true, false, 12000), "once per hold, and not back on while still held")

	# --- The volume test in the log script ---------------------------------
	var col := FileAccess.get_file_as_string("res://steam-frame/package/collect-steamos-logs.sh")
	assert(col.contains('if [ "$1" = "--volume-test" ]; then'))
	assert(col.contains('KEYS = {113: "mute", 114: "volume down", 115: "volume up"}'))
	assert(col.contains("if kind == 1 and code in KEYS"), "only the three volume keys are written down")
	print("All frame 9d tests passed")
	quit()
