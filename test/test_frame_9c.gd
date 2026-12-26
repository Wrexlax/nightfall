extends SceneTree

# Steam Frame 9c: an update makes no contact with Steam (the volume-button
# runaway after installs), and the script that talks to Steam closes its
# connection with a close frame.

func _init() -> void:
	var sh := FileAccess.get_file_as_string("res://steam-frame/package/install.sh")
	assert(sh.contains('SKIP_STEAM=false'))
	# Known entry and unchanged artwork: Steam is left alone, unless --steam.
	assert(sh.contains('[ -f "$DEST/.steam_entry" ] || [ -f "$DEST/.art_set" ]'))
	assert(sh.contains('[ "$(cat "$DEST/.art_set" 2>/dev/null)" = "$ART_NOW" ]'))
	assert(sh.contains('[ "$a" = "--steam" ] && FORCE_STEAM=true'))
	# The skip comes before the one place the installer calls Steam for the entry.
	var skip := sh.find('if [ "$SKIP_STEAM" = true ]; then')
	var call := sh.find('APPID=$(python3 -I "$DEST/steam_cef.py"')
	assert(skip > 0 and call > skip, "the skip must come first")
	assert(sh.contains('echo "$APPID" > "$DEST/.steam_entry"'))
	# The last window follows what happened.
	assert(sh.contains("Nightfall is updated. Find") and not sh.contains("did not touch Steam"))
	var py := FileAccess.get_file_as_string("res://steam-frame/package/steam_cef.py")
	assert(py.contains("0x88") and py.contains('struct.pack(">H", 1000)'), "a close frame with status 1000")
	assert(py.contains("Changed in Nightfall for Steam Frame"), "the change is noted in the file")
	print("All frame 9c tests passed")
	quit()
