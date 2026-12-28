shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying vec3 p;
varying vec3 n;
void vertex() { p = VERTEX; n = NORMAL; }
void fragment() { vec3 f = 1.0 - smoothstep(vec3(0.5), vec3(1.0), abs(p) / vec3(2.945, 11.052, 2.168)); ALBEDO = vec3(1.0, 0.86, 0.65); ALPHA = 0.15 * f.y * (abs(n.x) * f.z + abs(n.z) * f.x); }
