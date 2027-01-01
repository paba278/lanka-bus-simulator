shader_type spatial;
// Vehicles, including the player's bus: spinning wheels, lamps, and crash damage worked out on the graphics chip.
// CUSTOM0 = picture layer, roughness, metal, lamp group. CUSTOM1 = axle height, axle z, wheel (1 fixed, 3 + x steered), part number.
uniform sampler2DArray pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray bump : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float glow[16];
uniform float crumple = 0.0;
uniform float crack = 0.0;
uniform float wet = 0.0;
uniform vec3 above : source_color = vec3(0.45, 0.6, 0.8);     // what shiny paint and glass reflect: overhead, near the horizon, and the street
uniform vec3 across : source_color = vec3(0.8, 0.84, 0.88);
uniform vec3 below : source_color = vec3(0.22, 0.21, 0.2);
instance uniform vec4 lamps : instance_index(0) = vec4(0.0);    // brake, left, right, siren
instance uniform vec4 state : instance_index(1) = vec4(0.0);    // wheel angle, steering, missing parts, cracked panes (both as bits)
instance uniform vec4 light : instance_index(2) = vec4(0.0);    // street light, dirt, blood on the front, lamps: 1 left broken, 2 right broken, 4 switched off, 8 switched on
instance uniform vec4 hit0 : instance_index(3) = vec4(0.0);     // dent centre and radius ...
instance uniform vec4 push0 : instance_index(4) = vec4(0.0);    // ... and how far the metal moved, with how torn it is
instance uniform vec4 hit1 : instance_index(5) = vec4(0.0);
instance uniform vec4 push1 : instance_index(6) = vec4(0.0);
instance uniform vec4 hit2 : instance_index(7) = vec4(0.0);
instance uniform vec4 push2 : instance_index(8) = vec4(0.0);
instance uniform vec4 hit3 : instance_index(9) = vec4(0.0);
instance uniform vec4 push3 : instance_index(10) = vec4(0.0);
instance uniform vec4 lean : instance_index(11) = vec4(0.0);     // pitch and roll of the body on its springs, which wheels do not share
varying flat vec4 k;
varying flat float glow_k;
varying flat float pane;
varying float harm;
varying vec3 tint;
varying vec3 own;
varying vec3 way;
float hash(vec3 p) { return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float bit(float set, float n) { return float((int(set + 0.5) >> int(n + 0.5)) & 1); }
void dent(vec4 h, vec4 d, inout vec3 p, inout vec3 n, inout float amount, vec3 at) {
	if (h.w <= 0.0) return;
	vec3 r = at - h.xyz; float q = length(r) / h.w;
	if (q >= 1.0) return;
	float f = (1.0 - q * q); f *= f;
	// Sheet metal buckles unevenly.
	float rough = 0.62 + 0.76 * hash(at * 7.0 + 0.5);
	vec3 grad = -4.0 * (1.0 - q * q) * r / (h.w * h.w);
	p += d.xyz * f * rough;
	n = normalize(n - grad * dot(d.xyz, n) / (1.0 + max(0.0, dot(d.xyz, grad)) + 0.2));
	amount = max(amount, f * d.w);
}
void vertex() {
	k = CUSTOM0;
	vec3 p = VERTEX, n = NORMAL;
	float wheel = CUSTOM1.z, part = CUSTOM1.w;
	if (wheel > 0.5) {
		float a = state.x; vec2 o = CUSTOM1.xy;
		vec2 q = p.yz - o; p.yz = o + vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
		n.yz = vec2(n.y * cos(a) - n.z * sin(a), n.y * sin(a) + n.z * cos(a));
		if (wheel > 1.2) {
			float s = state.y, x0 = wheel - 3.0; vec2 w = vec2(p.x - x0, p.z - o.y);
			p.xz = vec2(x0, o.y) + vec2(w.x * cos(s) + w.y * sin(s), -w.x * sin(s) + w.y * cos(s));
			n.xz = vec2(n.x * cos(s) + n.z * sin(s), -n.x * sin(s) + n.z * cos(s));
		}
	}
	harm = 0.0; way = abs(NORMAL);
	if (wheel > 0.5) p += vec3(lean.y * p.y, lean.x * p.z - lean.y * p.x, -lean.x * p.y);
	vec3 at = p;
	dent(hit0, push0, p, n, harm, at); dent(hit1, push1, p, n, harm, at); dent(hit2, push2, p, n, harm, at); dent(hit3, push3, p, n, harm, at);
	int g = int(k.w * 255.0 + 0.5);
	glow_k = glow[min(g, 15)];
	float broken = mod(light.w, 4.0), choice = floor(light.w / 4.0 + 0.1);
	if (choice > 0.5 && (g == 4 || g == 5 || g == 8)) glow_k = choice > 1.5 ? (g == 4 ? 7.0 : 1.2) : 0.02;
	if (g == 8) glow_k = max(choice > 0.5 ? glow_k : glow[5], glow[8] * lamps.x);
	else if (g == 9) glow_k *= lamps.y; else if (g == 10) glow_k *= lamps.z;
	else if (g == 11) glow_k *= lamps.w * step(0.5, fract(TIME * 3.4)); else if (g == 12) glow_k *= lamps.w * step(0.5, fract(TIME * 3.4 + 0.5));
	if (g == 4 || g == 9 || g == 10) glow_k *= VERTEX.x < 0.0 ? 1.0 - mod(broken, 2.0) : step(broken, 1.5);
	pane = part >= 12.0 ? bit(state.w, part - 12.0) : 0.0;
	// Bit 0 hides the body itself, which leaves only a part that has come off.
	if (bit(state.z, part) > 0.5) p = vec3(0.0, 0.6, 0.0);
	VERTEX = p; NORMAL = n; own = at;
	tint = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	vec3 at = vec3(UV, floor(k.x * 255.0 + 0.5));
	vec4 c = texture(pic, at); vec4 b = texture(bump, at);
	int g = int(k.w * 255.0 + 0.5);
	vec3 a = c.rgb * tint; float rough = c.a * k.y, metal = k.z;
	vec3 e = g > 0 ? a * max(b.r, 0.35) * glow_k : vec3(0.0);
	NORMAL_MAP = vec3(b.a, b.g, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	// Damage pictures are laid on from whichever side the panel faces.
	vec2 flat_uv = (way.y > 0.68 ? own.xz : (way.x > way.z ? own.zy : own.xy)) * 0.62;
	// Dirt creeps up from the wheels.
	float grime = light.y * smoothstep(1.1, 0.15, own.y) * 0.7;
	a = mix(a, vec3(0.16, 0.12, 0.08), grime); rough = mix(rough, 0.9, grime);
	if (harm > 0.02 || light.y > 0.0 || light.z > 0.0) {
		vec4 s = texture(pic, vec3(flat_uv, crumple)); vec4 m = texture(bump, vec3(flat_uv * 1.3, crumple));
		float torn = smoothstep(0.62, 0.35, s.g) * harm;
		if (g == 0 && k.x < 0.002) {
			NORMAL_MAP = vec3(mix(vec2(b.a, b.g), vec2(m.a, m.g), clamp(harm * 1.5, 0.0, 1.0)), 1.0);
			float bare = smoothstep(0.35, 0.8, s.r * (0.35 + harm)) * smoothstep(0.03, 0.4, harm);
			a = mix(a, vec3(0.33, 0.33, 0.34), bare); rough = mix(rough, 0.5, bare); metal = mix(metal, 0.7, bare);
			a *= 1.0 - 0.45 * torn;
		}
		float red = light.z * smoothstep(1.7, 0.6, abs(own.y - 1.25) + abs(own.x) * 0.45) * smoothstep(-4.7, -5.1, own.z);
		red = smoothstep(0.52, 0.6, s.g * 0.75 + red * 0.42) * step(0.01, red);
		a = mix(a, vec3(0.15, 0.0035, 0.0012), red * 0.93); rough = mix(rough, 0.18, red); metal *= 1.0 - red;
	}
	if (pane > 0.5) {
		vec3 q = texture(pic, vec3(own.xy * vec2(0.9, 1.1) + vec2(0.5, -0.4), crack)).rgb;
		a = mix(a, vec3(0.75, 0.8, 0.82), q.r * 0.85); rough = mix(rough, 0.7, q.r);
	}
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// Clear coat: sky above a skyline that slides past as the vehicle moves, and the road below it.
	if (g == 0 && rough < 0.32) {
		vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, r = reflect(-view, up);
		vec3 place = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float turn = atan(r.x, r.z) * 5.0 + dot(place.xz, vec2(0.035, 0.05)), n0 = floor(turn), q = smoothstep(0.42, 0.58, fract(turn));
		float roofs = mix(fract(sin(n0 * 12.99) * 437.5), fract(sin((n0 + 1.0) * 12.99) * 437.5), q) * 0.26 + 0.05;
		vec3 far = mix(across, above, smoothstep(0.05, 0.75, r.y));
		far = mix(mix(below, across, 0.3) * 0.8, far, smoothstep(roofs - 0.03, roofs + 0.03, r.y));
		far = mix(below, far, smoothstep(-0.06, 0.03, r.y));
		float face = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), pane_ = step(rough, 0.09);
		float shine = mix(0.05, 0.13, pane_) + 0.75 * pow(face, 4.0);
		shine *= smoothstep(0.32, 0.18, rough) * mix(0.4, 1.0, COLOR.a) * (1.0 - harm) * (1.0 - grime);
		a *= mix(0.86, 1.0, pane_) * (1.0 - shine);
		e += far * shine;
	}
	ALBEDO = a; ROUGHNESS = clamp(rough - wet * 0.1, 0.04, 1.0); METALLIC = metal; SPECULAR = 0.55;
	AO = COLOR.a; AO_LIGHT_AFFECT = 0.45;
	EMISSION = e + a * light.x * max(0.15, up.y * 0.6 + 0.4) * vec3(1.0, 0.62, 0.3);
}
