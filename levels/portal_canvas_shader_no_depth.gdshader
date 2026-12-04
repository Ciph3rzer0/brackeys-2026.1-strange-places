shader_type spatial;
render_mode unshaded, ambient_light_disabled, fog_disabled, cull_disabled, depth_test_disabled;

// DarkWorldView is an 8-bit SubViewport (no HDR 2D). What it stores depends on the
// renderer:
// - Forward+ / Mobile: sRGB-encoded, so decode it here and the main camera's sRGB
//   encode is the only one.
// - Compatibility: already linear, so use it as-is.
// Sampled without source_color so the decode happens only here.
uniform sampler2D mirror_texture;

// Overall traversal warp, driven by the portal's "expand" animation. 0 = none.
// Each effect below is scaled by this, and is off when its strength is 0.
uniform float distortion : hint_range(0.0, 1.0) = 0.0;

group_uniforms ripple;
// Rings moving outward from the screen center. Strength is in screen heights.
uniform float ripple_strength : hint_range(0.0, 0.05, 0.001) = 0.006;
uniform float ripple_frequency : hint_range(0.0, 200.0) = 40.0;
uniform float ripple_speed : hint_range(-50.0, 50.0) = 10.0;

group_uniforms shimmer;
// Small noisy bright flecks over the image (color only, no warping).
// The light is added rather than multiplied, so it shows even on near-black areas.
// Strength is the brightest a fleck gets at full distortion (linear, 1.0 = white).
uniform float shimmer_strength : hint_range(0.0, 1.0, 0.01) = 0.08;
// Higher = fewer, smaller bright spots; 1 = soft even haze.
uniform float shimmer_sharpness : hint_range(1.0, 16.0) = 4.0;
// Tint of the added light.
uniform vec3 shimmer_color : source_color = vec3(1.0);
// Noise cells per screen height. Higher = finer grain.
uniform float shimmer_scale : hint_range(1.0, 400.0) = 120.0;
// How many times per second the noise pattern changes.
uniform float shimmer_speed : hint_range(0.0, 60.0) = 12.0;

group_uniforms swirl;
// Twist around the screen center, in radians at the center. Off by default.
uniform float swirl_strength : hint_range(0.0, 6.28) = 0.0;
// How far from the center (in screen heights) the twist fades out.
uniform float swirl_radius : hint_range(0.01, 2.0) = 0.9;
group_uniforms;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

// The effects work on d, the offset from the screen center in aspect-corrected
// units (1.0 = screen height), so circles stay round on wide screens.

vec2 apply_ripple(vec2 d, float amount, float time) {
	float r = length(d);
	if (r < 0.0001) {
		return d;
	}
	float wave = sin(r * ripple_frequency - time * ripple_speed);
	return d + (d / r) * wave * ripple_strength * amount;
}

// Pseudo-random value in [0, 1) for an integer grid cell and frame.
// Uses integer math so it stays random no matter how large the frame number gets
// (a float hash loses precision as TIME grows and collapses to 0).
float hash_cell(ivec2 cell, int frame) {
	uint h = uint(cell.x) * 1597334677u ^ uint(cell.y) * 3812015801u ^ uint(frame) * 2654435761u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	h *= 3266489917u;
	h ^= h >> 16u;
	return float(h >> 8u) / 16777216.0;
}

// Smoothly interpolated random values between grid cells.
float value_noise(vec2 p, int frame) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash_cell(i, frame);
	float b = hash_cell(i + ivec2(1, 0), frame);
	float c = hash_cell(i + ivec2(0, 1), frame);
	float e = hash_cell(i + ivec2(1, 1), frame);
	return mix(mix(a, b, u.x), mix(c, e, u.x), u.y);
}

vec3 apply_shimmer(vec3 color, vec2 d, float amount, float time) {
	// Blend between two noise frames so the grain flickers in place instead of drifting.
	float t = time * shimmer_speed;
	int frame = int(floor(t));
	vec2 p = d * shimmer_scale;
	float n0 = value_noise(p, frame);
	float n1 = value_noise(p, frame + 1);
	float n = mix(n0, n1, smoothstep(0.0, 1.0, fract(t)));
	// Raise to a power so most of the screen stays untouched and only peaks light up.
	float fleck = pow(n, shimmer_sharpness);
	return color + shimmer_color * fleck * shimmer_strength * amount;
}

vec2 apply_swirl(vec2 d, float amount) {
	float r = length(d);
	float angle = amount * swirl_strength * (1.0 - smoothstep(0.0, swirl_radius, r));
	float s = sin(angle);
	float c = cos(angle);
	return mat2(vec2(c, s), vec2(-s, c)) * d;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 screen_d = (uv - 0.5) * aspect;

	// Warps: move where the mirror world is sampled.
	if (distortion > 0.0) {
		vec2 d = screen_d;
		d = apply_swirl(d, distortion);
		d = apply_ripple(d, distortion, TIME);
		uv = clamp(d / aspect + 0.5, vec2(0.0), vec2(1.0));
	}

	vec3 mirror_color = texture(mirror_texture, uv).rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	mirror_color = srgb_to_linear(mirror_color);
#endif

	// Color effects: change the sampled color. Uses the unwarped screen position so
	// the grain stays fixed to the screen.
	if (distortion > 0.0) {
		mirror_color = apply_shimmer(mirror_color, screen_d, distortion, TIME);
	}

	ALBEDO = mirror_color;
}
