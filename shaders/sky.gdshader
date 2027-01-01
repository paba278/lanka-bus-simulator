shader_type sky;
// A photographed sky, with haze towards the horizon in the colour of the fog, so far hills and roofs melt into it.
uniform sampler2D pic : source_color, filter_linear, hint_default_black;
uniform vec3 haze = vec3(0.3, 0.36, 0.43);
uniform float amount = 0.0;
uniform float falloff = 7.0;
void sky() {
	vec3 c = texture(pic, SKY_COORDS).rgb;
	COLOR = mix(c, haze, amount * exp(-max(EYEDIR.y, 0.0) * falloff));
}
