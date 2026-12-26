extends SceneTree
## Colors: Hue (Default, Gray, the hues), Shade (black, the full colour, white),
## older saved colours, the cursor's white outline and the controllers' shine.

const PRESETS := [Color(1.0, 1.0, 1.0), Color(1.0, 0.12, 0.08), Color(1.0, 0.72, 0.45), Color(1.0, 0.85, 0.15), Color(0.20, 1.0, 0.25), Color(0.15, 0.45, 1.0)]
const KINDS := ["cursor", "beam", "controller", "glow"]

func _init() -> void:
	_sliders()
	_saved()
	_outline()
	_controllers()
	print("Colors tests passed")
	quit()

func _sliders() -> void:
	var c := SettingsController
	assert(c.hue_from_slider(0) == c.HUE_DEFAULT and c.hue_from_slider(6) == c.HUE_GRAY and c.hue_from_slider(10) == 0 and c.hue_from_slider(100) == 99)
	for v in range(0, 101):
		var h := c.hue_from_slider(v)
		assert(c.hue_from_slider(c.hue_to_slider(h)) == h, "hue stays put at %d" % v)
		assert(v < 10 or c.hue_to_slider(h) == v)
	assert(c.hue_to_slider(100) == 10, "an older 360 degrees is red")
	for step in 41:
		var v := roundi(step * 2.5)
		assert(c.tone_from_slider(v) == step * 5 and c.tone_to_slider(step * 5) == v)
	assert(c.tone_from_slider(MenuSchema.SHADE_DETENT) == 100)
	# Black, the full colour, white; brown and navy; gray's whole range.
	assert(c.color_at(60, 0).is_equal_approx(Color.BLACK) and c.color_at(0, 100).is_equal_approx(Color.RED) and c.color_at(60, 200).is_equal_approx(Color.WHITE))
	assert(c.color_at(67, 50).b > 0.49 and c.color_at(67, 50).r < 0.05, "navy")
	assert(c.color_at(c.HUE_GRAY, 0).is_equal_approx(Color.BLACK) and c.color_at(c.HUE_GRAY, 100).is_equal_approx(Color(0.5, 0.5, 0.5)) and c.color_at(c.HUE_GRAY, 200).is_equal_approx(Color.WHITE))
	assert(c.color_at(c.HUE_DEFAULT, 30).is_equal_approx(Color.WHITE))

## Every colour an older build could save looks the same, and stays so.
func _saved() -> void:
	for kind in KINDS:
		for h in range(0, 101, 4):
			for sh in range(0, 101):
				var cfg := ConfigFile.new()
				cfg.set_value("colors", kind + "_hue", h)
				cfg.set_value("colors", kind + "_shade", sh)
				var s := AppSettings.new()
				SettingsPersistence.read_app(cfg, s, true, [0])
				var was := Color.from_hsv(h / 100.0, sh / 100.0, 1.0)
				assert(SettingsController.color_from(s, PRESETS, kind).is_equal_approx(was), "%s %d %d" % [kind, h, sh])
				assert((s.get(kind + "_hue") == (SettingsController.HUE_GRAY if kind == "glow" else SettingsController.HUE_DEFAULT)) == (sh == 0))
	# Never moved sliders: the presets, White being Default.
	var fresh := AppSettings.new()
	for i in PRESETS.size():
		fresh.cursor_color = i
		var p: Color = PRESETS[i]
		var was := Color.from_hsv(float(roundi(p.h * 100.0) % 100) / 100.0, roundi(p.s * 100.0) / 100.0, 1.0)
		assert(SettingsController.color_from(fresh, PRESETS, "cursor").is_equal_approx(was))
	fresh.cursor_color = 0
	assert(SettingsController.color_pick(fresh, PRESETS, "cursor").x == SettingsController.HUE_DEFAULT)
	assert(SettingsController.color_pick(fresh, PRESETS, "controller").x == SettingsController.HUE_DEFAULT)
	# New ones survive a restart.
	for pick in [Vector2i(-2, 100), Vector2i(-3, 0), Vector2i(67, 45), Vector2i(3, 155), Vector2i(0, 0)]:
		var s := AppSettings.new()
		s.beam_hue = pick.x
		s.beam_tone = pick.y
		var cfg := ConfigFile.new()
		SettingsPersistence.write_app(cfg, s)
		var back := AppSettings.new()
		SettingsPersistence.read_app(cfg, back, true, [0])
		assert(back.beam_hue == pick.x and back.beam_tone == pick.y)

func _outline() -> void:
	# No colour at Shade's middle or above has a white outline.
	for h in 100:
		assert(not PcCursorShapes.is_dark(SettingsController.color_at(h, 100)))
		assert(PcCursorShapes.is_dark(SettingsController.color_at(h, 0)))
	assert(PcCursorShapes.is_dark(SettingsController.color_at(67, 50)), "navy")
	var layers := CompositionPointerLayers.new()
	var arrow := TextureRect.new()
	arrow.texture = PcCursorShapes.texture(PcCursorShapes.ARROW)
	layers._pointer_rect = arrow
	var blue := Color(0.15, 0.45, 1.0)
	layers.set_tint(blue)
	var m := arrow.material as ShaderMaterial
	assert(m and m.get_shader_parameter("fill").is_equal_approx(Vector3(0.15, 0.45, 1.0)) and m.get_shader_parameter("edge") == Vector3.ZERO, "black outline")
	layers.set_tint(Color.BLACK)
	assert(m and arrow.modulate == Color.WHITE and m.get_shader_parameter("fill") == Vector3.ZERO and m.get_shader_parameter("edge") == Vector3.ONE)
	layers.set_dimmed(true)
	assert(is_equal_approx(m.get_shader_parameter("alpha_mult"), 0.3))
	layers.set_dimmed(false)
	assert(is_equal_approx(m.get_shader_parameter("alpha_mult"), 1.0))
	# The 3D scene's cursor changes material and gets its own back.
	var cursor := MeshInstance3D.new()
	var own := StandardMaterial3D.new()
	own.render_priority = 127
	cursor.material_override = own
	PcCursorShapes.paint_scene(cursor)
	assert(cursor.material_override is ShaderMaterial and cursor.material_override.render_priority == 127)
	layers.set_tint(Color.WHITE)
	PcCursorShapes.paint_scene(cursor)
	assert(cursor.material_override == own and own.albedo_color == Color.WHITE and m.get_shader_parameter("fill") == Vector3.ONE and m.get_shader_parameter("edge") == Vector3.ZERO)
	cursor.free()
	arrow.free()

func _controllers() -> void:
	# Shade 20% gives the light a full colour had at 10% of the old lamp.
	var lin := SettingsController.color_at(0, SettingsController.tone_from_slider(20)).srgb_to_linear()
	assert(absf(lin.r * ControllerLayers.LAMP_LIGHT - 0.1) < 0.002)
	assert(is_equal_approx(ControllerLayers.shine_share(Color.WHITE), 1.0) and is_equal_approx(ControllerLayers.shine_share(Color(1, 0, 0)), 1.0))
	assert(absf(ControllerLayers.shine_share(Color(0.4, 0, 0)) * ControllerLayers.LAMP_LIGHT - 0.1) < 0.002)
	assert(is_equal_approx(ControllerLayers.shine_share(Color.BLACK) * ControllerLayers.LAMP_LIGHT, 0.1))
	var layers := ControllerLayers.new()
	layers.model_finish = 1
	layers.model_color = Color(0.4, 0.0, 0.0)
	var m := layers._colored(StandardMaterial3D.new(), StandardMaterial3D.new()) as ShaderMaterial
	assert(is_equal_approx(m.get_shader_parameter("spec_own"), 0.5) and absf(pow(m.get_shader_parameter("spec") / 0.5, 2.0) - 0.133) < 0.002)
	layers.free()
