shader_type spatial;
render_mode unshaded, ambient_light_disabled, fog_disabled, cull_disabled, depth_test_disabled;

// DarkWorldView is an 8-bit SubViewport (no HDR 2D). What it stores depends on the
// renderer:
// - Forward+ / Mobile: sRGB-encoded, so decode it here and the main camera's sRGB
//   encode is the only one.
// - Compatibility: already linear, so use it as-is.
// Sampled without source_color so the decode happens only here.
uniform sampler2D mirror_texture;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	// Sample the mirror world at this pixel's screen position
	vec3 mirror_color = texture(mirror_texture, SCREEN_UV).rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	mirror_color = srgb_to_linear(mirror_color);
#endif
	ALBEDO = mirror_color;
}
