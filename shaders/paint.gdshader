shader_type spatial;
// Worn road markings laid over the asphalt.
render_mode depth_draw_never;
uniform sampler2D asphalt_d : source_color, filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
uniform float night = 0.0;
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.8, 0.6, wet); ROUGHNESS = mix(0.6, 0.3, wet);
	ALPHA = mix(0.5, 0.95, smoothstep(0.12, 0.4, texture(asphalt_d, UV * 2.3).g + texture(asphalt_d, UV / 6.0).g * 0.3));
	EMISSION = ALBEDO * night * 0.10 * vec3(1.0, 0.62, 0.3);
}
