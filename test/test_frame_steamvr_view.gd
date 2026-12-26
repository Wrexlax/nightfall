extends SceneTree
## Background "SteamVR": what is asked of the helper, and when Nightfall's own
## controllers hide.

func _init() -> void:
	var dir := OS.get_user_data_dir().path_join("steamvr_view_test")
	DirAccess.make_dir_recursive_absolute(dir.path_join("logs"))
	var want := dir.path_join(FrameSteamVRView.WANT_FILE)
	var state := dir.path_join(FrameSteamVRView.STATE_FILE)
	for p in [want, state]:
		DirAccess.remove_absolute(p)

	assert(FrameSteamVRView.can_show(true, false, false, false, false))
	for i in 5:
		var a := [true, false, false, false, false]
		a[i] = not a[i]
		assert(not FrameSteamVRView.can_show(a[0], a[1], a[2], a[3], a[4]), "case %d" % i)

	var v := FrameSteamVRView.new(dir)
	# Never chosen: nothing is written, and an old "on" is not believed.
	_store(state, "on")
	for i in 5:
		assert(not v.tick(0.1, false) and not v.showing)
	assert(not FileAccess.file_exists(want), "nothing asked for while it isn't chosen")
	# Chosen: asked for at once; controllers hide only when the helper says on.
	_store(state, "off")
	assert(not v.tick(0.1, true) and _text(want) == "on" and not v.showing)
	_store(state, "on")
	assert(v.tick(0.1, true) and v.showing)
	assert(not v.tick(0.1, true) and v.showing)
	# No longer chosen: asked off; back when the helper says off.
	assert(not v.tick(0.1, false) and _text(want) == "off" and v.showing)
	_store(state, "off")
	assert(v.tick(0.1, false) and not v.showing)
	# A helper that never says off doesn't keep the controllers away.
	_store(state, "on")
	v.tick(0.1, true)
	assert(v.showing)
	for i in 25:
		v.tick(0.1, false)
	assert(not v.showing)
	# A helper that never answers: said once, controllers stay.
	_store(state, "off")
	var said := 0
	for i in 200:
		v.tick(0.1, true)
		said += int(v.gave_up)
	assert(said == 1 and not v.showing)

	var main_gd := load("res://main.gd")
	assert(main_gd.FRAME_BACKGROUND_ORDER.has(main_gd.STEAMVR_MODE) and SettingsPersistence.FRAME_BACKGROUNDS_OFFERED.has(main_gd.STEAMVR_MODE))
	var text := FileAccess.get_file_as_string("res://main.gd")
	assert(text.contains('"Artemis Bright", "SteamVR"]'), "its name sits at its number")
	assert(text.contains("and not (steamvr_view != null and steamvr_view.showing)"), "the controllers hide with it")
	for p in [want, state]:
		DirAccess.remove_absolute(p)
	print("SteamVR surroundings tests passed")
	quit()

func _store(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line(text)

func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path).strip_edges()
