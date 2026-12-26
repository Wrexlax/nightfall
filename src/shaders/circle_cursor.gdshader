shader_type canvas_item;

// Multiplies the final alpha for faint controller and cursor markers. COLOR
// is fully overwritten below rather than derived from the incoming
// modulate-tinted vertex color, so this uniform is the opacity control used
// by the composition marker module.
uniform float alpha_mult : hint_range(0.0, 1.0) = 1.0;
// Cursor Color (PcCursorShapes.tint); white unless set.
uniform vec3 tint = vec3(1.0);
// A thin white edge, for a colour too dark to see (PcCursorShapes.is_dark).
uniform bool white_edge = false;

void fragment() {
	vec2 center = vec2(0.5, 0.5);
	float dist = distance(UV, center);
	float radius = 0.42;
	float edge = 0.015;
	float alpha = smoothstep(radius, radius - edge, dist);
	COLOR = vec4(tint, alpha * 0.3 * alpha_mult);
	if (white_edge) {
		float ring = smoothstep(radius - 3.0 * edge, radius - 2.0 * edge, dist);
		COLOR = vec4(mix(tint, vec3(1.0), ring), alpha * mix(0.3, 0.6, ring) * alpha_mult);
	}
}
