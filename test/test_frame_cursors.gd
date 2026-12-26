extends SceneTree

class Held extends Node:
	var was_clicking := false
	var was_right_clicking := false

# The VR cursor's shapes: KDE's Breeze cursors, redrawn.
func _init():
	for name in PcCursorShapes.HOT_SPOTS:
		var picture := PcCursorShapes.texture(name).get_image()
		assert(picture.get_size() == Vector2i(176 if name == "arrow" else 256, 256) and picture.has_mipmaps(), name)
		assert(FileAccess.get_file_as_string("res://steam-frame/cursors-breeze/%s.svg" % name).contains("<svg"), "its drawing is in the source")
		# Only a white fill, a black outline and what is between: no colour of
		# the original is left, and the outline goes all the way round
		# (but for the hole in the middle of the cross).
		var rim := 0
		for y in 256:
			for x in picture.get_width():
				var c := picture.get_pixel(x, y)
				assert(c.r == c.g and c.g == c.b, name)
				if name != "cross" and c.a > 0.1 and c.a < 0.6 and c.r > 0.3:
					rim += 1
		assert(rim == 0, "%s: %d pixels of its rim aren't outline" % [name, rim])
	# The tip of the arrow, the busy arrow and the finger is on the picture.
	for name in ["arrow", "busy", "link", "copy", "alias", "help", "up", "pen", "grab", "grabbing"]:
		var picture := PcCursorShapes.texture(name).get_image()
		var hot := PcCursorShapes.hot_spot(name)
		assert(picture.get_pixelv(Vector2i(hot * Vector2(picture.get_size()))).a > 0.9, name)
	# No shape touches its picture's edge, where the headset can't smooth it.
	for name in PcCursorShapes.HOT_SPOTS:
		var used := PcCursorShapes.texture(name).get_image().get_used_rect()
		var size := PcCursorShapes.texture(name).get_size()
		assert(used.position.x >= 6 and used.position.y >= 6 and size.x - used.end.x >= 6 and size.y - used.end.y >= 6, "%s %s" % [name, used])
	assert(is_equal_approx(PcCursorShapes.hot_spot_in_square("arrow").x, 0.1131 * 44.0 / 64.0))
	assert(PcCursorShapes.hot_spot_in_square("link") == PcCursorShapes.hot_spot("link"))
	# A cursor Meteor can't tell keeps the shape while a button is held, no longer.
	assert(PcCursorShapes.after("link", "other", true) == "link" and PcCursorShapes.after("link", "other", false) == "other")
	# ... and stays apart from the arrow until it is drawn, as the arrow.
	assert(PcCursorShapes.after("other", "arrow", false) == "arrow" and PcCursorShapes.drawn("other") == "arrow" and not PcCursorShapes.HOT_SPOTS.has("other"))
	var watch := PcCursorWatch.new()
	watch.main = Held.new()
	watch.shape = "link"
	watch._heard = "other"
	watch._check_wait = 99.0
	watch.main.was_clicking = true
	watch._process(0.0)
	assert(watch.shape == "link")
	watch.main.was_clicking = false
	watch._process(0.0)
	assert(watch.shape == "other", "let go: the cursor Meteor can't tell, not the arrow")
	watch.main.free()
	watch.free()
	var layers := FileAccess.get_file_as_string("res://src/composition_pointer_layers.gd")
	assert(layers.count("PcCursorShapes.drawn(") == 2, "both ways of drawing the cursor turn its name into a picture's")
	assert(FileAccess.get_file_as_string("res://main.gd").contains("composition_pointers.screen_shape = _pc_cursor_watch.shape \\"))
	# A controller put to sleep: the faint cursor starts from the arrow, not the last shape.
	var code := FileAccess.get_file_as_string("res://main.gd")
	var asleep := code.substr(code.find("		var dimmed: bool = settings.put_down_pointer") - 400, 400)
	assert(asleep.contains("handle_shape = PcCursorShapes.ARROW") and asleep.contains("screen_shape = PcCursorShapes.ARROW") and asleep.contains("handle_flat = false"))
	# ... but over a corner or the grab bar the faint cursor has that one's shape, worked out before it is drawn; it takes hold of nothing.
	var faint := code.get_slice("func _update_cursor_layer():", 1).get_slice("	var on_screen = false", 0)
	var worked := faint.find("PcCursorShapes.for_handles(target[\"role\"], int(target[\"corner_idx\"]), -1, false)")
	assert(worked > 0 and faint.find("inside, screen_cursor_mode(s)") > worked, "the shape comes before the drawing")
	for i in 4:
		assert(PcCursorShapes.for_handles(&"corner", i, -1, false) == ("resize-nwse" if i in [0, 3] else "resize-nesw"))
	assert(PcCursorShapes.for_handles(&"grab_bar", -1, -1, false) == "move" and PcCursorShapes.for_handles(&"screen", -1, -1, false) == "arrow")
	for word in ["send_mouse", "grabbed_", "was_clicking"]:
		assert(not faint.contains(word), "the faint cursor only draws: " + word)
	assert(PcCursorShapes.after("grab", "grabbing", true) == "grabbing" and PcCursorShapes.after("link", "arrow", true) == "arrow")
	assert(PcCursorShapes.after("link", "a-newer-name", true) == "arrow" and PcCursorShapes.HOT_SPOTS.size() == 26)
	# What turns: only Wait and Busy, and nothing is left turning after them.
	var item := TextureRect.new()
	for name in PcCursorShapes.HOT_SPOTS:
		PcCursorShapes.paint(item, Color.WHITE, name)
		var spinner: Vector3 = (item.material as ShaderMaterial).get_shader_parameter("spinner")
		assert((spinner.z > 0.0) == (name in ["wait", "busy"]), name)
	item.free()
	# Smoothing: none for a cursor shown large, more the smaller it is shown.
	assert(PcCursorShapes.soften_for(4.0) == 0.0)
	assert(PcCursorShapes.soften_for(0.6) > PcCursorShapes.soften_for(1.2) and PcCursorShapes.soften_for(1.2) > 0.0)
	assert(PcCursorShapes.soften_for(0.0) <= 3.0)
	var credit := "\n".join(Licences.lines(Licences.names(true).find("Breeze cursors (KDE)"), true))
	assert(credit.contains("Ken Vermette") and credit.contains("GNU LESSER GENERAL PUBLIC LICENSE"))
	print("frame cursors passed")
	quit()
