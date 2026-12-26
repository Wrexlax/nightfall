extends SceneTree
## Writes NAME.astc.bin beside NAME.webp.bin for each file given after
## "--": ASTC 4x4 with mipmaps, which the graphics chip reads compressed (see
## NightSky.read_gpu_ready). Run with the Godot editor binary (the export
## templates can't compress): godot --headless --script tools/sky_trial/gpu_pictures.gd -- a.webp.bin ...
func _init() -> void:
	for file in OS.get_cmdline_user_args():
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(file)) != OK:
			printerr("can't read ", file)
			continue
		img.generate_mipmaps()
		if img.compress(Image.COMPRESS_ASTC, Image.COMPRESS_SOURCE_SRGB, Image.ASTC_FORMAT_4x4) != OK:
			printerr("can't compress ", file)
			continue
		var out := FileAccess.open(file.trim_suffix(".webp.bin") + ".astc.bin", FileAccess.WRITE)
		out.store_buffer("NFA1".to_ascii_buffer())
		out.store_32(img.get_width())
		out.store_32(img.get_height())
		out.store_32(img.get_format())
		out.store_buffer(img.get_data())
		out.close()
		print(file, " -> ASTC 4x4, ", img.get_data().size(), " bytes")
	quit()
