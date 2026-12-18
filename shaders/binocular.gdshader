// Binocular view overlay: two overlapping clear lenses, black elsewhere, with soft
// edges, a faint coloured fringe at the rim and darkening toward each lens edge.
// Sizes are fractions of the screen height, so the lenses stay round at any aspect.
shader_type canvas_item;

// Size of the rect this draws on, in canvas units (set by binocular_overlay.gd).
uniform vec2 screen_size = vec2(1280.0, 720.0);
// Radius of each lens.
uniform float lens_radius : hint_range(0.1, 0.8) = 0.44;
// Distance of each lens centre from the screen centre. Less than the radius overlaps them.
uniform float lens_offset : hint_range(0.0, 0.8) = 0.3;
// Width of the soft edge, as a fraction of the lens radius.
uniform float edge_softness : hint_range(0.002, 0.3) = 0.035;
// How much the view darkens toward each lens edge.
uniform float lens_vignette : hint_range(0.0, 1.0) = 0.6;
// Where the darkening starts, as a fraction of the lens radius.
uniform float vignette_start : hint_range(0.0, 1.0) = 0.5;
// The thin coloured ring where glass meets the eyecup.
uniform vec4 fringe_color : source_color = vec4(0.3, 0.42, 0.62, 1.0);
uniform float fringe_strength : hint_range(0.0, 1.0) = 0.22;
// Colour outside the lenses.
uniform vec4 outside_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 p = UV * screen_size;
	float h = screen_size.y;
	vec2 centre = screen_size * 0.5;
	vec2 off = vec2(lens_offset * h, 0.0);
	float r = lens_radius * h;
	// 0 at a lens centre and 1 at its edge, for the union of both lenses.
	float d = min(length(p - (centre - off)), length(p - (centre + off))) / r;
	// The same, but measured from the line joining the centres: the darkening follows
	// the outer edge of the combined view and leaves no seam where the lenses overlap.
	vec2 q = p - centre;
	q.x = max(abs(q.x) - off.x, 0.0);
	float d_outer = length(q) / r;

	float outside = smoothstep(1.0 - edge_softness, 1.0 + edge_softness, d);
	float v = smoothstep(vignette_start, 1.0, d_outer);
	float vignette = lens_vignette * v * v;
	float band = (d - (1.0 - edge_softness)) / edge_softness;
	float fringe = fringe_strength * exp(-band * band * 2.0);

	float alpha = max(max(outside * outside_color.a, vignette), fringe);
	// Black darkening inside the lens, tinted only where the fringe makes up the alpha.
	vec3 rgb = fringe_color.rgb * clamp(fringe / max(alpha, 0.0001), 0.0, 1.0);
	rgb = mix(rgb, outside_color.rgb, outside);
	COLOR = vec4(rgb, alpha);
}
