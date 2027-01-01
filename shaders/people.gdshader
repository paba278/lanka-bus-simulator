shader_type spatial;
render_mode cull_disabled;
// Everyone. CUSTOM0.x = picture layer.
uniform sampler2DArray pic : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray bump : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray mark : filter_linear_mipmap, repeat_enable;
instance uniform vec4 look = vec4(0.0);   // street light, blood, hide the head, a number that differs per person
varying flat float layer;
varying vec3 own;
void vertex() {
	layer = floor(CUSTOM0.x * 255.0 + 0.5); own = VERTEX;
	if (look.z > 0.5 && CUSTOM0.y > 0.5) VERTEX = vec3(0.0, -50.0, 0.0);
}
void fragment() {
	vec4 c = texture(pic, vec3(UV, layer)); vec4 b = texture(bump, vec3(UV, layer));
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.4;
	vec3 a = c.rgb; float rough = 0.76;
	if (look.y > 0.0) {
		// Soaked patches, broken up by finer spots and splashes.
		float s = texture(mark, vec3(UV * 2.3 + look.w * 3.7, 4.0)).r, m = texture(mark, vec3(UV.yx * 5.3 + look.w, 5.0)).r;
		float f = texture(mark, vec3(UV * 3.1 - look.w, mod(floor(look.w * 7.0), 4.0))).r;
		float r = smoothstep(0.86 - look.y * 0.42, 0.93 - look.y * 0.42, max(s * 0.72 + m * 0.42, f * 0.95));
		a = mix(a, vec3(0.165, 0.004, 0.0015), r * 0.94); rough = mix(rough, 0.22, r);
	}
	ALBEDO = a; ROUGHNESS = rough; SPECULAR = 0.35;
	NORMAL_MAP = vec3(b.a, b.g, 1.0); NORMAL_MAP_DEPTH = 0.8;
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = a * look.x * max(0.2, up.y * 0.6 + 0.4) * vec3(1.0, 0.62, 0.3);
}
