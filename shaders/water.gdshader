shader_type spatial;
uniform sampler2D n : hint_normal, repeat_enable;
void fragment() {
	ALBEDO = vec3(0.09, 0.12, 0.08); ROUGHNESS = 0.06; SPECULAR = 0.7;
	NORMAL_MAP = mix(texture(n, UV * 0.6 + TIME * 0.012).rgb, texture(n, UV * 0.37 - TIME * 0.017).rgb, 0.5); NORMAL_MAP_DEPTH = 0.35;
}
