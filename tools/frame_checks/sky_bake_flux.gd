extends SceneTree
## How much of each star's light the Artemis layer bake keeps: one-pixel stars
## near the horizon in an 8K test picture, baked by SkyLayers' cylinder shader
## (blending in linear light) and by the same shader blending the stored
## values directly. Each star's light is summed round where it lands and set
## against the light it had. Needs a renderer: run under xvfb with
## --rendering-driver opengl3 (the blending is done in the shader, so any
## renderer gives the same numbers).
const W := 8192
const H := 4096

func _initialize() -> void:
	_run.call_deferred()

static func lin(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)

func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	img.fill(Color(0, 0, 0))
	var levels := [255, 160, 90]
	var stars := []
	for i in 600:
		var col := rng.randi_range(0, W - 1)
		var row := int((90.0 - rng.randf_range(-2.0, 10.0)) / 180.0 * H)
		var v: int = levels[i % levels.size()]
		img.set_pixel(col, row, Color8(v, v, v))
		stars.append([col, row, v])
	var tex := ImageTexture.create_from_image(img)
	var new_shader: Shader = SkyLayers.cylinder_shader()
	var old_shader := Shader.new()
	old_shader.code = new_shader.code.replace("vec3 col = texture_linear(sky, uv, true);", "vec3 col = textureLod(sky, uv, 0.0).rgb;")
	if old_shader.code == new_shader.code:
		print("FAIL: the shader has no texture_linear read to compare")
		quit(1)
		return
	var size: Vector2i = SkyLayers.CYL_SIZE
	var height_r: float = SkyLayers.cylinder_height_r()
	var top := tan(deg_to_rad(SkyLayers.TOP_DEG))
	for which in ["stored values", "linear light"]:
		var vp := SubViewport.new()
		vp.size = size
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var rect := ColorRect.new()
		rect.size = Vector2(size)
		var mat := ShaderMaterial.new()
		mat.shader = new_shader if which == "linear light" else old_shader
		for u in ["sky", "band", "cap"]:
			mat.set_shader_parameter(u, tex)
		mat.set_shader_parameter("one_picture", true)
		rect.material = mat
		vp.add_child(rect)
		root.add_child(vp)
		for f in 5:
			await process_frame
		var out := vp.get_texture().get_image()
		out.convert(Image.FORMAT_RGBA8)
		var data := out.get_data()
		var by_level := {}
		for s in stars:
			var u := (float(s[0]) + 0.5) / W
			var e := 90.0 - (float(s[1]) + 0.5) / H * 180.0
			var phi := u * TAU
			var a := PI / 2.0 - phi
			if a < -1.5 * PI:
				a += TAU
			var x := (0.5 + (a + PI / 2.0) / SkyLayers.CYL_ANGLE) * size.x
			var y := (top - tan(deg_to_rad(e))) / height_r * size.y
			# Output pixels per source pixel (area): the same across; down, the cylinder's rows go by tan.
			var jac := (float(size.y) / height_r * PI / 180.0 / pow(cos(deg_to_rad(e)), 2.0)) / (float(H) / 180.0)
			var sum := 0.0
			for yy in range(int(y) - 3, int(y) + 4):
				for xx in range(int(x) - 3, int(x) + 4):
					if yy < 0 or yy >= size.y:
						continue
					var xw := (xx + size.x) % size.x
					sum += lin(data[(yy * size.x + xw) * 4] / 255.0)
			var kept := sum / (lin(s[2] / 255.0) * jac)
			if not by_level.has(s[2]):
				by_level[s[2]] = []
			by_level[s[2]].append(kept)
		for v in levels:
			var ks: Array = by_level[v]
			var mags := []
			for k in ks:
				mags.append(-2.5 * log(max(k, 1e-6)) / log(10.0))
			mags.sort()
			var mean := 0.0
			for m in mags:
				mean += m
			mean /= mags.size()
			var sd := 0.0
			for m in mags:
				sd += (m - mean) * (m - mean)
			sd = sqrt(sd / mags.size())
			print("FLUX %s, stars of %d: light lost %.3f mag on average, spread %.3f (5%%-95%%: %.3f to %.3f), %d stars" % [which, v, mean, sd, mags[int(mags.size() * 0.05)], mags[int(mags.size() * 0.95)], mags.size()])
		vp.queue_free()
		await process_frame
	print("FLUX done")
	quit()
