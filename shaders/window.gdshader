shader_type spatial;
// Unshaded: a lit, transparent material needs many shader versions (about 3 s to
// compile in browsers on Windows), and a faint tint doesn't need lighting.
render_mode blend_mix, depth_draw_always, cull_back, unshaded;

uniform vec4 window_color : source_color = vec4(0.5, 1.0, 0.9, 0.2);
uniform float roughness : hint_range(0.0, 1.0) = 0.1;
uniform float metallic : hint_range(0.0, 1.0) = 0.1;

void fragment() {
    // Assign the base tint color
    ALBEDO = window_color.rgb;
    
    // Control transparency using the color's alpha channel
    ALPHA = window_color.a;
    
    // Glass properties
    ROUGHNESS = roughness;
    METALLIC = metallic;
}
