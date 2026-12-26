shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_premul_alpha, depth_draw_never;

// Steam Frame ambient glow, drawn in the 3D scene just behind the screen
// (SteamVR cannot show the cylinder layer used elsewhere). The halo viewport
// is rendered over a transparent background, so its colour is premultiplied.
uniform sampler2D halo : source_color, filter_linear, repeat_disable;

// The glow covers what is behind it only as much as it is bright. The halo's
// own alpha (with Slow and Live, whose sample is the screen's picture) stays
// up across the whole quad where the glow is dim, which over passthrough would
// show as a darker frame round the screen even with no glow. A premultiplied
// colour's brightest channel is never more than its alpha, so the glow is
// unchanged.
void fragment() {
	vec4 c = texture(halo, UV);
	ALBEDO = c.rgb;
	ALPHA = min(c.a, max(c.r, max(c.g, c.b)));
}
