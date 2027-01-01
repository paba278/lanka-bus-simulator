shader_type spatial;
render_mode cull_disabled;
// Trees. CUSTOM0.x = picture (0 leaves, 1 palm frond, 2 bark). COLOR.a = how much it sways.
uniform sampler2DArray leaf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying flat float layer;
void vertex() {
	layer = floor(CUSTOM0.x * 255.0 + 0.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = layer < 1.5 ? 0.09 * COLOR.a : 0.0;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.2) * k;
	VERTEX.y += sin(TIME * 2.1 + w.x * 0.9 + w.z) * k * 0.4;
}
void fragment() {
	vec4 t = texture(leaf, vec3(UV, layer));
	ALBEDO = t.rgb * COLOR.rgb; ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.42;
	if (!FRONT_FACING && layer < 1.5) NORMAL = -NORMAL;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, layer < 1.5 ? 0.3 : 0.0));
	ROUGHNESS = layer < 1.5 ? 0.6 : 0.95; SPECULAR = 0.25; BACKLIGHT = layer < 1.5 ? vec3(0.16, 0.22, 0.05) : vec3(0.0);
}
