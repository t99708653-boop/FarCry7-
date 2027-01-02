shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = sin(wpos.x * 0.7 + TIME * 1.3) + sin(wpos.z * 0.9 - TIME * 1.1) + sin((wpos.x + wpos.z) * 2.1 + TIME * 2.0) * 0.5;
	float b = cos(wpos.z * 0.8 + TIME) + cos(wpos.x * 1.1 - TIME * 1.4);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(a * 0.05, 1.0, b * 0.05)), 0.0)).xyz);
	ALBEDO = vec3(0.06, 0.2, 0.23) + a * 0.008;
	ROUGHNESS = 0.08;
	METALLIC = 0.35;
	ALPHA = 0.82;
}
