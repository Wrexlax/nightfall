class_name EyeResolution
extends Node
## Steam Frame, Screen Res (Advanced Settings > Screen): Full or Auto.
##
## Each screen's layer pictures are drawn at the stream's size, and SteamVR
## then scales them onto however many display pixels the screen covers. A
## screen that looks small or far away covers fewer pixels than a 1440p or
## 4K stream has, so Auto draws its pictures smaller, in a few fixed steps,
## saving the graphics chip work the headset couldn't show anyway. A screen
## that fills the view keeps the full size.
##
## From tB0nE's Nightfall: src/eye_resolution.gd by Takeya Saito (commit
## a68774a, "Screen Res"). Changed for the Frame: the display pixels come from
## the Frame's panels (2160 x 2160 per eye) instead of the app's eye buffer
## size, the field of view is the Frame's own as a fixed number, and there is
## one Auto strength.
##
## Resizing a picture that backs a layer replaces the layer's swapchain
## (composition_layer_manager.gd's _update_bezel_for() records a crash from
## that on Android, and a resize can show the background for a moment). So
## sizes move only in these steps, and only after the new step has been
## wanted for a while.

const CHECK_INTERVAL := 0.5
## The Frame's display: 2160 x 2160 pixels per eye.
const PANEL_PX := 2160.0
## How wide the Frame's left eye sees, in view tangents: 1.664222 outward plus
## 1.210848 inward (a Frame's readout in the HMD Geometry Database,
## https://risa2000.github.io/hmdgdb/). A fixed number, because the engine only
## answers get_projection_for_view() on the drawing thread, which is a separate
## one here: asked from a script it logs an error and returns a stand-in.
const EYE_VIEW_WIDTH := 1.664222 + 1.210848
## Display pixels per unit of view tangent.
const PIXELS_PER_TANGENT := PANEL_PX / EYE_VIEW_WIDTH
## Drawn pixels per display pixel the screen covers. Chosen so that every
## screen keeps the size it had with the stand-in's 2.71875 and 2.4.
const SHARPNESS := 2.538
const STEPS := [0.375, 0.5, 0.625, 0.75, 0.875, 1.0]
## Seconds a new step must be wanted before switching (sharper sooner).
const RAISE_AFTER := 0.5
const LOWER_AFTER := 2.0

var main
var _timer := 0.0
var _pending := {}   # VRScreen -> [step, seconds wanted]

func _init(owner) -> void:
	main = owner
	name = "EyeResolution"

func _process(delta: float) -> void:
	_timer += delta
	if _timer < CHECK_INTERVAL:
		return
	var elapsed := _timer
	_timer = 0.0
	if not main.is_xr_active or main.comp == null or not main.comp.in_use:
		return
	if not main.settings.eye_resolution_auto:
		_restore_full_resolution()
		return
	if main.video_presentation != null and main.video_presentation.can_render_native():
		return
	# Forget screens that have been closed.
	for s in _pending.keys():
		if not is_instance_valid(s) or not main.screens.has(s):
			_pending.erase(s)
	var changed := false
	for s in main.screens:
		if main.screen_sources.is_browser_screen(s) or s.comp_base_size.x <= 0:
			continue
		var step := wanted_step(s.mesh_size.x, (s.global_position - main.xr_camera.global_position).length(),
			s.comp_base_size.x)
		if is_equal_approx(step, s.comp_render_scale):
			_pending.erase(s)
			continue
		var pending: Array = _pending.get(s, [step, 0.0])
		pending = [step, pending[1] + elapsed] if is_equal_approx(pending[0], step) else [step, 0.0]
		_pending[s] = pending
		if pending[1] >= (RAISE_AFTER if step > s.comp_render_scale else LOWER_AFTER):
			main._log("[EYE-RES] %s: %s -> %s (scale %.3f)" % [s.name, str(s.comp_render_size()),
				str(Vector2i(roundi(s.comp_base_size.x * step), roundi(s.comp_base_size.y * step))), step])
			s.comp_render_scale = step
			_pending.erase(s)
			changed = true
	if changed:
		main.comp.update_bezel()
		main.comp.update_cylinder_params()

## The smallest step that still gives SHARPNESS drawn pixels per display pixel
## across a screen width_m wide at distance_m.
static func wanted_step(width_m: float, distance_m: float, stream_w: int) -> float:
	var shown := width_m / maxf(distance_m, 0.1) * PIXELS_PER_TANGENT * SHARPNESS
	var needed := shown / float(maxi(stream_w, 1))
	for step in STEPS:
		if step >= needed:
			return step
	return 1.0

func _restore_full_resolution() -> void:
	_pending.clear()
	var changed := false
	for s in main.screens:
		if s.comp_render_scale < 0.999:
			s.comp_render_scale = 1.0
			changed = true
	if changed:
		main._log("[EYE-RES] Screen Res: Full")
		main.comp.update_bezel()
		main.comp.update_cylinder_params()
