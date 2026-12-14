shader_type spatial;

render_mode unshaded, blend_add, depth_draw_never,
            cull_back, shadows_disabled, fog_disabled;

uniform vec4 beam_color : source_color = vec4(1.0, 0.87, 0.60, 1.0);

uniform float intensity : hint_range(0.0, 5.0) = 0.3;
uniform float beam_length = 8.0;

// Beam softness
uniform float edge_softness : hint_range(0.1, 8.0) = 2.0;
uniform float start_fade : hint_range(0.0, 1.0) = 0.05;
uniform float end_fade : hint_range(0.0, 1.0) = 0.75;

// Animated atmospheric variation
uniform float noise_strength : hint_range(0.0, 1.0) = 0.1;
uniform float noise_scale = 3.0;
uniform float noise_speed = 0.2;

varying vec3 local_pos;

void vertex() {
    local_pos = VERTEX;
}

void fragment() {
    // Normalized distance along beam.
    // 0 = source (+Y), 1 = destination (-Y).
    float t = clamp(
        0.5 - local_pos.y / beam_length,
        0.0, 1.0
    );

    // Soften the silhouette based on viewing angle.
    float facing = abs(dot(
        normalize(NORMAL),
        normalize(VIEW)
    ));

    float edge = pow(facing, edge_softness);

    // Fade near the beginning and end of the beam.
    float longitudinal =
        smoothstep(0.0, max(start_fade, 0.001), t)
        * (1.0 - smoothstep(
            1.0 - max(end_fade, 0.001), 1.0, t
        ));

    // Subtle animated atmospheric variation.
    float noise = sin(
        local_pos.x * noise_scale
        + local_pos.z * noise_scale
        + local_pos.y * 0.4
        + TIME * noise_speed
    );

    noise *= sin(
        local_pos.z * noise_scale * 1.7
        - TIME * noise_speed * 0.7
    );

    float variation = 1.0 + noise * noise_strength;

    float density = edge * longitudinal * variation;

    ALBEDO = beam_color.rgb * intensity;
    ALPHA = clamp(density * beam_color.a, 0.0, 1.0);
}