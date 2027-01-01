shader_type spatial;
// Nearly everything that stands still. One material: each vertex says which picture it uses and how shiny it is.
// CUSTOM0 = picture layer, roughness, metal, lamp group.
uniform sampler2DArray pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bump : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float glow[16];
uniform float wet = 0.0;
uniform float night = 0.0;
// Up to four street lamps near this block: position and strength.
instance uniform vec4 lamp_a = vec4(0.0);
instance uniform vec4 lamp_b = vec4(0.0);
instance uniform vec4 lamp_c = vec4(0.0);
instance uniform vec4 lit = vec4(0.0);      // signal lamps: green, amber, red; light from the shops
varying flat vec4 k;
varying flat float glow_k;
varying vec3 tint;
varying vec3 world;
void vertex() {
	k = CUSTOM0;
	int g = int(k.w * 255.0 + 0.5);
	glow_k = glow[min(g, 15)];
	if (g == 13) glow_k *= lit.x; else if (g == 14) glow_k *= lit.y; else if (g == 15) glow_k *= lit.z;
	tint = pow(COLOR.rgb, vec3(2.2));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
vec3 lamp(vec4 l, vec3 n) {
	vec3 d = l.xyz - world; float q = dot(d, d);
	return vec3(1.0, 0.62, 0.3) * l.w * max(0.0, dot(n, d) * inversesqrt(q) * 0.8 + 0.2) / (1.0 + q * 0.034) * smoothstep(1500.0, 250.0, q);
}
void fragment() {
	vec3 at = vec3(UV, floor(k.x * 255.0 + 0.5));
	vec4 c = texture(pic, at); vec4 b = texture(bump, at);
	int g = int(k.w * 255.0 + 0.5);
	vec3 a = c.rgb * tint;
	ALBEDO = a * mix(1.0, 0.72, wet * step(0.5, k.y));
	ROUGHNESS = clamp(c.a * k.y - wet * 0.22, 0.04, 1.0);
	METALLIC = k.z;
	SPECULAR = 0.45;
	NORMAL_MAP = vec3(b.a, b.g, 1.0);
	NORMAL_MAP_DEPTH = 0.9;
	AO = COLOR.a; AO_LIGHT_AFFECT = 0.25;
	vec3 e = vec3(0.0);
	if (g == 1) e = b.r * glow_k * mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.72, 0.36), step(0.5, b.r));
	else if (g > 0) e = a * b.r * glow_k;
	if (night > 0.0) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		e += a * night * (lamp(lamp_a, n) + lamp(lamp_b, n) + lamp(lamp_c, n));
		// Pavement (layers 1 and 2) glows a little where shops are lit, more in front of some than others.
		if (at.z > 0.5 && at.z < 2.5) e += a * night * lit.w * max(0.0, n.y - 0.5) * vec3(1.0, 0.86, 0.66) * (0.8 + 0.5 * sin(world.x * 0.9 + world.z * 0.7) * sin(world.x * 0.37 - world.z * 0.5));
	}
	EMISSION = e;
}
