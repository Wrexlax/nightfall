extends SceneTree
## Notices when SteamVR has no layer picture left. FakeVR stands in for
## SteamVR: it takes only `cap` pictures and refuses the rest every frame, as
## the engine reports it.

class Main extends Node3D:
	var device_is_steam_frame := true
	var settings := AppSettings.new()
	var screens: Array = []
	var primary_screen: VRScreen
	var xr_origin := Node3D.new()
	var xr_camera := Camera3D.new()
	var layer_census: LayerCensus
	var lines: Array = []
	func _log(line: String) -> void: lines.append(line)
	func said(part: String) -> int:
		return lines.filter(func(l): return l.contains(part)).size()

class Screen extends VRScreen:
	func _ready() -> void: pass

var main: Main
var comp: CompositionLayerManager
var census: LayerCensus
var bar: OpenXRCompositionLayer
var bar_vp: SubViewport
var controllers: Array = []
var fillers: Array = []
var cap := 99
var granted := {}
var bar_wanted := true
var seen_refusals := 0

func layer(name: String) -> OpenXRCompositionLayer:
	var l := OpenXRCompositionLayerQuad.new()
	l.name = name
	var vp := SubViewport.new()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	main.add_child(vp)
	main.xr_origin.add_child(l)
	l.set_layer_viewport(vp)
	return l

func _initialize() -> void:
	run()
	await create_timer(60.0).timeout # a failed assert ends run() without quitting
	quit(1)

## One frame: the bar and the controllers do what the app's do, then SteamVR.
func frame() -> void:
	await process_frame
	for id in granted.keys():
		var l = instance_from_id(id)
		if l == null or l.layer_viewport == null:
			granted.erase(id)
	var room := census.has_room_for(bar)
	if bar.layer_viewport == null:
		bar.set_layer_viewport(bar_vp)
	bar.visible = bar_wanted and room
	if census.refusals != seen_refusals:
		seen_refusals = census.refusals
		for c in controllers:
			c.set_layer_viewport(null)
			c.visible = false
	for l in main.xr_origin.find_children("*", "OpenXRCompositionLayer", true, false):
		if l.is_visible_in_tree() and l.layer_viewport != null and not granted.has(l.get_instance_id()):
			if granted.size() < cap:
				granted[l.get_instance_id()] = true
			else:
				census._refusal_logger.count += 1

func has(l) -> bool:
	return l.is_visible_in_tree() and granted.has(l.get_instance_id())

## Frames for this long; gives back how long the notice could be seen.
func wait(s: float) -> float:
	var seen := 0.0
	var t := 0.0
	while t < s:
		await frame()
		var d: float = main.get_process_delta_time()
		t += d
		if has(comp.notice_layer) or comp._notice_way in ["screen", "scene"]:
			seen += d
	return seen

func start(n_fillers: int, with_controllers: bool, capacity: int) -> void:
	for l in fillers:
		l.free()
	fillers.clear()
	for i in n_fillers:
		fillers.append(layer("Filler%d" % i))
	for c in controllers:
		c.free()
	controllers.clear()
	for side in ["Left", "Right"] if with_controllers else []:
		controllers.append(layer("ControllerLayer" + side))
	census.give_picture_up(comp.notice_layer) # as ten seconds after the last one
	cap = 99
	census.effective_limit = LayerCensus.LIMIT
	census._limit_learned_at = -1
	await wait(0.1)
	cap = capacity
	main.lines.clear()

func rects(s: VRScreen) -> Array:
	return [s.comp_bezel_rect, s.comp_bezel_rect_left, s.comp_bezel_rect_right].map(func(b):
		var r = b.get_node_or_null("NoticeOverlay")
		return r != null and r.visible)

func run() -> void:
	Engine.max_fps = 90
	main = Main.new()
	root.add_child(main)
	await process_frame
	main.add_child(main.xr_origin)
	main.xr_origin.add_child(main.xr_camera)
	var s := Screen.new()
	s.monitor_id = "main"
	s.curvature = 0
	for n in ["ScreenGrabBar"]:
		var part := MeshInstance3D.new()
		part.name = n
		s.add_child(part)
		part.owner = s
		part.unique_name_in_owner = true
	main.add_child(s)
	s.global_position = Vector3(0, 0, -2)
	main.primary_screen = s
	main.screens = [s]
	comp = CompositionLayerManager.new(main)
	census = LayerCensus.new()
	census.root = main
	census.log_to = main._log
	main.add_child(census)
	main.layer_census = census
	for eye in ["", "_left", "_right"]:
		var l := layer("CompCylinder" + eye)
		var vp: SubViewport = l.layer_viewport
		vp.size = Vector2i(1920, 1080)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var bezel := ColorRect.new()
		vp.add_child(bezel)
		s.set("comp_cylinder" + eye, l)
		s.set("comp_viewport" + eye, vp)
		s.set("comp_bezel_rect" + eye, bezel)
		l.visible = eye == ""
	bar = layer("CompScreenControlsLayer_main")
	bar_vp = bar.layer_viewport
	comp._setup_notice()
	assert(comp.notice_layer != null and comp.notice_rects.is_empty())

	# Room enough: on its layer, for its time, nobody gives way, nothing logged.
	await start(4, true, 13)
	comp.show_notice("one", 1.0)
	var seen: float = await wait(1.5)
	assert(absf(seen - 1.0) < 0.1, "seen for its time, not longer: %.2f" % seen)
	assert(has(bar) and main.said("[NOTICE]") == 0)

	# All of the 13 it counts on held: the grab bar gives way before SteamVR refuses anything.
	await start(9, true, 13) # 9 + screen + bar + 2 controllers
	assert(census.held_count() == 13, str(census.held_count()))
	comp.show_notice("two", 0.6)
	await wait(0.3)
	assert(has(comp.notice_layer) and not bar.visible and has(controllers[0]) and has(controllers[1]), "%s %s %s %s" % [has(comp.notice_layer), bar.visible, granted.size(), main.lines])
	assert(main.said("the grab bar gave its picture up") == 1 and main.said("refused") == 0, str(main.lines))
	await wait(0.6)
	assert(not comp.notice_layer.visible and has(bar), "the grab bar is back on its layer")

	# SteamVR refuses sooner than counted on: only the grab bar gives way.
	await start(7, true, 11)
	comp.show_notice("three", 1.0)
	seen = await wait(0.6)
	assert(has(comp.notice_layer) and not bar.visible and has(controllers[0]) and has(controllers[1]), str(main.lines))
	assert(main.said("SteamVR refused a layer picture with 12 held while a notice came up: the grab bar") == 1 and main.said("on its layer") == 1, str(main.lines))
	seen += await wait(0.9)
	assert(seen > 0.95 and seen < 1.4, "its full time once seen: %.2f" % seen)
	assert(has(bar) and has(controllers[0]))

	# No grab bar layer up, a closed menu holding a picture: that one gives way.
	bar_wanted = false
	await start(7, true, 11)
	bar.set_layer_viewport(null)
	var menu := layer("CompUILayer")
	await wait(0.1)
	menu.visible = false
	comp.show_notice("four", 0.5)
	await wait(0.3)
	assert(has(comp.notice_layer) and has(controllers[0]) and menu.layer_viewport == null and main.said("a hidden layer gave") == 1, str(main.lines))
	await wait(0.4)
	menu.visible = true
	await wait(0.1)
	assert(has(menu), "the menu opens as before")
	menu.free()

	# Nothing but the controllers to give way: they do, as for any refusal.
	await start(8, true, 11)
	comp.show_notice("five", 0.5)
	await wait(0.4)
	assert(has(comp.notice_layer) and not controllers[0].visible, str(main.lines))
	await wait(0.6)

	# Refused all the same: on the streamed screen, one picture or one for each eye.
	await start(10, false, 11)
	comp.show_notice("six", 1.0)
	seen = await wait(0.8)
	assert(comp._notice_way == "screen" and rects(s) == [true, false, false], str(main.lines))
	assert(comp._notice_copy_label.text == "six" and not comp._notice_quad.visible and not comp.notice_layer.visible)
	assert(main.said("no layer to be had: drawn on the streamed screen (main)") == 1)
	s.comp_cylinder.visible = false # 3D is turned on meanwhile
	s.comp_cylinder_left.visible = true
	s.comp_cylinder_right.visible = true
	fillers[0].free()
	fillers.remove_at(0)
	seen += await wait(0.1)
	assert(rects(s) == [false, true, true], str(rects(s), comp._notice_way, main.lines))
	var l_rect: TextureRect = s.comp_bezel_rect_left.get_node("NoticeOverlay")
	var r_rect: TextureRect = s.comp_bezel_rect_right.get_node("NoticeOverlay")
	assert(l_rect.position == r_rect.position and l_rect.size.is_equal_approx(Vector2(960, 192)) and l_rect.position.is_equal_approx(Vector2(480, 64.8)), str(l_rect.get_rect(), r_rect.get_rect()))
	comp.show_notice("seven", 0.3) # another one: the same way
	assert(comp._notice_copy_label.text == "seven" and comp._notice_way == "screen")
	await wait(0.4)
	assert(not comp._notice_up and rects(s) == [false, false, false])
	assert(comp._notice_copy.render_target_update_mode == SubViewport.UPDATE_DISABLED)
	s.comp_cylinder.visible = true
	s.comp_cylinder_left.visible = false
	s.comp_cylinder_right.visible = false

	# No screen's layer in view: in the 3D scene, where the notice would have been.
	main.xr_camera.rotation.y = PI
	await start(10, false, 11)
	comp.show_notice("eight", 0.5)
	await wait(0.7)
	assert(comp._notice_way == "scene" and comp._notice_quad.visible and rects(s) == [false, false, false], str(main.lines))
	assert(comp._notice_quad.global_transform.is_equal_approx(comp.notice_layer.global_transform) and comp._notice_quad.global_position.z > 1.0)
	comp.show_notice("")
	assert(not comp._notice_up and not comp._notice_quad.visible)
	main.xr_camera.rotation.y = 0.0
	s.comp_cylinder.visible = false # no stream
	await start(11, false, 11)
	comp.show_notice("nine", 0.5)
	await wait(0.7)
	assert(comp._notice_way == "scene")
	await wait(0.5)
	assert(not comp._notice_up)
	s.comp_cylinder.visible = true

	# It is asked for again next time: room now, so on its layer.
	await start(3, false, 13)
	comp.show_notice("ten", 0.5)
	await wait(0.3)
	assert(has(comp.notice_layer) and comp._notice_way == "layer")
	await wait(0.4)

	# The test file's steps, with room to spare.
	bar_wanted = true
	for step in [1, 2, 3]:
		await start(3, true, 13)
		census.test_step = step
		comp.show_notice("test", 1.0)
		await wait(0.9)
		assert(not bar.visible, "step %d %s %s" % [step, comp._notice_left, main.lines])
		assert(controllers[0].visible == (step == 1), "step %d %s %s" % [step, comp._notice_left, main.lines])
		assert(comp._notice_way == ("screen" if step == 3 else "layer"), "step %d: %s" % [step, main.lines])
		await wait(1.0)
		assert(not comp._notice_up and bar.visible, "step %d %s %s" % [step, comp._notice_left, main.lines])
	print("All notice_layers tests passed")
	quit()
