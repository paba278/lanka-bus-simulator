shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Bus windows. CUSTOM1.w is the pane; damaged panes crack or fall out (bits, as for vehicles).
uniform sampler2DArray pic : source_color, filter_linear_mipmap, repeat_disable;
uniform float crack = 0.0;
instance uniform vec4 state : instance_index(1) = vec4(0.0);
instance uniform vec4 burst : instance_index(12) = vec4(0.0);   // where the windscreen was hit, in bus space, and how big the star is
varying flat float pane;
varying vec3 own;
float bit(float set, float n) { return float((int(set + 0.5) >> int(n + 0.5)) & 1); }
void vertex() {
	own = VERTEX; pane = CUSTOM1.w > 11.5 ? bit(state.w, CUSTOM1.w - 12.0) : 0.0;
	if (bit(state.z, CUSTOM1.w) > 0.5) VERTEX = vec3(0.0, 0.6, 0.0);
}
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = vec3(0.35, 0.43, 0.45); ALPHA = 0.13 + f * 0.4; ROUGHNESS = 0.05; SPECULAR = 0.6;
	if (pane > 0.5) {
		vec2 u = (abs(own.z) > 5.0 ? own.xy - burst.xy : own.zy - burst.zy) / max(burst.w, 0.2) * 0.5 + 0.5;
		float c = texture(pic, vec3(u, crack)).r * step(0.0, u.x) * step(u.x, 1.0) * step(0.0, u.y) * step(u.y, 1.0);
		ALBEDO = mix(ALBEDO, vec3(0.86, 0.9, 0.92), c); ALPHA = max(ALPHA, c * 0.85); ROUGHNESS = mix(0.05, 0.6, c);
	}
}
