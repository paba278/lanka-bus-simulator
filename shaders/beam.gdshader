shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light pools on the road and halos around lamps.
uniform sampler2DArray shape : filter_linear_mipmap, repeat_disable;
varying flat float layer;
varying vec4 tint;
void vertex() {
	layer = INSTANCE_CUSTOM.x; tint = COLOR;
	if (layer > 9.5) {
		// Halos turn to face the camera.
		float size = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
	}
}
void fragment() { ALBEDO = tint.rgb * tint.a * texture(shape, vec3(UV, floor(layer + 0.5))).r; }
