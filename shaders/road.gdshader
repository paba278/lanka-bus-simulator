shader_type spatial;
// Asphalt with wheel tracks, stains, worn lane paint, rain puddles and pools of street light. UV is (d, -s) in metres.
uniform sampler2D asphalt_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_r : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet = 0.0;
uniform float night = 0.0;
uniform float dark[8];   // lamps that have been knocked down, by their distance along the road
float band(float x, float c, float h) { float w = fwidth(x) + 0.008; return 1.0 - smoothstep(h - w * 0.5, h + w * 0.5, abs(x - c)); }
void fragment() {
	float d = UV.x; float s = -UV.y;
	// Side roads have no lines: their vertex colour is black.
	float lines = COLOR.r;
	// The expressway, whose vertex colour has no green: no centre line, long dashes and white edges beside a hard shoulder.
	float way = 1.0 - COLOR.g; if (COLOR.r < 0.5) way = 0.0;
	vec3 a = texture(asphalt_d, UV / 3.6).rgb;
	float big = texture(asphalt_d, UV / 41.0).g; float mid = texture(asphalt_d, UV.yx / 13.0).g;
	a *= 0.62 + big * 0.9; a *= 0.82 + mid * 0.5;
	a = mix(a, vec3(dot(a, vec3(0.33))) * 0.45 + 0.02, way * 0.8);
	float lane = abs(abs(abs(d) - 3.5) - 1.75);
	float track = exp(-pow((lane - 0.85) / 0.3, 2.0));
	float oil = exp(-pow(lane / 0.28, 2.0));
	a *= 1.0 - (track * 0.16 + oil * 0.2 * mid * 2.0) * lines * step(abs(d), 7.0);
	a = mix(a, vec3(0.33, 0.27, 0.2), smoothstep(6.2, 7.0, abs(d)) * 0.5 * lines * (1.0 - way));
	float wear = smoothstep(0.16, 0.42, texture(asphalt_d, UV / 1.7).g + big * 0.35);
	float white = max(band(abs(d), 0.17, 0.065), band(abs(d), 3.5, 0.06) * step(fract(s / 9.0), 0.36));
	white = mix(white, max(max(band(abs(d), 0.62, 0.07), band(abs(d), 7.0, 0.08)), band(abs(d), 3.5, 0.07) * step(fract(s / 12.0), 0.33)), way);
	float yellow = band(abs(d), 6.68, 0.06) * (1.0 - way);
	vec3 pc = mix(vec3(0.78, 0.77, 0.72), vec3(0.78, 0.52, 0.09), step(white, yellow));
	float pm = max(white, yellow) * mix(0.55, 1.0, wear) * lines;
	a = mix(a, pc, pm);
	float r = texture(asphalt_r, UV / 3.6).r;
	float pud = wet * smoothstep(0.36, 0.2, big * 0.6 + mid * 0.4 - track * 0.05);
	ALBEDO = a * mix(1.0, 0.55, wet);
	ROUGHNESS = mix(mix(clamp(r + 0.1, 0.5, 1.0), 0.32, wet), 0.04, pud);
	SPECULAR = mix(0.35, 0.6, wet);
	NORMAL_MAP = texture(asphalt_n, UV / 3.6).rgb;
	NORMAL_MAP_DEPTH = mix(0.8, 0.05, pud);
	if (night > 0.0) {
		float k = floor(s / 40.0 + 0.5) * 40.0;
		vec2 q = vec2(d + 7.6, s - k);
		float on = 1.0;
		for (int i = 0; i < 8; i++) on *= step(1.0, abs(dark[i] - k));
		// On a wet road the lamp also leaves a long streak.
		float streak = wet * exp(-abs(q.x) * 0.9) * exp(-abs(q.y) * 0.05) * 0.35;
		EMISSION = vec3(1.0, 0.62, 0.3) * on * (ALBEDO * night * (2.6 / pow(1.0 + dot(q, q) * 0.012, 1.6) + 0.14) + streak * 0.12);
	}
}
