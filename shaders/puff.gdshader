shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Smoke, steam, dust and blood mist: soft round clouds that face the camera. Colours above 1 are sparks and ignore the time of day.
uniform float day = 1.0;
varying vec4 tint;
void vertex() {
	vec3 k = vec3(length(MODEL_MATRIX[0].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * k.x, INV_VIEW_MATRIX[1] * k.x, INV_VIEW_MATRIX[2] * k.x, MODEL_MATRIX[3]);
	tint = COLOR;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = dot(p, p);
	float wisp = 0.75 + 0.25 * sin(p.x * 7.0 + tint.a * 9.0) * sin(p.y * 6.0 - tint.a * 7.0);
	ALBEDO = tint.rgb * (tint.r > 1.0 ? 1.0 : day);
	ALPHA = tint.a * smoothstep(1.0, 0.1, r) * wisp;
}
