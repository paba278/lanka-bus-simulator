shader_type spatial;
render_mode depth_draw_never, cull_disabled, shadows_disabled;
// Flat marks on the road: blood, skid marks, leaks, soft shadows under vehicles.
// COLOR = colour and strength. INSTANCE_CUSTOM = shape, how far it has spread (1 = all of it), shine, light on it at night.
uniform sampler2DArray shape : filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 q;
varying vec4 tint;
void vertex() { q = INSTANCE_CUSTOM; tint = COLOR; }
void fragment() {
	float s = texture(shape, vec3(UV, floor(q.x + 0.5))).r;
	bool pool = q.x > 3.5 && q.x < 5.5;
	float edge = pool ? 1.0 - q.y : 0.5 - q.y * 0.45;
	float m = pool ? smoothstep(edge, edge + 0.035, s) : (q.x < 3.5 ? smoothstep(edge, edge + 0.3, s) : s);
	// Thin blood is bright, deep blood nearly black.
	ALBEDO = tint.rgb * (pool ? mix(1.3, 0.72, smoothstep(edge, edge + 0.22, s)) : (q.x < 3.5 ? mix(1.4, 0.72, smoothstep(0.42, 1.0, s)) : 1.0));
	ALPHA = clamp(m * tint.a, 0.0, 1.0);
	ROUGHNESS = 1.0 - q.z; SPECULAR = 0.34 * q.z;
	EMISSION = tint.rgb * q.w;
}
